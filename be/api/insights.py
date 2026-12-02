from calendar import monthrange
from datetime import date, timedelta
from decimal import Decimal

from django.db.models import Avg, Count, Max, Min, Sum, Value
from django.db.models.functions import Coalesce, NullIf, Trim
from django.utils.dateparse import parse_date
from rest_framework import mixins, serializers, status, viewsets
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Expense, MonthlyReport, Visualisation


def calculate_spending(user, date_from, date_to, previous_start, previous_end, categories=()):
    user_expenses = Expense.objects.filter(user=user).annotate(
        category_name=Coalesce(NullIf(Trim("category"), Value("")), Value("Uncategorised")),
    )
    if categories:
        user_expenses = user_expenses.filter(category_name__in=categories)

    expenses = user_expenses.filter(date__range=(date_from, date_to))

    statistics = expenses.aggregate(
        total=Sum("amount"),
        average=Avg("amount"),
        minimum=Min("amount"),
        maximum=Max("amount"),
        count=Count("id"),
    )

    total = statistics["total"] or Decimal("0.00")
    average = statistics["average"] or Decimal("0.00")
    minimum = statistics["minimum"] or Decimal("0.00")
    maximum = statistics["maximum"] or Decimal("0.00")

    category_totals = (
        expenses.values("category_name")
        .annotate(total=Sum("amount"), expense_count=Count("id"))
        .order_by("-total", "category_name")
    )
    daily_totals = (
        expenses.values("date")
        .annotate(total=Sum("amount"))
        .order_by("date")
    )

    previous_expenses = user_expenses.filter(
        date__range=(previous_start, previous_end),
    )

    previous_result = previous_expenses.aggregate(
        total=Sum("amount")
    )

    previous_total = (
        previous_result["total"]
        or Decimal("0.00")
    )

    if total > previous_total:
        trend = "increasing"
    elif total < previous_total:
        trend = "decreasing"
    else:
        trend = "stable"

    percentage_change = None

    if previous_total != 0:
        percentage_change = (
            (total - previous_total)
            / abs(previous_total)
            * Decimal("100")
        )

    formatted_categories = []

    for category in category_totals:
        formatted_categories.append({
            "category": category["category_name"],
            "total": f"{category['total']:.2f}",
            "expense_count": category["expense_count"],
        })

    return {
        "period": {
            "date_from": date_from,
            "date_to": date_to,
        },

        "expense_count": statistics["count"],

        "total_spending": f"{total:.2f}",
        "average_spending": f"{average:.2f}",
        "daily_average": f"{total / ((date_to - date_from).days + 1):.2f}",
        "min_spending": f"{minimum:.2f}",
        "max_spending": f"{maximum:.2f}",

        "top_category": formatted_categories[0]["category"] if formatted_categories else "",

        "category_totals": formatted_categories,
        "daily_totals": [
            {"date": row["date"], "total": f"{row['total']:.2f}"}
            for row in daily_totals
        ],

        "trend": {
            "direction": trend,
            "previous_period": {
                "date_from": previous_start,
                "date_to": previous_end,
            },
            "previous_total": f"{previous_total:.2f}",
            "percentage_change": (
                round(percentage_change, 2)
                if percentage_change is not None
                else None
            ),
        },
    }


class SpendingAnalysisView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        date_from_text = request.query_params.get("date_from")
        date_to_text = request.query_params.get("date_to")

        if not date_from_text or not date_to_text:
            return Response(
                {
                    "detail": "date_from and date_to are required."
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            date_from = parse_date(date_from_text)
            date_to = parse_date(date_to_text)
        except ValueError:
            date_from = date_to = None

        if (
            date_from is None
            or date_to is None
            or date_from.isoformat() != date_from_text
            or date_to.isoformat() != date_to_text
        ):
            return Response(
                {
                    "detail": "Dates must use YYYY-MM-DD format."
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        if date_from > date_to:
            return Response(
                {
                    "detail": "date_from cannot be after date_to."
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        period_days = (date_to - date_from).days + 1
        if (date_from - date.min).days < period_days:
            return Response(
                {"detail": "The previous period falls outside the supported date range."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        previous_start = date_from - timedelta(days=period_days)
        previous_end = date_from - timedelta(days=1)

        return Response(calculate_spending(
            request.user, date_from, date_to, previous_start, previous_end,
            request.query_params.getlist("category"),
        ))


class VisualisationSerializer(serializers.ModelSerializer):
    categories = serializers.ListField(
        child=serializers.CharField(max_length=100), required=False,
    )

    class Meta:
        model = Visualisation
        fields = ("id", "name", "chart_type", "date_from", "date_to", "categories")
        read_only_fields = ("id",)

    def validate_categories(self, categories):
        return list(dict.fromkeys(categories))

    def validate(self, attrs):
        instance = self.instance
        date_from = attrs.get("date_from", getattr(instance, "date_from", None))
        date_to = attrs.get("date_to", getattr(instance, "date_to", None))
        if date_from > date_to:
            raise serializers.ValidationError({"date_to": "Must be on or after date_from."})
        if (date_from - date.min).days < (date_to - date_from).days + 1:
            raise serializers.ValidationError({"date_from": "Previous period is outside the supported date range."})
        return attrs


class VisualisationViewSet(viewsets.ModelViewSet):
    permission_classes = [IsAuthenticated]
    serializer_class = VisualisationSerializer

    def get_queryset(self):
        return Visualisation.objects.filter(user=self.request.user).order_by("id")

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class MonthlyReportSerializer(serializers.ModelSerializer):
    month = serializers.IntegerField(min_value=1, max_value=12)
    year = serializers.IntegerField(min_value=2, max_value=9999)

    class Meta:
        model = MonthlyReport
        fields = ("id", "month", "year", "generated_at")
        read_only_fields = ("id", "generated_at")

    def to_representation(self, instance):
        data = super().to_representation(instance)
        start = date(instance.year, instance.month, 1)
        end = start.replace(day=monthrange(instance.year, instance.month)[1])
        previous_end = start - timedelta(days=1)
        analysis = calculate_spending(
            instance.user, start, end, previous_end.replace(day=1), previous_end,
        )
        return {**data, **analysis}


class MonthlyReportViewSet(
    mixins.ListModelMixin, mixins.RetrieveModelMixin, mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    permission_classes = [IsAuthenticated]
    serializer_class = MonthlyReportSerializer

    def get_queryset(self):
        return (
            MonthlyReport.objects.filter(user=self.request.user)
            .select_related("user")
            .order_by("-year", "-month")
        )

    def create(self, request):
        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        report, created = MonthlyReport.objects.get_or_create(
            user=request.user, **serializer.validated_data,
        )
        # Keep the original history entry and always calculate from current expenses.
        return Response(
            self.get_serializer(report).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )
