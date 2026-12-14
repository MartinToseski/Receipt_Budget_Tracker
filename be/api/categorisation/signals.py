from django.conf import settings
from django.db import transaction
from django.db.models.signals import post_save
from django.dispatch import receiver

from ..models import Expense
from ..challenges.challenge_service import evaluate_expense_for_challenges
from .service import create_starter_categories, get_default_category


@receiver(post_save, sender=settings.AUTH_USER_MODEL)
def create_default_category(sender, instance, created, raw=False, **kwargs):
    if created and not raw:
        get_default_category(instance)
        create_starter_categories(instance)


@receiver(post_save, sender=Expense)
def categorise_new_expense(sender, instance, created, raw=False, **kwargs):
    if created and not raw:
        from .views import CategoryController

        expense_id = instance.pk
        transaction.on_commit(lambda: CategoryController.start_auto_categorisation(expense_id))
        transaction.on_commit(lambda: evaluate_expense_for_challenges(expense_id))
