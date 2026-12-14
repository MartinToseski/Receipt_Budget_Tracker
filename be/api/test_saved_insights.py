from django.contrib.auth import get_user_model
from django.urls import reverse
from django.utils import timezone
from rest_framework.authtoken.models import Token
from rest_framework.test import APITestCase

from .categorisation.service import get_default_category
from .models import Category, Expense, MonthlyReport


class SavedInsightsTests(APITestCase):
    def setUp(self):
        users = get_user_model().objects
        self.owner = users.create_user(username="insights-owner")
        self.other = users.create_user(username="insights-other")
        self.authenticate(self.owner)

    def authenticate(self, user):
        token, _ = Token.objects.get_or_create(user=user)
        self.client.credentials(HTTP_AUTHORIZATION=f"Token {token.key}")

    def test_visualisation_crud_validation_and_ownership(self):
        collection = reverse("visualisation-list")
        chart = {
            "name": "Food in March",
            "chart_type": "donut",
            "date_from": "2026-03-01",
            "date_to": "2026-03-11",
            "categories": ["food"],
        }
        created = self.client.post(collection, chart, format="json")
        self.assertEqual(created.status_code, 201)
        pk = created.json()["id"]
        resource = reverse("visualisation-detail", args=[pk])
        self.assertEqual(self.client.get(collection).json(), [{"id": pk, **chart}])
        self.assertEqual(self.client.get(resource).json(), {"id": pk, **chart})

        for changes in (
            {"date_to": "2026-02-28"},
            {"chart_type": "pie"},
            {"categories": "food"},
        ):
            with self.subTest(changes=changes):
                self.assertEqual(self.client.patch(resource, changes, format="json").status_code, 400)
        changes = {
            "name": "July trend",
            "chart_type": "line",
            "date_from": "2026-07-01",
            "date_to": "2026-07-11",
            "categories": ["food", "travel"],
        }
        self.assertEqual(self.client.put(resource, changes, format="json").json(), {"id": pk, **changes})

        self.authenticate(self.other)
        self.assertEqual(self.client.get(collection).json(), [])
        self.assertEqual(self.client.get(resource).status_code, 404)
        self.assertEqual(self.client.patch(resource, {"name": "Other"}).status_code, 404)
        self.assertEqual(self.client.delete(resource).status_code, 404)

        self.authenticate(self.owner)
        self.assertEqual(self.client.delete(resource).status_code, 204)
        self.assertEqual(self.client.get(collection).json(), [])

    def test_reports_use_live_expenses_and_previous_calendar_month(self):
        def expense(on, amount, category="food", user=None):
            user = user or self.owner
            if category:
                category_obj, _ = Category.objects.get_or_create(
                    user=user, name=category, defaults={"icon": "shopping_cart"},
                )
            else:
                category_obj = get_default_category(user)
            Expense.objects.create(
                user=user, merchant="Store", date=on, amount=amount, category=category_obj,
            )

        expense("2026-02-01", "20.00")
        expense("2026-01-31", "99.00")
        expense("2026-03-02", "15.00")
        expense("2026-03-03", "10.00")
        expense("2026-03-31", "15.00", "")
        expense("2026-03-31", "999.00", user=self.other)

        collection = reverse("monthly-report-list")
        payload = {"month": 3, "year": 2026}
        response = self.client.post(collection, payload, format="json")
        self.assertEqual(response.status_code, 201)
        report = response.json()
        self.assertEqual(report["month"], 3)
        self.assertEqual(report["year"], 2026)
        self.assertEqual(report["expense_count"], 3)
        self.assertEqual(report["total_spending"], "40.00")
        self.assertEqual(report["average_spending"], "13.33")
        self.assertEqual(report["daily_average"], "1.29")
        self.assertEqual(report["min_spending"], "10.00")
        self.assertEqual(report["max_spending"], "15.00")
        self.assertEqual(report["top_category"], "food")
        self.assertEqual(report["category_totals"], [
            {"category": "food", "total": "25.00", "expense_count": 2},
            {"category": "Uncategorised", "total": "15.00", "expense_count": 1},
        ])
        self.assertEqual(report["trend"], {
            "direction": "increasing",
            "previous_period": {"date_from": "2026-02-01", "date_to": "2026-02-28"},
            "previous_total": "20.00",
            "percentage_change": 100.0,
        })
        resource = reverse("monthly-report-detail", args=[report["id"]])
        self.assertEqual(self.client.get(collection).json(), [report])
        self.assertEqual(self.client.get(resource).json(), report)

        expense("2026-03-15", "10.00")
        refreshed = self.client.post(collection, payload, format="json")
        self.assertEqual(refreshed.status_code, 200)
        self.assertEqual(refreshed.json()["id"], report["id"])
        self.assertEqual(refreshed.json()["generated_at"], report["generated_at"])
        self.assertEqual(refreshed.json()["total_spending"], "50.00")
        self.assertEqual(MonthlyReport.objects.filter(user=self.owner).count(), 1)
        self.assertEqual(self.client.get(resource).json(), refreshed.json())

        self.authenticate(self.other)
        self.assertEqual(self.client.get(collection).json(), [])
        self.assertEqual(self.client.get(resource).status_code, 404)
        separate = self.client.post(collection, payload, format="json").json()
        self.assertNotEqual(separate["id"], report["id"])
        self.assertEqual(separate["total_spending"], "999.00")

    def test_empty_report_and_invalid_period(self):
        collection = reverse("monthly-report-list")
        response = self.client.post(collection, {"month": 5, "year": 2026})
        self.assertEqual(response.status_code, 201)
        report = response.json()
        self.assertEqual(report["expense_count"], 0)
        self.assertEqual(report["daily_average"], "0.00")
        self.assertEqual(report["category_totals"], [])
        self.assertEqual(report["trend"]["direction"], "stable")
        self.assertIsNone(report["trend"]["percentage_change"])
        self.assertEqual(self.client.post(collection, {"month": 13, "year": 2026}).status_code, 400)
        self.assertEqual(self.client.post(collection, {"month": 1, "year": 0}).status_code, 400)

    def test_reports_reject_current_and_future_months(self):
        today = timezone.localdate()
        current = (today.year, today.month)
        future = (
            today.year + (1 if today.month == 12 else 0),
            1 if today.month == 12 else today.month + 1,
        )
        for year, month in (current, future):
            with self.subTest(year=year, month=month):
                response = self.client.post(
                    reverse("monthly-report-list"),
                    {"month": month, "year": year},
                    format="json",
                )
                self.assertEqual(response.status_code, 400)

    def test_different_date_ranges_create_distinct_reports_and_exact_duplicates_reuse(self):
        collection = reverse("monthly-report-list")
        first = self.client.post(
            collection,
            {"date_from": "2026-03-01", "date_to": "2026-03-10"},
            format="json",
        )
        second = self.client.post(
            collection,
            {"date_from": "2026-03-01", "date_to": "2026-03-15"},
            format="json",
        )
        duplicate = self.client.post(
            collection,
            {"date_from": "2026-03-01", "date_to": "2026-03-10"},
            format="json",
        )

        self.assertEqual(first.status_code, 201)
        self.assertEqual(second.status_code, 201)
        self.assertEqual(duplicate.status_code, 200)
        self.assertEqual(first.json()["date_from"], "2026-03-01")
        self.assertEqual(first.json()["date_to"], "2026-03-10")
        self.assertNotEqual(first.json()["id"], second.json()["id"])
        self.assertEqual(first.json()["id"], duplicate.json()["id"])

    def test_saved_insights_require_authentication(self):
        self.client.credentials()
        for name in ("visualisation-list", "monthly-report-list"):
            url = reverse(name)
            with self.subTest(name=name):
                self.assertEqual(self.client.get(url).status_code, 401)
                self.assertEqual(self.client.post(url).status_code, 401)

    def test_only_owner_can_delete_report_without_affecting_expenses_or_other_reports(self):
        expense = Expense.objects.create(
            user=self.owner, merchant="Store",
            date="2026-03-02", amount="15.00", category=get_default_category(self.owner),
        )
        report = MonthlyReport.objects.create(user=self.owner, month=3, year=2026)
        other_month = MonthlyReport.objects.create(user=self.owner, month=2, year=2026)
        other_users_report = MonthlyReport.objects.create(user=self.other, month=3, year=2026)
        url = reverse("monthly-report-detail", args=[report.id])
        collection = reverse("monthly-report-list")

        self.client.credentials()
        self.assertEqual(self.client.delete(url).status_code, 401)
        self.authenticate(self.other)
        self.assertEqual(self.client.delete(url).status_code, 404)
        self.assertTrue(MonthlyReport.objects.filter(pk=report.id).exists())

        self.authenticate(self.owner)
        self.assertEqual(self.client.delete(url).status_code, 204)
        self.assertEqual(self.client.get(url).status_code, 404)
        self.assertEqual([row["id"] for row in self.client.get(collection).json()], [other_month.id])
        self.assertTrue(Expense.objects.filter(pk=expense.id, amount="15.00").exists())
        self.assertTrue(MonthlyReport.objects.filter(pk=other_users_report.id).exists())
