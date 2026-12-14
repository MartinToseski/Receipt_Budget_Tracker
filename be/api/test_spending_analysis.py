from django.contrib.auth import get_user_model
from django.urls import reverse
from rest_framework.authtoken.models import Token
from rest_framework.test import APITestCase

from .categorisation.service import get_default_category
from .models import Category, Expense


class SpendingAnalysisTests(APITestCase):
    def setUp(self):
        self.user = get_user_model().objects.create_user(username="analysis")
        token = Token.objects.create(user=self.user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Token {token.key}")
        self.url = reverse("spending-analysis")
        self.period = {"date_from": "2026-03-01", "date_to": "2026-03-03"}

    def expense(self, date, amount, category="", user=None):
        user = user or self.user
        if category:
            category_obj, _ = Category.objects.get_or_create(
                user=user, name=category.strip(), defaults={"icon": "shopping_cart"},
            )
        else:
            category_obj = get_default_category(user)
        Expense.objects.create(
            user=user,
            merchant="Test merchant",
            date=date,
            amount=amount,
            category=category_obj,
        )

    def test_summary_groups_expenses_and_compares_adjacent_equal_period(self):
        self.expense("2026-03-01", "8.00", "Food")
        self.expense("2026-03-01", "4.00", " Food ")
        self.expense("2026-03-03", "3.00", "")
        self.expense("2026-02-26", "5.00", "Food")
        self.expense("2026-02-28", "5.00", "Transport")
        self.expense("2026-02-25", "99.00")
        self.expense("2026-03-04", "99.00")
        other = get_user_model().objects.create_user(username="other-analysis")
        self.expense("2026-03-01", "200.00", "Food", other)
        self.expense("2026-02-28", "200.00", "Food", other)

        response = self.client.get(self.url, self.period)
        self.assertEqual(response.status_code, 200)
        data = response.json()
        self.assertEqual(data["total_spending"], "15.00")
        self.assertEqual(data["average_spending"], "5.00")
        self.assertEqual(data["min_spending"], "3.00")
        self.assertEqual(data["max_spending"], "8.00")
        self.assertEqual(data["expense_count"], 3)
        self.assertEqual(data["top_category"], "Food")
        self.assertEqual(data["category_totals"], [
            {"category": "Food", "total": "12.00", "expense_count": 2},
            {"category": "Uncategorised", "total": "3.00", "expense_count": 1},
        ])
        self.assertEqual(data["daily_totals"], [
            {"date": "2026-03-01", "total": "12.00"},
            {"date": "2026-03-03", "total": "3.00"},
        ])
        self.assertEqual(data["trend"], {
            "direction": "increasing",
            "previous_period": {"date_from": "2026-02-26", "date_to": "2026-02-28"},
            "previous_total": "10.00",
            "percentage_change": 50.0,
        })

        filtered = self.client.get(self.url, {**self.period, "category": ["Food"]}).json()
        self.assertEqual(filtered["total_spending"], "12.00")
        self.assertEqual(filtered["trend"]["previous_total"], "5.00")
        self.assertEqual(filtered["trend"]["percentage_change"], 140.0)

    def test_empty_period_and_zero_baseline(self):
        response = self.client.get(self.url, self.period)
        self.assertEqual(response.status_code, 200)
        data = response.json()
        self.assertEqual(data["expense_count"], 0)
        self.assertEqual(data["total_spending"], "0.00")
        self.assertEqual(data["category_totals"], [])
        self.assertEqual(data["daily_totals"], [])
        self.assertEqual(data["trend"]["direction"], "stable")
        self.assertIsNone(data["trend"]["percentage_change"])

    def test_requires_authentication_and_valid_dates(self):
        for start in ("2026-02-30", "2026-3-1", "2026-03-04", "0001-01-01"):
            with self.subTest(start=start):
                response = self.client.get(self.url, {**self.period, "date_from": start})
                self.assertEqual(response.status_code, 400)

        self.client.credentials()
        self.assertEqual(self.client.get(self.url, self.period).status_code, 401)

    def test_same_month_end_date_changes_daily_average_and_comparison(self):
        self.expense("2026-03-02", "15.00", "food")
        self.expense("2026-03-02", "10.00", "food")
        self.expense("2026-03-02", "15.00")
        self.expense("2026-03-12", "30.00")

        for end, daily_average, previous_start in (
            ("2026-03-02", "20.00", "2026-02-27"),
            ("2026-03-11", "3.64", "2026-02-18"),
        ):
            with self.subTest(end=end):
                data = self.client.get(self.url, {**self.period, "date_to": end}).json()
                self.assertEqual(data["period"]["date_to"], end)
                self.assertEqual(data["average_spending"], "13.33")
                self.assertEqual(data["daily_average"], daily_average)
                self.assertEqual(data["daily_totals"], [{"date": "2026-03-02", "total": "40.00"}])
                self.assertEqual(data["trend"]["previous_period"]["date_from"], previous_start)
                self.assertEqual(data["trend"]["direction"], "increasing")
                self.assertIsNone(data["trend"]["percentage_change"])
