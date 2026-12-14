from django.db import transaction
from rest_framework import serializers
from rest_framework.exceptions import NotFound

from .categorisation.serializers import ExpenseCategoryField
from .categorisation.service import get_default_category
from .models import RecurringExpense


class RecurringExpenseSerializer(serializers.ModelSerializer):
    currency = serializers.RegexField(r"\A[A-Za-z]{3}\Z", required=False)
    category = ExpenseCategoryField()

    class Meta:
        model = RecurringExpense
        fields = [
            "id",
            "name",
            "amount",
            "currency",
            "start_date",
            "category",
            "frequency",
            "next_due_date",
            "is_active",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "next_due_date",
            "created_at",
            "updated_at",
        ]

    def validate_currency(self, value):
        return value.upper()

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError(
                "Amount must be greater than zero."
            )
        return value

    def validate_start_date(self, value):
        from django.utils import timezone

        if value < timezone.localdate() and (
            self.instance is None or value != self.instance.start_date
        ):
            raise serializers.ValidationError(
                "Start date cannot be in the past."
            )
        return value

    def create(self, validated_data):
        if "category" not in validated_data:
            validated_data["category"] = get_default_category(validated_data["user"])
        validated_data["next_due_date"] = validated_data["start_date"]
        return super().create(validated_data)

    @transaction.atomic
    def update(self, instance, validated_data):
        instance = RecurringExpense.objects.select_for_update().filter(pk=instance.pk).first()
        if instance is None:
            raise NotFound()
        start_date = validated_data.get("start_date", instance.start_date)
        if start_date != instance.start_date and not instance.occurrences.exists():
            validated_data["next_due_date"] = start_date
        return super().update(instance, validated_data)
