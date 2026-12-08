from django.contrib.auth.models import User
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth import authenticate
from django.db import transaction
from rest_framework import serializers
from .models import Expense, ExpenseItem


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

    def create(self, validated_data):
        full_name = validated_data["full_name"]
        email = validated_data["email"]
        user = User.objects.create_user(
            username=email,
            email=email,
            first_name=full_name,
            password=validated_data["password"]
        )
        return user


class LoginSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        email = attrs["email"].strip().lower()
        password = attrs["password"]
        user = authenticate(username=email, password=password)

        if user is None:
            raise serializers.ValidationError({"detail": "Invalid email or password."})

        if not user.is_active:
            raise serializers.ValidationError({"detail": "This account has been disabled."})

        attrs["user"] = user
        return attrs


class ExpenseItemSerializer(serializers.ModelSerializer):
    class Meta:
        model = ExpenseItem
        fields = [
            "id",
            "product_name",
            "quantity",
            "unit_price",
            "total_price",
            "category",
            "detail",
            "is_summary",
        ]
        read_only_fields = ["id", "detail", "is_summary"]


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
            "source",
            "items",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "source",
            "created_at",
            "updated_at",
        ]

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