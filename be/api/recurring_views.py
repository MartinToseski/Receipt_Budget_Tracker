from rest_framework import viewsets
from rest_framework.permissions import IsAuthenticated
from rest_framework.exceptions import ValidationError

from .models import RecurringExpense
from .recurring_serializers import RecurringExpenseSerializer


class RecurringExpenseViewSet(viewsets.ModelViewSet):
    serializer_class = RecurringExpenseSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return RecurringExpense.objects.filter(
            user=self.request.user
        ).order_by("next_due_date", "name")

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)

    def update(self, instance, validated_data):
        new_start_date = validated_data.get("start_date")

        if (
            new_start_date is not None
            and not instance.occurrences.exists()
        ):
            validated_data["next_due_date"] = new_start_date

        return super().update(instance, validated_data)