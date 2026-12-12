"""The only module that reads or writes Expense.category / ExpenseItem.category.

Interim link by name: the text holds the category name, "" means the default category.
The later FK migration changes only this file.
"""
from django.db.models import Q
from django.db.models.functions import Lower
from django.utils import timezone

from ..models import Category, Expense, ExpenseItem, RecurringExpense


def _default_text_q():
    from .service import DEFAULT_CATEGORY_NAME
    return Q(category="") | Q(category__iexact=DEFAULT_CATEGORY_NAME)


def expenses_in(category):
    expenses = Expense.objects.filter(user=category.user)
    if not category.is_default:
        return expenses.filter(category__iexact=category.name)
    # The default category also gets "" and names that match no category.
    other_names = Category.objects.filter(user=category.user, is_default=False).values(n=Lower("name"))
    return expenses.alias(c=Lower("category")).exclude(c__in=other_names)


def assign(expense, category):
    expense.category = category.name
    expense.save(update_fields=["category", "updated_at"])


def assign_if_uncategorised(expense_id, category):
    # One conditional UPDATE, so a late LLM answer never overwrites the user's choice.
    changed = (
        Expense.objects.filter(id=expense_id, user=category.user)
        .filter(_default_text_q())
        .update(category=category.name, updated_at=timezone.now())
    )
    if changed:
        # Reuse the category on later runs of a schedule seeded by an expense.
        RecurringExpense.objects.filter(
            user=category.user, occurrences__expense_id=expense_id
        ).filter(_default_text_q()).update(category=category.name, updated_at=timezone.now())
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
            user=expense.user, is_default=False, name__iexact=expense.category
        ).first()
        if match:
            return match
    return get_default_category(expense.user)
