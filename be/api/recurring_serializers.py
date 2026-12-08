from rest_framework import serializers

from .models import Expense, RecurringExpense


class RecurringExpenseSerializer(serializers.ModelSerializer):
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

    def validate_amount(self, value):
        if value <= 0:
            raise serializers.ValidationError(
                "Amount must be greater than zero."
            )
        return value

    def validate_start_date(self, value):
        from django.utils import timezone

        if value < timezone.localdate():
            raise serializers.ValidationError(
                "Start date cannot be in the past."
            )
        return value

    def create(self, validated_data):
        validated_data["next_due_date"] = validated_data["start_date"]
        return super().create(validated_data)