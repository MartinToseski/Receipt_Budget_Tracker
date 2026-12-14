from django.db import transaction
from rest_framework import viewsets
from rest_framework.permissions import IsAuthenticated

from .categorisation.views import CategoryController
from .models import RecurringExpense
from .recurring_serializers import RecurringExpenseSerializer


class RecurringExpenseViewSet(viewsets.ModelViewSet):
    serializer_class = RecurringExpenseSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return RecurringExpense.objects.filter(
            user=self.request.user
        ).select_related("category").order_by("next_due_date", "name")

    def perform_create(self, serializer):
        schedule = serializer.save(user=self.request.user)
        transaction.on_commit(lambda: CategoryController.start_schedule_categorisation(schedule.pk))
