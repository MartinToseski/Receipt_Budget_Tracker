"""Read and update the category links for expenses and recurring schedules."""

from django.utils import timezone

from ..challenges.challenge_service import evaluate_expense_for_challenges
from ..models import Expense, RecurringExpense
from .service import get_default_category


def expenses_in(category):
    return Expense.objects.filter(user_id=category.user_id, category=category)


def assign(expense, category):
    expense.category = category
    expense.save(update_fields=["category", "updated_at"])
    evaluate_expense_for_challenges(expense.pk)


def assign_if_uncategorised(expense_id, category):
    default = get_default_category(category.user)
    timestamp = timezone.now()
    changed = Expense.objects.filter(
        pk=expense_id, user_id=category.user_id, category=default,
    ).update(category=category, updated_at=timestamp)
    if changed:
        RecurringExpense.objects.filter(
            user_id=category.user_id, category=default, occurrences__expense_id=expense_id,
        ).update(category=category, updated_at=timestamp)
        evaluate_expense_for_challenges(expense_id)
    return bool(changed)


def assign_schedule_if_uncategorised(schedule_id, category):
    default = get_default_category(category.user)
    return bool(RecurringExpense.objects.filter(
        pk=schedule_id, user_id=category.user_id, category=default,
    ).update(category=category, updated_at=timezone.now()))


def move_to_default(category):
    default = get_default_category(category.user)
    timestamp = timezone.now()
    RecurringExpense.objects.filter(user_id=category.user_id, category=category).update(
        category=default, updated_at=timestamp,
    )
    return expenses_in(category).update(category=default, updated_at=timestamp)
