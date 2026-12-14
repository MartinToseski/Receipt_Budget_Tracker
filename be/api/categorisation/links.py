from django.db.models import Q
from django.db.models.functions import Lower
from django.utils import timezone

from ..models import Category, Expense, ExpenseItem
from ..challenges.challenge_service import evaluate_expense_for_challenges


def _default_text_q():
    from .service import DEFAULT_CATEGORY_NAME
    return Q(category="") | Q(category__iexact=DEFAULT_CATEGORY_NAME)


def expenses_in(category):
    expenses = Expense.objects.filter(user=category.user)
    if not category.isDefault:
        return expenses.filter(category__iexact=category.name)
    other_names = Category.objects.filter(user=category.user, isDefault=False).values(n=Lower("name"))
    return expenses.alias(c=Lower("category")).exclude(c__in=other_names)


def assign(expense, category):
    expense.category = category.name
    expense.save(update_fields=["category", "updated_at"])
    evaluate_expense_for_challenges(expense.pk)


def assign_if_uncategorised(expense_id, category):
    changed = (
        Expense.objects.filter(id=expense_id, user=category.user)
        .filter(_default_text_q())
        .update(category=category.name, updated_at=timezone.now())
    )
    if changed:
        RecurringExpense.objects.filter(
            user=category.user, occurrences__expense_id=expense_id
        ).filter(_default_text_q()).update(category=category.name, updated_at=timezone.now())
        evaluate_expense_for_challenges(expense_id)
    return changed > 0


def assign_schedule_if_uncategorised(schedule_id, category):
    return RecurringExpense.objects.filter(id=schedule_id, user=category.user).filter(
        _default_text_q()
    ).update(category=category.name, updated_at=timezone.now()) > 0


def rename(category, old_name, new_name):
    ExpenseItem.objects.filter(expense__user=category.user, category__iexact=old_name).update(category=new_name)
    RecurringExpense.objects.filter(user=category.user, category__iexact=old_name).update(
        category=new_name, updated_at=timezone.now()
    )
    return Expense.objects.filter(user=category.user, category__iexact=old_name).update(
        category=new_name, updated_at=timezone.now()
    )


def move_to_default(category):
    ExpenseItem.objects.filter(expense__user=category.user, category__iexact=category.name).update(category="")
    RecurringExpense.objects.filter(user=category.user, category__iexact=category.name).update(
        category="", updated_at=timezone.now()
    )
    return Expense.objects.filter(user=category.user, category__iexact=category.name).update(
        category="", updated_at=timezone.now()
    )


def category_of(expense):
    from .service import get_default_category
    if expense.category:
        match = Category.objects.filter(
            user=expense.user, isDefault=False, name__iexact=expense.category
        ).first()
        if match:
            return match
    return get_default_category(expense.user)