import calendar
from datetime import date, timedelta

from django.db import transaction
from django.utils import timezone

from .models import (
    Expense,
    RecurringExpense,
    RecurringExpenseOccurrence,
)


def next_occurrence(current_due_date, frequency, start_date):
    if frequency == RecurringExpense.Frequency.WEEKLY:
        return current_due_date + timedelta(days=7)

    if frequency == RecurringExpense.Frequency.MONTHLY:
        months_from_start = (
            (current_due_date.year - start_date.year) * 12
            + current_due_date.month - start_date.month
            + 1
        )
        target_month_index = start_date.month - 1 + months_from_start
        year = start_date.year + target_month_index // 12
        month = target_month_index % 12 + 1
        day = min(
            start_date.day,
            calendar.monthrange(year, month)[1],
        )
        return date(year, month, day)

    if frequency == RecurringExpense.Frequency.YEARLY:
        year = current_due_date.year + 1
        day = min(
            start_date.day,
            calendar.monthrange(year, start_date.month)[1],
        )
        return date(year, start_date.month, day)

    raise ValueError(f"Unsupported frequency: {frequency}")


def generate_due_expenses(today=None):
    today = today or timezone.localdate()
    generated_count = 0

    due_ids = RecurringExpense.objects.filter(
        is_active=True,
        next_due_date__lte=today,
    ).values_list("id", flat=True)

    for recurring_id in due_ids.iterator():
        with transaction.atomic():
            try:
                recurring = (
                    RecurringExpense.objects
                    .select_for_update()
                    .get(pk=recurring_id, is_active=True)
                )
            except RecurringExpense.DoesNotExist:
                continue

            while recurring.next_due_date <= today:
                due_date = recurring.next_due_date

                if not RecurringExpenseOccurrence.objects.filter(
                    recurring_expense=recurring,
                    due_date=due_date,
                ).exists():
                    expense = Expense.objects.create(
                        user=recurring.user,
                        merchant=recurring.name,
                        amount=recurring.amount,
                        currency=recurring.currency,
                        date=due_date,
                        category=recurring.category,
                        recurring=True,
                        source=Expense.Source.RECURRING,
                    )

                    RecurringExpenseOccurrence.objects.create(
                        recurring_expense=recurring,
                        expense=expense,
                        due_date=due_date,
                    )
                    generated_count += 1

                recurring.next_due_date = next_occurrence(
                    due_date,
                    recurring.frequency,
                    recurring.start_date,
                )

            recurring.save(
                update_fields=["next_due_date", "updated_at"]
            )

    return generated_count
