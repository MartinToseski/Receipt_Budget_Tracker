import logging
import threading

from django.conf import settings
from django.db import connection

from ..models import Category, Expense
from . import links
from .llm_client import LLMTimeout, LLMUnavailable, get_llm

logger = logging.getLogger(__name__)

DEFAULT_CATEGORY_NAME = "Uncategorised"
DEFAULT_CATEGORY_ICON = "inbox"

# Given to each new user, so automatic categorisation has categories to pick from at once.
STARTER_CATEGORIES = [
    ("Groceries", "shopping_cart"),
    ("Eating out", "restaurant"),
    ("Transport", "directions_car"),
    ("Housing", "home"),
    ("Entertainment", "movie"),
    ("Subscriptions", "music_note"),
    ("Coffee", "coffee"),
    ("Gifts", "card_giftcard"),
]


def get_default_category(user):
    category, _ = Category.objects.get_or_create(
        user=user,
        is_default=True,
        defaults={"name": DEFAULT_CATEGORY_NAME, "icon": DEFAULT_CATEGORY_ICON},
    )
    return category


def create_starter_categories(user):
    Category.objects.bulk_create(
        [Category(user=user, name=name, icon=icon) for name, icon in STARTER_CATEGORIES],
        ignore_conflicts=True,  # keeps any category the user already has
    )


class AutoCategorisationController:
    """«control» AutoCategorisationController (robustness diagram UC2: categorise expense automatically).

    Outcomes are only logged (the DB schema has no result table); the client reads the expense again.
    """

    def __init__(self, llm=None):
        self.llm = llm or get_llm()

    @classmethod
    def start(cls, expense_id):
        """Run after the save. Never raises, so the save is never affected."""
        if settings.CATEGORISATION_RUN_INLINE:
            cls._run_safely(expense_id)
        else:
            threading.Thread(target=cls._run_in_thread, args=(expense_id,), daemon=True).start()

    @classmethod
    def _run_in_thread(cls, expense_id):
        try:
            cls._run_safely(expense_id)
        finally:
            connection.close()

    @classmethod
    def _run_safely(cls, expense_id):
        try:
            cls().run(expense_id)
        except Exception:
            logger.exception("categorisation failed expense=%s", expense_id)

    def run(self, expense_id):
        expense = Expense.objects.filter(pk=expense_id).select_related("user").first()
        if expense is None:
            return None
        if not links.category_of(expense).is_default:
            return self._log("skipped", expense_id, 0)
        categories = list(Category.objects.filter(user=expense.user, is_default=False))
        if not categories:
            return self._log("not_recognised", expense_id, 0)

        item_names = [i.name for i in expense.items.all() if not i.is_summary]
        names = [c.name for c in categories]
        outcome, attempts = "timeout", 0
        for attempts in range(1, settings.LLM_MAX_RETRIES + 2):
            try:
                answer = self.llm.suggest_category(
                    expense.merchant, item_names, names, timeout=settings.LLM_TIMEOUT_SECONDS
                )
            except LLMTimeout:
                outcome = "timeout"
                continue
            except LLMUnavailable:
                outcome = "unavailable"
                break
            category = self._match(answer, categories)
            if category is None:
                outcome = "not_recognised"
            elif links.assign_if_uncategorised(expense_id, category):
                outcome = "assigned"
            else:
                outcome = "skipped"  # the user chose a category in the meantime
            break
        return self._log(outcome, expense_id, attempts)

    @staticmethod
    def _match(answer, categories):
        if not isinstance(answer, str):
            return None
        wanted = answer.strip().casefold()
        return next((c for c in categories if c.name.strip().casefold() == wanted), None)

    @staticmethod
    def _log(outcome, expense_id, attempts):
        # No merchant, items or amounts in the log.
        logger.info("categorisation outcome=%s expense=%s attempts=%s", outcome, expense_id, attempts)
        return outcome
