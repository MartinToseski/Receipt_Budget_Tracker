import datetime
from decimal import Decimal

from django.contrib.auth.models import User
from django.utils import timezone
from rest_framework.test import APITestCase

from .models import Category, Expense, ExpenseItem


def make_user(email):
    return User.objects.create_user(username=email, email=email, password="pw-Secret-123")


class DefaultCategoryTests(APITestCase):
    def test_new_user_gets_exactly_one_default_category(self):
        user = make_user("a@example.com")
        cats = Category.objects.filter(user=user)
        self.assertEqual(cats.count(), 1)
        self.assertTrue(cats[0].is_default)
        self.assertEqual(cats[0].name, "Uncategorised")
        self.assertEqual(cats[0].icon, "inbox")


def this_month(day=1):
    return timezone.localdate().replace(day=day)


class CategoryApiTestCase(APITestCase):
    def setUp(self):
        self.user = make_user("a@example.com")
        self.client.force_authenticate(self.user)
        self.default = Category.objects.get(user=self.user, is_default=True)

    def make_category(self, name, user=None, icon="shopping_cart"):
        return Category.objects.create(user=user or self.user, name=name, icon=icon)

    def make_expense(self, amount, category="", user=None, date=None, merchant="Shop", items=()):
        expense = Expense.objects.create(
            user=user or self.user, merchant=merchant, amount=Decimal(amount),
            date=date or this_month(), category=category,
        )
        for name in items:
            ExpenseItem.objects.create(expense=expense, name=name, amount=Decimal("1.00"), category=category)
        return expense


class CreateCategoryTests(CategoryApiTestCase):
    def test_valid(self):
        r = self.client.post("/api/categories/", {"name": "  Groceries ", "icon": "shopping_cart"}, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["name"], "Groceries")
        self.assertEqual(r.data["spent"], "0.00")

    def test_duplicate_name_different_case(self):
        self.make_category("Groceries")
        r = self.client.post("/api/categories/", {"name": "groceries", "icon": "home"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["name"], ["A category with this name already exists."])

    def test_duplicate_of_default_name(self):
        r = self.client.post("/api/categories/", {"name": "UNCATEGORISED", "icon": "home"}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_empty_name(self):
        r = self.client.post("/api/categories/", {"name": "   ", "icon": "home"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["name"], ["Enter a name."])

    def test_unknown_icon(self):
        r = self.client.post("/api/categories/", {"name": "Food", "icon": "rocket"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("icon", r.data)

    def test_is_default_is_ignored(self):
        r = self.client.post("/api/categories/", {"name": "Food", "icon": "home", "is_default": True}, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertFalse(r.data["is_default"])
        self.assertEqual(Category.objects.filter(user=self.user, is_default=True).count(), 1)


class UpdateCategoryTests(CategoryApiTestCase):
    def test_rename_updates_expenses_and_items(self):
        cat = self.make_category("Transport")
        expense = self.make_expense("5.00", "transport", items=["Ticket"])
        other_user = make_user("b@example.com")
        foreign = self.make_expense("5.00", "Transport", user=other_user)

        r = self.client.patch(f"/api/categories/{cat.id}/", {"name": "Travel"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        expense.refresh_from_db()
        foreign.refresh_from_db()
        self.assertEqual(expense.category, "Travel")
        self.assertEqual(expense.items.get().category, "Travel")
        self.assertEqual(foreign.category, "Transport")
        self.assertEqual(r.data["expense_count"], 1)

    def test_rename_default_is_rejected(self):
        r = self.client.patch(f"/api/categories/{self.default.id}/", {"name": "Other"}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_default_icon_can_change(self):
        r = self.client.patch(f"/api/categories/{self.default.id}/", {"icon": "home"}, format="json")
        self.assertEqual(r.status_code, 200)

    def test_rename_to_existing_name_is_rejected(self):
        a = self.make_category("A")
        self.make_category("B")
        r = self.client.patch(f"/api/categories/{a.id}/", {"name": "b"}, format="json")
        self.assertEqual(r.status_code, 400)


class DeleteCategoryTests(CategoryApiTestCase):
    def test_expenses_move_to_default(self):
        cat = self.make_category("Food")
        e1 = self.make_expense("1.00", "Food", items=["Bread"])
        self.make_expense("2.00", "food")
        self.make_expense("3.00", "")
        r = self.client.delete(f"/api/categories/{cat.id}/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data, {"moved_expenses": 2, "default_category_id": self.default.id})
        e1.refresh_from_db()
        self.assertEqual(e1.category, "")
        self.assertEqual(e1.items.get().category, "")
        self.assertFalse(Category.objects.filter(id=cat.id).exists())

    def test_default_cannot_be_deleted(self):
        r = self.client.delete(f"/api/categories/{self.default.id}/")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["detail"], "The default category can't be deleted.")


class ListCategoryTests(CategoryApiTestCase):
    def test_sorted_by_spent_with_totals(self):
        self.make_category("Small")
        self.make_category("Big")
        self.make_expense("10.00", "Small")
        self.make_expense("40.00", "big")
        self.make_expense("50.50", "Big")
        self.make_expense("3.00", "")
        self.make_expense("2.00", "Deleted long ago")  # unknown name counts as default
        r = self.client.get("/api/categories/")
        self.assertEqual(r.status_code, 200)
        names = [c["name"] for c in r.data["categories"]]
        self.assertEqual(names, ["Big", "Small", "Uncategorised"])
        big = r.data["categories"][0]
        self.assertEqual((big["spent"], big["expense_count"]), ("90.50", 2))
        self.assertEqual(r.data["uncategorised_count"], 2)
        self.assertEqual(r.data["total_spent"], "105.50")

    def test_month_filter(self):
        self.make_category("Food")
        self.make_expense("10.00", "Food", date=datetime.date(2025, 1, 15))
        self.make_expense("20.00", "Food", date=datetime.date(2025, 2, 1))
        r = self.client.get("/api/categories/?month=2025-01")
        self.assertEqual(r.data["month"], "2025-01")
        food = next(c for c in r.data["categories"] if c["name"] == "Food")
        self.assertEqual(food["spent"], "10.00")

    def test_bad_month(self):
        for bad in ["2025-13", "2025-1", "abc"]:
            r = self.client.get(f"/api/categories/?month={bad}")
            self.assertEqual(r.status_code, 400, bad)
            self.assertIn("month", r.data)

    def test_empty_state(self):
        self.make_category("Food")
        r = self.client.get("/api/categories/")
        self.assertEqual(r.status_code, 200)
        self.assertTrue(all(c["spent"] == "0.00" for c in r.data["categories"]))
        self.assertEqual(r.data["total_spent"], "0.00")

    def test_unauthenticated(self):
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get("/api/categories/").status_code, 401)


class IsolationTests(CategoryApiTestCase):
    def test_other_users_categories_are_hidden(self):
        other = make_user("b@example.com")
        theirs = self.make_category("Secret", user=other)
        r = self.client.get("/api/categories/")
        self.assertNotIn("Secret", [c["name"] for c in r.data["categories"]])
        url = f"/api/categories/{theirs.id}/"
        self.assertEqual(self.client.get(url).status_code, 404)
        self.assertEqual(self.client.patch(url, {"name": "X"}, format="json").status_code, 404)
        self.assertEqual(self.client.delete(url).status_code, 404)
        theirs.refresh_from_db()
        self.assertEqual(theirs.name, "Secret")


class AssignCategoryTests(CategoryApiTestCase):
    def url(self, expense):
        return f"/api/expenses/{expense.id}/category/"

    def test_assign_changes_category(self):
        cat = self.make_category("Food")
        expense = self.make_expense("4.00")
        r = self.client.put(self.url(expense), {"category_id": cat.id}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertTrue(r.data["changed"])
        self.assertEqual(r.data["category"]["expense_count"], 1)
        expense.refresh_from_db()
        self.assertEqual(expense.category, "Food")

    def test_same_category_is_not_written(self):
        cat = self.make_category("Food")
        expense = self.make_expense("4.00", "food")
        before = expense.updated_at
        r = self.client.put(self.url(expense), {"category_id": cat.id}, format="json")
        self.assertFalse(r.data["changed"])
        expense.refresh_from_db()
        self.assertEqual((expense.category, expense.updated_at), ("food", before))

    def test_empty_text_is_already_default(self):
        expense = self.make_expense("4.00")
        r = self.client.put(self.url(expense), {"category_id": self.default.id}, format="json")
        self.assertFalse(r.data["changed"])

    def test_other_users_category(self):
        theirs = self.make_category("Secret", user=make_user("b@example.com"))
        r = self.client.put(self.url(self.make_expense("4.00")), {"category_id": theirs.id}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_other_users_expense(self):
        other = make_user("b@example.com")
        cat = self.make_category("Food")
        r = self.client.put(self.url(self.make_expense("4.00", user=other)), {"category_id": cat.id}, format="json")
        self.assertEqual(r.status_code, 404)
