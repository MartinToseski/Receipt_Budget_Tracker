from decimal import Decimal, ROUND_HALF_UP

from django.conf import settings
from django.contrib.auth.models import User
from django.contrib.auth.password_validation import validate_password
from django.contrib.auth import authenticate
from django.db import transaction
from rest_framework import serializers
from rest_framework.exceptions import NotFound

from .emailing import is_email_verified, issue_verification_code
from .models import (
    Expense,
    ExpenseItem,
    MonthlyReportEmailSchedule,
    RecurringExpense,
    RecurringExpenseOccurrence,
)
from .recurring import next_occurrence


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
    id = serializers.IntegerField(min_value=1, required=False)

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
        read_only_fields = ["detail", "is_summary"]


class ExpenseSerializer(serializers.ModelSerializer):
    items = ExpenseItemSerializer(many=True, required=False)
    currency = serializers.RegexField(r"\A[A-Za-z]{3}\Z", required=False)
    frequency = serializers.ChoiceField(
        choices=RecurringExpense.Frequency.choices, required=False, write_only=True
    )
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
            "recurring",
            "frequency",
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
        expense_date = attrs.get("date", getattr(self.instance, "date", None))
        recurring = attrs.get("recurring", getattr(self.instance, "recurring", False))
        if recurring and expense_date is not None and (
            self.instance is None or not self.instance.recurring
        ):
            frequency = attrs.get("frequency", RecurringExpense.Frequency.MONTHLY)
            try:
                next_occurrence(expense_date, frequency, expense_date)
            except (OverflowError, ValueError):
                raise serializers.ValidationError(
                    {"date": "The next recurring expense date is out of range."}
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
        frequency = validated_data.pop("frequency", RecurringExpense.Frequency.MONTHLY)
        if validated_data.get("source") == Expense.Source.RECEIPT:
            validated_data["amount"] = self._receipt_amount(items_data, {})
        expense = Expense.objects.create(**validated_data)

        ExpenseItem.objects.bulk_create([
            ExpenseItem(expense=expense, **item)
            for item in items_data
        ])

        if expense.recurring:
            self._create_schedule(expense, frequency)
        return expense

    def _create_schedule(self, expense, frequency):
        schedule = RecurringExpense.objects.create(
            user=expense.user,
            name=expense.merchant,
            amount=expense.amount,
            currency=expense.currency,
            category=expense.category,
            start_date=expense.date,
            frequency=frequency,
            next_due_date=next_occurrence(expense.date, frequency, expense.date),
        )
        RecurringExpenseOccurrence.objects.create(
            recurring_expense=schedule, expense=expense, due_date=expense.date
        )

    @transaction.atomic
    def update(self, instance, validated_data):
        items_data = validated_data.pop("items", None)
        frequency = validated_data.pop("frequency", RecurringExpense.Frequency.MONTHLY)
        instance = Expense.objects.select_for_update().filter(pk=instance.pk).first()
        if instance is None:
            raise NotFound()
        was_recurring = instance.recurring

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

        if instance.source != Expense.Source.RECURRING and instance.recurring != was_recurring:
            if instance.recurring:
                self._create_schedule(instance, frequency)
            else:
                RecurringExpense.objects.filter(occurrences__expense=instance).delete()

        return instance
