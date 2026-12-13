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

from ..models import Category, Expense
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
        if settings.CATEGORISATION_RUN_INLINE:
            cls._auto_categorise_safely(expense_id)
        else:
            threading.Thread(target=cls._auto_categorise_in_thread, args=(expense_id,), daemon=True).start()

    @classmethod
    def _auto_categorise_in_thread(cls, expense_id):
        try:
            cls._auto_categorise_safely(expense_id)
        finally:
            connection.close()

    @classmethod
    def _auto_categorise_safely(cls, expense_id):
        try:
            cls.auto_categorise(expense_id)
        except Exception:
            logger.exception("categorisation failed expense=%s", expense_id)

    @classmethod
    def auto_categorise(cls, expense_id, llm=None):
        llm = llm or get_llm()
        expense = Expense.objects.filter(pk=expense_id).select_related("user").first()
        if expense is None:
            return None
        if not links.category_of(expense).isDefault:
            return cls._log_outcome("skipped", expense_id, 0)
        categories = list(Category.objects.filter(user=expense.user, isDefault=False))
        if not categories:
            return cls._log_outcome("not_recognised", expense_id, 0)

        item_names = [i.name for i in expense.items.all() if not i.is_summary]
        names = [c.name for c in categories]
        outcome, attempts = "timeout", 0
        for attempts in range(1, settings.LLM_MAX_RETRIES + 2):
            try:
                answer = llm.suggest_category(
                    expense.merchant, item_names, names, timeout=settings.LLM_TIMEOUT_SECONDS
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
            elif links.assign_if_uncategorised(expense_id, category):
                outcome = "assigned"
            else:
                outcome = "skipped"  # the user chose a category in the meantime
            break
        return cls._log_outcome(outcome, expense_id, attempts)

    @staticmethod
    def _match_category(answer, categories):
        if not isinstance(answer, str):
            return None
        wanted = answer.strip().casefold()
        return next((c for c in categories if c.name.strip().casefold() == wanted), None)

    @staticmethod
    def _log_outcome(outcome, expense_id, attempts):
        # No merchant, items or amounts in the log.
        logger.info("categorisation outcome=%s expense=%s attempts=%s", outcome, expense_id, attempts)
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
