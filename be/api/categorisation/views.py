import re
from decimal import Decimal

from django.db import transaction
from django.db.models import Count, Sum
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from ..models import Category, Expense
from . import links
from .serializers import CategorySerializer, ExpenseCategorySerializer
from .service import AutoCategorisationController, get_default_category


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


class CategoryController(viewsets.ModelViewSet):
    """«control» CategoryController (robustness diagrams UC3 create, UC4 delete, UC5 update, UC6 view)."""

    serializer_class = CategorySerializer
    http_method_names = ["get", "post", "patch", "delete", "head", "options"]

    def get_queryset(self):
        get_default_category(self.request.user)  # users created before categorisation get one too
        return Category.objects.filter(user=self.request.user)

    def list(self, request):
        year, month = _parse_month(request.query_params.get("month"))
        # shortcut: one totals query per category, fine for a personal list; aggregate in SQL if lists get long.
        categories = [_with_totals(c, year, month) for c in self.get_queryset()]
        categories.sort(key=lambda c: (-c.spent, c.name.casefold()))
        default = next(c for c in categories if c.is_default)
        return Response({
            "month": f"{year:04d}-{month:02d}",
            "total_spent": f"{sum(c.spent for c in categories):.2f}",
            "uncategorised_count": default.expense_count,
            "categories": CategorySerializer(categories, many=True).data,
        })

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
        if category.is_default:
            return Response({"detail": "The default category can't be deleted."}, status=status.HTTP_409_CONFLICT)
        with transaction.atomic():
            moved = links.move_to_default(category)
            category.delete()
        return Response({
            "moved_expenses": moved,
            "default_category_id": get_default_category(request.user).id,
        })


class ExpenseCategoryController(APIView):
    """«control» ExpenseCategoryController (robustness diagram UC1: assign category to expense manually)."""

    def put(self, request, pk):
        expense = get_object_or_404(Expense, pk=pk, user=request.user)
        serializer = ExpenseCategorySerializer(data=request.data, context={"request": request})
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


class ExpenseCategorisationView(APIView):
    """Starts AutoCategorisationController (UC2) again for an expense that is still uncategorised."""

    def post(self, request, pk):
        expense = get_object_or_404(Expense, pk=pk, user=request.user)
        if not links.category_of(expense).is_default:
            return Response({"detail": "This expense already has a category."}, status=status.HTTP_409_CONFLICT)
        AutoCategorisationController.start(expense.id)
        return Response({"detail": "Categorisation started."}, status=status.HTTP_202_ACCEPTED)
