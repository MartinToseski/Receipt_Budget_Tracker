from django.conf import settings
from django.contrib.auth.models import User
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth import authenticate
from django.db import transaction
from rest_framework import serializers
from .emailing import is_email_verified, issue_verification_code
from .models import Expense, ExpenseItem, MonthlyReportEmailSchedule


class RegistrationSerializer(serializers.Serializer):
    full_name = serializers.CharField(max_length=150)
    email = serializers.EmailField(max_length=150)
    password = serializers.CharField(
        write_only=True,
        validators=[validate_password]
    )
    confirm_password = serializers.CharField(write_only=True)

    def validate_full_name(self, value):
        value = value.strip()
        if not value:
            raise serializers.ValidationError("Full name cannot be empty.")
        return value

    def validate_email(self, value):
        value = value.strip().lower()
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return value

    def validate(self, attrs):
        if attrs["password"] != attrs["confirm_password"]:
            raise serializers.ValidationError({"confirm_password": "Passwords do not match."})
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        full_name = validated_data["full_name"]
        email = validated_data["email"]
        user = User.objects.create_user(
            username=email,
            email=email,
            first_name=full_name,
            password=validated_data["password"],
            is_active=False,
        )
        issue_verification_code(user)
        return user


class LoginSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        email = attrs["email"].strip().lower()
        password = attrs["password"]
        user = authenticate(username=email, password=password)

        if user is None:
            candidate = User.objects.filter(email__iexact=email).first()
            if (
                candidate is not None
                and candidate.check_password(password)
                and not is_email_verified(candidate)
            ):
                raise serializers.ValidationError({
                    "detail": "Please verify your email before logging in."
                })
            raise serializers.ValidationError({"detail": "Invalid email or password."})

        if not user.is_active:
            raise serializers.ValidationError({"detail": "This account has been disabled."})

        if not is_email_verified(user):
            raise serializers.ValidationError({
                "detail": "Please verify your email before logging in."
            })

        attrs["user"] = user
        return attrs


class ForgotPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField()


class ResetPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField()
    code = serializers.CharField(min_length=6, max_length=6)
    new_password = serializers.CharField(write_only=True)
    confirm_password = serializers.CharField(write_only=True)

    def validate_code(self, value):
        if not value.isdigit():
            raise serializers.ValidationError("Enter the 6-digit reset code.")
        return value

    def validate(self, attrs):
        if attrs["new_password"] != attrs["confirm_password"]:
            raise serializers.ValidationError({
                "confirm_password": "Passwords do not match.",
            })
        return attrs


class ReportEmailScheduleSerializer(serializers.ModelSerializer):
    verified_email = serializers.SerializerMethodField(read_only=True)

    class Meta:
        model = MonthlyReportEmailSchedule
        fields = (
            "enabled",
            "day_of_month",
            "send_time",
            "timezone",
            "verified_email",
            "last_sent_at",
        )
        read_only_fields = ("timezone", "verified_email", "last_sent_at")

    def get_verified_email(self, instance):
        return instance.user.email if is_email_verified(instance.user) else ""

    def validate_enabled(self, value):
        if value and not is_email_verified(self.context["request"].user):
            raise serializers.ValidationError(
                "Verify your email before enabling automatic reports."
            )
        return value

    def create(self, validated_data):
        return MonthlyReportEmailSchedule.objects.create(
            timezone=settings.TIME_ZONE,
            **validated_data,
        )


class ExpenseItemSerializer(serializers.ModelSerializer):
    class Meta:
        model = ExpenseItem
        fields = [
            "id",
            "name",
            "detail",
            "amount",
            "category",
            "is_summary",
        ]
        read_only_fields = ["id"]


class ExpenseSerializer(serializers.ModelSerializer):
    items = ExpenseItemSerializer(many=True, required=False)

    class Meta:
        model = Expense
        fields = [
            "id",
            "merchant",
            "amount",
            "date",
            "category",
            "recurring",
            "items",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]

    @transaction.atomic
    def create(self, validated_data):
        items_data = validated_data.pop("items", [])

        expense = Expense.objects.create(**validated_data)

        ExpenseItem.objects.bulk_create([
            ExpenseItem(expense=expense, **item)
            for item in items_data
        ])

        return expense

    @transaction.atomic
    def update(self, instance, validated_data):
        items_data = validated_data.pop("items", None)

        for field, value in validated_data.items():
            setattr(instance, field, value)

        instance.save()

        if items_data is not None:
            instance.items.all().delete()

            ExpenseItem.objects.bulk_create([
                ExpenseItem(expense=instance, **item)
                for item in items_data
            ])

        return instance
