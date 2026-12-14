from decimal import Decimal, ROUND_HALF_UP

from django.conf import settings
from django.contrib.auth import authenticate, get_user_model
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth.validators import UnicodeUsernameValidator
from django.db import transaction
from rest_framework import serializers
from rest_framework.exceptions import NotFound

from .categorisation.serializers import ExpenseCategoryField
from .categorisation.service import get_default_category
from .emailing import is_email_verified, issue_verification_code
from .models import (
    Expense,
    ExpenseItem,
    MonthlyReportEmailSchedule,
)


User = get_user_model()


class UserProfileSerializer(serializers.ModelSerializer):
    is_organiser = serializers.BooleanField(read_only=True)

    class Meta:
        model = User
        fields = ["id", "username", "email", "role", "is_organiser"]
        read_only_fields = fields


class RegistrationSerializer(serializers.Serializer):
    username = serializers.CharField(max_length=150, required=False, validators=[UnicodeUsernameValidator()])
    email = serializers.EmailField(max_length=150)
    password = serializers.CharField(
        write_only=True,
        validators=[validate_password]
    )
    confirm_password = serializers.CharField(write_only=True)

    def validate_email(self, value):
        value = value.strip().lower()
        if User.objects.filter(email__iexact=value).exists():
            raise serializers.ValidationError("An account with this email already exists.")
        return value

    def validate(self, attrs):
        if attrs["password"] != attrs["confirm_password"]:
            raise serializers.ValidationError({"confirm_password": "Passwords do not match."})
        # Older app builds submit a full name. Their accounts can keep using email as the username.
        username = User.normalize_username(attrs.get("username", attrs["email"]))
        if User.objects.filter(username__iexact=username).exists():
            raise serializers.ValidationError({"username": "This username is already taken."})
        attrs["username"] = username
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        user = User.objects.create_user(
            username=validated_data["username"],
            email=validated_data["email"],
            password=validated_data["password"],
        )
        issue_verification_code(user)
        return user


class LoginSerializer(serializers.Serializer):
    email = serializers.EmailField()
    password = serializers.CharField(write_only=True)

    def validate(self, attrs):
        email = attrs["email"].strip().lower()
        password = attrs["password"]
        candidate = User.objects.filter(email__iexact=email).first()
        user = authenticate(username=candidate.username if candidate else email, password=password)

        if user is None or candidate is None or user.pk != candidate.pk:
            if (
                candidate is not None
                and not is_email_verified(candidate)
                and candidate.check_password(password)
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
    id = serializers.IntegerField(min_value=1, required=False)

    class Meta:
        model = ExpenseItem
        fields = [
            "id",
            "product_name",
            "quantity",
            "unit_price",
            "total_price",
            "detail",
            "is_summary",
        ]
        read_only_fields = ["detail", "is_summary"]


class ExpenseSerializer(serializers.ModelSerializer):
    items = ExpenseItemSerializer(many=True, required=False)
    currency = serializers.RegexField(r"\A[A-Za-z]{3}\Z", required=False)
    category = ExpenseCategoryField()
    receipt_amount_from_items = False

    class Meta:
        model = Expense
        fields = [
            "id",
            "merchant",
            "amount",
            "currency",
            "date",
            "category",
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

    def validate_currency(self, value):
        return value.upper()

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError("Amount must be greater than zero.")
        return value

    def get_fields(self):
        fields = super().get_fields()
        if self.receipt_amount_from_items or (
            isinstance(self.instance, Expense) and self.instance.source == Expense.Source.RECEIPT
        ):
            fields["amount"] = serializers.DecimalField(
                max_digits=12, decimal_places=2, read_only=True
            )
        return fields

    def validate(self, attrs):
        if "frequency" in self.initial_data or serializers.BooleanField().to_internal_value(
            self.initial_data.get("recurring", False)
        ):
            raise serializers.ValidationError(
                {"recurring": "Manage recurrence on the recurring expense schedule."}
            )
        return attrs

    def validate_items(self, items):
        ids = [item["id"] for item in items if "id" in item]
        if ids and (
            self.instance is None
            or len(ids) != len(set(ids))
            or not set(ids).issubset(self.instance.items.values_list("pk", flat=True))
        ):
            raise serializers.ValidationError("Use each existing expense item ID at most once.")
        return items

    def _receipt_amount(self, items, existing_items):
        amount = Decimal("0.00")
        for item in items:
            existing = existing_items.get(item.get("id"))
            if existing and existing.is_summary:
                continue

            old_quantity = existing.quantity if existing else Decimal("1")
            old_unit_price = existing.unit_price if existing else None
            quantity = item.get("quantity", old_quantity)
            unit_price = item.get("unit_price", old_unit_price)
            if quantity <= 0 or (unit_price is not None and unit_price < 0):
                raise serializers.ValidationError(
                    {"items": "Enter a positive quantity and a non-negative unit price."}
                )

            if (
                existing
                and existing.total_price is not None
                and (quantity, unit_price) == (old_quantity, old_unit_price)
            ):
                line_total = existing.total_price
            elif unit_price is not None:
                line_total = (quantity * unit_price).quantize(
                    Decimal("0.01"), rounding=ROUND_HALF_UP
                )
            else:
                line_total = item.get("total_price")
            if line_total is None or line_total < 0:
                raise serializers.ValidationError({"items": "Enter a valid total for every receipt item."})
            item["total_price"] = line_total
            amount += line_total

        if amount <= 0:
            raise serializers.ValidationError({"items": "Add receipt items with a total greater than zero."})
        try:
            return self.fields["amount"].validate_precision(amount)
        except serializers.ValidationError as exc:
            raise serializers.ValidationError({"amount": exc.detail}) from exc

    @transaction.atomic
    def create(self, validated_data):
        items_data = validated_data.pop("items", [])
        if "category" not in validated_data:
            validated_data["category"] = get_default_category(validated_data["user"])
        if validated_data.get("source") == Expense.Source.RECEIPT:
            validated_data["amount"] = self._receipt_amount(items_data, {})
        expense = Expense.objects.create(**validated_data)

        ExpenseItem.objects.bulk_create([
            ExpenseItem(expense=expense, **item)
            for item in items_data
        ])

        return expense

    @transaction.atomic
    def update(self, instance, validated_data):
        items_data = validated_data.pop("items", None)
        instance = Expense.objects.select_for_update().filter(pk=instance.pk).first()
        if instance is None:
            raise NotFound()

        if items_data is not None:
            existing_items = {item.pk: item for item in instance.items.all()}
            retained_ids = {item["id"] for item in items_data if "id" in item}
            if not retained_ids.issubset(existing_items):
                raise serializers.ValidationError({"items": "The expense items changed. Reload and try again."})
            if instance.source == Expense.Source.RECEIPT:
                validated_data["amount"] = self._receipt_amount(items_data, existing_items)

        for field, value in validated_data.items():
            setattr(instance, field, value)

        instance.save()

        if items_data is not None:
            instance.items.exclude(pk__in=retained_ids).delete()

            for item_data in items_data:
                item_id = item_data.pop("id", None)
                if item_id is None:
                    instance.items.create(**item_data)
                else:
                    item = existing_items[item_id]
                    for field, value in item_data.items():
                        setattr(item, field, value)
                    item.save(update_fields=list(item_data))

        return instance
