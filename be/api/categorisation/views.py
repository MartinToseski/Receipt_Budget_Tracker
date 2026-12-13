import logging
import re
import threading
from decimal import Decimal

from django.conf import settings
from django.db import connection, transaction
from django.db.models import Count, Sum
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from ..models import Category, Expense, RecurringExpense
from . import links
from .llm_client import LLMTimeout, LLMUnavailable, get_llm
from .serializers import AssignCategorySerializer, CategorySerializer
from .service import get_default_category

logger = logging.getLogger(__name__)


def _parse_month(value):
    if value is None:
        today = timezone.localdate()
        return today.year, today.month
    match = re.fullmatch(r"(\d{4})-(\d{2})", value)
    if not match or not 1 <= int(match.group(2)) <= 12:
        raise ValidationError({"month": ["Use the format YYYY-MM, for example 2026-11."]})
    return int(match.group(1)), int(match.group(2))


def _with_totals(category, year, month):
    totals = links.expenses_in(category).filter(date__year=year, date__month=month).aggregate(
        spent=Sum("amount"), count=Count("id")
    )
    category.spent = totals["spent"] or Decimal("0")
    category.expense_count = totals["count"]
    return category


class CategoryController(
    mixins.CreateModelMixin,
    mixins.RetrieveModelMixin,
    mixins.UpdateModelMixin,
    mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    """«control» CategoryController (robustness diagrams 2.1.1–2.1.5: UC1 assign, UC2 categorise automatically, UC3 create, UC4 delete, UC5 update)."""

    serializer_class = CategorySerializer
    http_method_names = ["get", "post", "patch", "delete", "head", "options"]  # PUT only on the UC1 URL (urls.py)

    def get_queryset(self):
        get_default_category(self.request.user)  # users created before categorisation get one too
        return Category.objects.filter(user=self.request.user)

    def get_object(self):
        today = timezone.localdate()
        return _with_totals(super().get_object(), today.year, today.month)

    def perform_create(self, serializer):
        category = serializer.save(user=self.request.user)
        today = timezone.localdate()
        _with_totals(category, today.year, today.month)

    @transaction.atomic
    def perform_update(self, serializer):
        old_name = serializer.instance.name
        category = serializer.save()
        if category.name != old_name:
            links.rename(category, old_name, category.name)
        today = timezone.localdate()
        _with_totals(category, today.year, today.month)

    def destroy(self, request, pk=None):
        category = self.get_object()
        if category.isDefault:
            return Response({"detail": "The default category can't be deleted."}, status=status.HTTP_409_CONFLICT)
        with transaction.atomic():
            moved = links.move_to_default(category)
            category.delete()
        return Response({
            "moved_expenses": moved,
            "default_category_id": get_default_category(request.user).id,
        })

    def assign_to_expense(self, request, pk=None):
        """UC1: assign a category to an expense manually. pk is the expense id."""
        expense = get_object_or_404(Expense, pk=pk, user=request.user)
        serializer = AssignCategorySerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        category = serializer.validated_data["category_id"]
        changed = links.category_of(expense).pk != category.pk
        if changed:
            links.assign(expense, category)
        today = timezone.localdate()
        return Response({
            "expense_id": expense.id,
            "category": CategorySerializer(_with_totals(category, today.year, today.month)).data,
            "changed": changed,
        })

    def retry_auto_categorisation(self, request, pk=None):
        """UC2: start automatic categorisation again for an uncategorised expense. pk is the expense id."""
        expense = get_object_or_404(Expense, pk=pk, user=request.user)
        if not links.category_of(expense).isDefault:
            return Response({"detail": "This expense already has a category."}, status=status.HTTP_409_CONFLICT)
        CategoryController.start_auto_categorisation(expense.id)
        return Response({"detail": "Categorisation started."}, status=status.HTTP_202_ACCEPTED)

    # UC2: automatic categorisation. Outcomes are only logged (the DB schema has no result table);
    # the client reads the expense again.

    @classmethod
    def start_auto_categorisation(cls, expense_id):
        """UC2: run after the save. Never raises, so the save is never affected."""
        cls._start(expense_id, schedule=False)

    @classmethod
    def start_schedule_categorisation(cls, schedule_id):
        cls._start(schedule_id, schedule=True)

    @classmethod
    def _start(cls, record_id, *, schedule):
        if settings.CATEGORISATION_RUN_INLINE:
            cls._auto_categorise_safely(record_id, schedule)
        else:
            threading.Thread(
                target=cls._auto_categorise_in_thread, args=(record_id, schedule), daemon=True
            ).start()

    @classmethod
    def _auto_categorise_in_thread(cls, record_id, schedule):
        try:
            cls._auto_categorise_safely(record_id, schedule)
        finally:
            connection.close()

    @classmethod
    def _auto_categorise_safely(cls, record_id, schedule):
        try:
            if schedule:
                cls.auto_categorise_schedule(record_id)
            else:
                cls.auto_categorise(record_id)
        except Exception:
            logger.exception(
                "categorisation failed %s=%s", "schedule" if schedule else "expense", record_id
            )

    @classmethod
    def auto_categorise(cls, expense_id, llm=None):
        expense = Expense.objects.filter(pk=expense_id).select_related("user").first()
        if expense is None:
            return None
        item_names = [item.product_name for item in expense.items.all() if not item.is_summary]
        return cls._categorise(
            expense, expense.merchant, item_names, links.assign_if_uncategorised, "expense", llm
        )

    @classmethod
    def auto_categorise_schedule(cls, schedule_id):
        schedule = RecurringExpense.objects.filter(pk=schedule_id).select_related("user").first()
        if schedule is None:
            return None
        return cls._categorise(
            schedule, schedule.name, [], links.assign_schedule_if_uncategorised, "schedule"
        )

    @classmethod
    def _categorise(cls, record, merchant, item_names, assign, kind, llm=None):
        if not links.category_of(record).isDefault:
            return cls._log_outcome("skipped", record.pk, 0, kind)
        categories = list(Category.objects.filter(user=record.user, isDefault=False))
        if not categories:
            return cls._log_outcome("not_recognised", record.pk, 0, kind)

        llm = llm or get_llm()
        names = [c.name for c in categories]
        outcome, attempts = "timeout", 0
        for attempts in range(1, settings.LLM_MAX_RETRIES + 2):
            try:
                answer = llm.suggest_category(
                    merchant, item_names, names, timeout=settings.LLM_TIMEOUT_SECONDS
                )
            except LLMTimeout:
                outcome = "timeout"
                continue
            except LLMUnavailable:
                outcome = "unavailable"
                break
            category = cls._match_category(answer, categories)
            if category is None:
                outcome = "not_recognised"
            elif assign(record.pk, category):
                outcome = "assigned"
            else:
                outcome = "skipped"  # the user chose a category in the meantime
            break
        return cls._log_outcome(outcome, record.pk, attempts, kind)

    @staticmethod
    def _match_category(answer, categories):
        if not isinstance(answer, str):
            return None
        wanted = answer.strip().casefold()
        return next((c for c in categories if c.name.strip().casefold() == wanted), None)

    @staticmethod
    def _log_outcome(outcome, record_id, attempts, kind):
        # No merchant, items or amounts in the log.
        logger.info("categorisation outcome=%s %s=%s attempts=%s", outcome, kind, record_id, attempts)
        return outcome


class ExpenseCategoryController(APIView):
    """«control» ExpenseCategoryController (robustness diagram 2.1.6: UC6 view categories with expense count and total spent)."""

    def get(self, request):
        year, month = _parse_month(request.query_params.get("month"))
        get_default_category(request.user)  # users created before categorisation get one too
        categories = Category.objects.filter(user=request.user)
        # shortcut: one totals query per category, fine for a personal list; aggregate in SQL if lists get long.
        categories = [_with_totals(c, year, month) for c in categories]
        categories.sort(key=lambda c: (-c.spent, c.name.casefold()))
        default = next(c for c in categories if c.isDefault)
        return Response({
            "month": f"{year:04d}-{month:02d}",
            "total_spent": f"{sum(c.spent for c in categories):.2f}",
            "uncategorised_count": default.expense_count,
            "categories": CategorySerializer(categories, many=True).data,
        })
