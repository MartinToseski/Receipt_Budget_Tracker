import logging
import threading

from django.conf import settings
from django.db import connection

from ..models import Category, Expense, RecurringExpense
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
        cls._start(expense_id, schedule=False)

    @classmethod
    def start_schedule(cls, schedule_id):
        cls._start(schedule_id, schedule=True)

    @classmethod
    def _start(cls, record_id, *, schedule):
        if settings.CATEGORISATION_RUN_INLINE:
            cls._run_safely(record_id, schedule)
        else:
            threading.Thread(
                target=cls._run_in_thread, args=(record_id, schedule), daemon=True
            ).start()

    @classmethod
    def _run_in_thread(cls, record_id, schedule):
        try:
            cls._run_safely(record_id, schedule)
        finally:
            connection.close()

    @classmethod
    def _run_safely(cls, record_id, schedule):
        try:
            controller = cls()
            if schedule:
                controller.run_schedule(record_id)
            else:
                controller.run(record_id)
        except Exception:
            logger.exception(
                "categorisation failed %s=%s", "schedule" if schedule else "expense", record_id
            )

    def run(self, expense_id):
        expense = Expense.objects.filter(pk=expense_id).select_related("user").first()
        if expense is None:
            return None
        item_names = [item.product_name for item in expense.items.all() if not item.is_summary]
        return self._categorise(
            expense, expense.merchant, item_names, links.assign_if_uncategorised, "expense"
        )

    def run_schedule(self, schedule_id):
        schedule = RecurringExpense.objects.filter(pk=schedule_id).select_related("user").first()
        if schedule is None:
            return None
        return self._categorise(
            schedule, schedule.name, [], links.assign_schedule_if_uncategorised, "schedule"
        )

    def _categorise(self, record, merchant, item_names, assign, kind):
        if not links.category_of(record).is_default:
            return self._log("skipped", record.pk, 0, kind)
        categories = list(Category.objects.filter(user=record.user, is_default=False))
        if not categories:
            return self._log("not_recognised", record.pk, 0, kind)

        names = [c.name for c in categories]
        outcome, attempts = "timeout", 0
        for attempts in range(1, settings.LLM_MAX_RETRIES + 2):
            try:
                answer = self.llm.suggest_category(
                    merchant, item_names, names, timeout=settings.LLM_TIMEOUT_SECONDS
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
            elif assign(record.pk, category):
                outcome = "assigned"
            else:
                outcome = "skipped"  # the user chose a category in the meantime
            break
        return self._log(outcome, record.pk, attempts, kind)

    @staticmethod
    def _match(answer, categories):
        if not isinstance(answer, str):
            return None
        wanted = answer.strip().casefold()
        return next((c for c in categories if c.name.strip().casefold() == wanted), None)

    @staticmethod
    def _log(outcome, record_id, attempts, kind):
        # No merchant, items or amounts in the log.
        logger.info("categorisation outcome=%s %s=%s attempts=%s", outcome, kind, record_id, attempts)
        return outcome
