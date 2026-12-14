import datetime
from decimal import Decimal
from types import SimpleNamespace
from unittest import mock

import httpx2
from django.contrib.auth import get_user_model
from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from .categorisation import llm_client
from .categorisation.llm_client import LLMTimeout, LLMUnavailable
from .categorisation.serializers import ICONS
from .categorisation.service import STARTER_CATEGORIES, get_default_category
from .categorisation.views import CategoryController
from .challenges.challenge_service import evaluate_expense_for_challenges
from .models import Category, Challenge, ChallengeCategory, ChallengeParticipant, Expense, ExpenseItem, RecurringExpense
from .recurring import generate_due_expenses


User = get_user_model()


def make_user(email):
    user = User.objects.create_user(username=email, email=email, password="pw-Secret-123")
    Category.objects.filter(user=user, isDefault=False).delete()
    return user


class DefaultCategoryTests(APITestCase):
    def test_new_user_gets_one_default_and_the_starter_categories(self):
        user = User.objects.create_user(username="a@example.com", email="a@example.com", password="pw-Secret-123")
        default = Category.objects.get(user=user, isDefault=True)
        self.assertEqual((default.name, default.icon), ("Uncategorised", "inbox"))
        starters = Category.objects.filter(user=user, isDefault=False)
        self.assertEqual(sorted(starters.values_list("name", "icon")), sorted(STARTER_CATEGORIES))
        self.assertTrue({icon for _, icon in STARTER_CATEGORIES} <= set(ICONS))


def this_month(day=1):
    return timezone.localdate().replace(day=day)


class CategoryApiTestCase(APITestCase):
    def setUp(self):
        self.user = make_user("a@example.com")
        self.client.force_authenticate(self.user)
        self.default = Category.objects.get(user=self.user, isDefault=True)

    def make_category(self, name, user=None, icon="shopping_cart"):
        return Category.objects.create(user=user or self.user, name=name, icon=icon)

    def make_expense(self, amount, category="", user=None, date=None, merchant="Shop", items=()):
        user = user or self.user
        category_obj = Category.objects.filter(user=user, name__iexact=category).first()
        expense = Expense.objects.create(
            user=user, merchant=merchant, amount=Decimal(amount),
            date=date or this_month(), category=category_obj or get_default_category(user),
        )
        for name in items:
            ExpenseItem.objects.create(expense=expense, product_name=name, total_price=Decimal("1.00"))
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
        self.assertEqual(Category.objects.filter(user=self.user, isDefault=True).count(), 1)


class UpdateCategoryTests(CategoryApiTestCase):
    def test_rename_preserves_expense_category_link(self):
        cat = self.make_category("Transport")
        expense = self.make_expense("5.00", "transport", items=["Ticket"])
        other_user = make_user("b@example.com")
        self.make_category("Transport", user=other_user)
        foreign = self.make_expense("5.00", "Transport", user=other_user)

        r = self.client.patch(f"/api/categories/{cat.id}/", {"name": "Travel"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        expense.refresh_from_db()
        foreign.refresh_from_db()
        self.assertEqual((expense.category_id, expense.category.name), (cat.pk, "Travel"))
        self.assertEqual(foreign.category.name, "Transport")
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
        schedule = RecurringExpense.objects.create(
            user=self.user, category=cat, name="Food delivery", amount="5.00",
            start_date=this_month(), next_due_date=this_month(), frequency="weekly",
        )
        r = self.client.delete(f"/api/categories/{cat.id}/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data, {"moved_expenses": 2, "default_category_id": self.default.id})
        e1.refresh_from_db()
        self.assertEqual(e1.category, self.default)
        schedule.refresh_from_db()
        self.assertEqual(schedule.category, self.default)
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
        self.make_expense("2.00", "")
        r = self.client.get("/api/categories/summary/")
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
        r = self.client.get("/api/categories/summary/?month=2025-01")
        self.assertEqual(r.data["month"], "2025-01")
        food = next(c for c in r.data["categories"] if c["name"] == "Food")
        self.assertEqual(food["spent"], "10.00")

    def test_bad_month(self):
        for bad in ["2025-13", "2025-1", "abc"]:
            r = self.client.get(f"/api/categories/summary/?month={bad}")
            self.assertEqual(r.status_code, 400, bad)
            self.assertIn("month", r.data)

    def test_empty_state(self):
        self.make_category("Food")
        r = self.client.get("/api/categories/summary/")
        self.assertEqual(r.status_code, 200)
        self.assertTrue(all(c["spent"] == "0.00" for c in r.data["categories"]))
        self.assertEqual(r.data["total_spent"], "0.00")

    def test_unauthenticated(self):
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get("/api/categories/summary/").status_code, 401)

    def test_old_list_url_is_not_allowed(self):
        self.assertEqual(self.client.get("/api/categories/").status_code, 405)


class IsolationTests(CategoryApiTestCase):
    def test_other_users_categories_are_hidden(self):
        other = make_user("b@example.com")
        theirs = self.make_category("Secret", user=other)
        r = self.client.get("/api/categories/summary/")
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
        self.assertEqual(expense.category, cat)

    def test_same_category_is_not_written(self):
        cat = self.make_category("Food")
        expense = self.make_expense("4.00", "food")
        before = expense.updated_at
        r = self.client.put(self.url(expense), {"category_id": cat.id}, format="json")
        self.assertFalse(r.data["changed"])
        expense.refresh_from_db()
        self.assertEqual((expense.category, expense.updated_at), (cat, before))

    def test_default_category_is_already_assigned(self):
        expense = self.make_expense("4.00")
        r = self.client.put(self.url(expense), {"category_id": self.default.id}, format="json")
        self.assertFalse(r.data["changed"])

    def test_other_users_category(self):
        theirs = self.make_category("Secret", user=make_user("b@example.com"))
        r = self.client.put(self.url(self.make_expense("4.00")), {"category_id": theirs.id}, format="json")
        self.assertEqual(r.status_code, 400)

        expense = self.client.post("/api/expenses/", {
            "merchant": "Shop", "amount": "4.00", "date": str(this_month()),
            "category": theirs.name,
        }, format="json")
        self.assertEqual(expense.status_code, 400)
        schedule = self.client.post("/api/recurring-expenses/", {
            "name": "Subscription", "amount": "4.00", "start_date": str(timezone.localdate()),
            "frequency": "monthly", "category": theirs.name,
        }, format="json")
        self.assertEqual(schedule.status_code, 400)

    def test_other_users_expense(self):
        other = make_user("b@example.com")
        cat = self.make_category("Food")
        r = self.client.put(self.url(self.make_expense("4.00", user=other)), {"category_id": cat.id}, format="json")
        self.assertEqual(r.status_code, 404)


class ChallengeExpenseCategoryTests(CategoryApiTestCase):
    def test_scoring_uses_the_whole_expense_and_the_owned_category(self):
        food = self.make_category("Food")
        another_user = make_user("b@example.com")
        other_food = self.make_category("Food", user=another_user)
        challenge = Challenge.objects.create(
            organiser=another_user, title="Food budget", challenge_type=Challenge.ChallengeType.BUDGET_CAP,
            start_date=this_month(), end_date=timezone.localdate(), max_budget=50,
        )
        participant = ChallengeParticipant.objects.create(challenge=challenge, user=self.user)
        ChallengeCategory.objects.create(challenge=challenge, category=other_food)
        expense = self.make_expense("12.00", "Food", date=timezone.localdate(), items=["Milk", "Bread"])
        evaluate_expense_for_challenges(expense.pk)
        participant.refresh_from_db()
        self.assertEqual(participant.current_spent, 0)

        ChallengeCategory.objects.create(challenge=challenge, category=food)
        evaluate_expense_for_challenges(expense.pk)
        participant.refresh_from_db()
        self.assertEqual(participant.current_spent, 12)


class ScriptedLLM(llm_client.LLMClient):
    def __init__(self, *results):
        self.results = list(results)
        self.calls = []

    def suggest_category(self, merchant, item_names, category_names, timeout):
        self.calls.append((merchant, item_names, category_names, timeout))
        result = self.results.pop(0)
        if isinstance(result, Exception):
            raise result
        return result


@override_settings(LLM_PROVIDER="fake", CATEGORISATION_RUN_INLINE=True, LLM_MAX_RETRIES=1, LLM_TIMEOUT_SECONDS=5)
class AutoCategorisationTests(CategoryApiTestCase):
    def setUp(self):
        super().setUp()
        self.make_category("Groceries")
        self.make_category("Transport")
        self.expense = self.make_expense("3.20", merchant="Maxima", items=["Milk", "Bread"])
        ExpenseItem.objects.create(expense=self.expense, product_name="TOTAL", total_price=Decimal("3.20"), is_summary=True)

    def run_with(self, *results):
        llm = ScriptedLLM(*results)
        return CategoryController.auto_categorise(self.expense.id, llm), llm

    def category(self):
        self.expense.refresh_from_db()
        return self.expense.category.name

    def test_match_is_assigned(self):
        outcome, llm = self.run_with("  groceries ")
        self.assertEqual(outcome, "assigned")
        self.assertEqual(self.category(), "Groceries")
        merchant, items, names, timeout = llm.calls[0]
        self.assertEqual((merchant, items, sorted(names), timeout), ("Maxima", ["Milk", "Bread"], ["Groceries", "Transport"], 5))

    def test_answer_not_in_list(self):
        outcome, _ = self.run_with("Pets")
        self.assertEqual(outcome, "not_recognised")
        self.assertEqual(self.category(), "Uncategorised")

    def test_null_answer(self):
        self.assertEqual(self.run_with(None)[0], "not_recognised")

    def test_timeout_is_retried_once(self):
        outcome, llm = self.run_with(LLMTimeout(), LLMTimeout())
        self.assertEqual(outcome, "timeout")
        self.assertEqual(len(llm.calls), 2)
        self.assertEqual(self.category(), "Uncategorised")

    def test_timeout_then_answer(self):
        outcome, llm = self.run_with(LLMTimeout(), "Transport")
        self.assertEqual((outcome, len(llm.calls)), ("assigned", 2))

    def test_unavailable_is_not_retried(self):
        outcome, llm = self.run_with(LLMUnavailable())
        self.assertEqual((outcome, len(llm.calls)), ("unavailable", 1))
        self.assertEqual(self.category(), "Uncategorised")

    def test_category_chosen_in_form_is_skipped(self):
        Expense.objects.filter(pk=self.expense.pk).update(
            category=Category.objects.get(user=self.user, name="Transport"),
        )
        outcome, llm = self.run_with()
        self.assertEqual((outcome, llm.calls), ("skipped", []))

    def test_no_user_categories(self):
        Category.objects.filter(user=self.user, isDefault=False).delete()
        outcome, llm = self.run_with()
        self.assertEqual((outcome, llm.calls), ("not_recognised", []))

    def test_late_answer_does_not_overwrite_manual_choice(self):
        transport = Category.objects.get(user=self.user, name="Transport")

        class ManualChoiceDuringCall(ScriptedLLM):
            def suggest_category(inner, *args, **kwargs):
                self.client.put(f"/api/expenses/{self.expense.id}/category/", {"category_id": transport.id}, format="json")
                return super().suggest_category(*args, **kwargs)

        outcome = CategoryController.auto_categorise(self.expense.id, ManualChoiceDuringCall("Groceries"))
        self.assertEqual(outcome, "skipped")
        self.assertEqual(self.category(), "Transport")

    @override_settings(LLM_FAKE_ANSWER="Groceries")
    def test_new_expense_via_api_is_categorised_after_commit(self):
        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.post("/api/expenses/", {
                "merchant": "Maxima", "amount": "2.00", "date": str(this_month()),
                "items": [{"product_name": "Milk", "total_price": "2.00"}],
            }, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["category"], "Uncategorised")
        self.assertEqual(Expense.objects.get(pk=r.data["id"]).category.name, "Groceries")

    @override_settings(LLM_FAKE_ANSWER="Transport")
    def test_schedule_is_categorised_and_occurrence_inherits_category(self):
        today = timezone.localdate()
        with self.captureOnCommitCallbacks(execute=True):
            response = self.client.post("/api/recurring-expenses/", {
                "name": "Monthly rail pass", "amount": "30.00",
                "start_date": today.isoformat(), "frequency": "monthly",
            }, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        schedule = RecurringExpense.objects.get(pk=response.data["id"])
        self.assertEqual(schedule.category.name, "Transport")
        self.assertFalse(schedule.occurrences.exists())
        with self.captureOnCommitCallbacks(execute=True):
            self.assertEqual(generate_due_expenses(today), 1)
        self.assertEqual(Expense.objects.get(source=Expense.Source.RECURRING).category_id, schedule.category_id)

    @override_settings(LLM_FAKE_ANSWER="Groceries")
    def test_generated_expense_can_be_categorised_independently_of_schedule(self):
        today = timezone.localdate()
        schedule = RecurringExpense.objects.create(
            user=self.user, category=self.default, name="Grocery subscription", amount=Decimal("10.00"),
            start_date=today, next_due_date=today, frequency="weekly",
        )
        with self.captureOnCommitCallbacks(execute=True):
            self.assertEqual(generate_due_expenses(today), 1)
        schedule.refresh_from_db()
        self.assertEqual(Expense.objects.get(source=Expense.Source.RECURRING).category.name, "Groceries")
        self.assertEqual(schedule.category, self.default)

    def test_crash_in_controller_does_not_break_the_save(self):
        with mock.patch.object(CategoryController, "auto_categorise", side_effect=RuntimeError("bug")), \
                self.assertLogs("api.categorisation", "ERROR"):
            with self.captureOnCommitCallbacks(execute=True):
                r = self.client.post("/api/expenses/", {
                    "merchant": "X", "amount": "1.00", "date": str(this_month()),
                }, format="json")
        self.assertEqual(r.status_code, 201)

    def test_retry_endpoint(self):
        with override_settings(LLM_FAKE_ANSWER="Transport"):
            r = self.client.post(f"/api/expenses/{self.expense.id}/categorisation/")
        self.assertEqual(r.status_code, 202)
        self.assertEqual(self.category(), "Transport")

    def test_retry_endpoint_on_categorised_expense(self):
        Expense.objects.filter(pk=self.expense.pk).update(
            category=Category.objects.get(user=self.user, name="Transport"),
        )
        r = self.client.post(f"/api/expenses/{self.expense.id}/categorisation/")
        self.assertEqual(r.status_code, 409)

    def test_retry_endpoint_other_user(self):
        theirs = self.make_expense("1.00", user=make_user("b@example.com"))
        self.assertEqual(self.client.post(f"/api/expenses/{theirs.id}/categorisation/").status_code, 404)


def http_error(status):
    request = httpx2.Request("POST", "https://llm.example/v1/chat/completions")
    return request, httpx2.Response(status, request=request)


def fake_completion(content):
    return SimpleNamespace(choices=[SimpleNamespace(message=SimpleNamespace(content=content))])


@override_settings(
    LLM_PROVIDER="openai_compatible", LLM_API_KEY="test-key", LLM_BASE_URL="https://llm.example/v1",
    LLM_MODEL="some-model", LLM_TIMEOUT_SECONDS=5, LLM_MAX_RETRIES=1,
)
class OpenAICompatibleLLMTests(CategoryApiTestCase):
    def setUp(self):
        super().setUp()
        patcher = mock.patch.object(llm_client.openai, "OpenAI")
        self.OpenAI = patcher.start()
        self.addCleanup(patcher.stop)
        self.create = self.OpenAI.return_value.chat.completions.create

    def suggest(self):
        return llm_client.get_llm().suggest_category("Maxima", ["Milk"], ["Groceries"], timeout=5)

    def test_settings_go_to_the_client(self):
        self.create.return_value = fake_completion('{"category": "Groceries"}')
        self.assertEqual(self.suggest(), "Groceries")
        self.OpenAI.assert_called_once_with(
            base_url="https://llm.example/v1", api_key="test-key", timeout=5, max_retries=0
        )
        kwargs = self.create.call_args.kwargs
        self.assertEqual((kwargs["model"], kwargs["temperature"]), ("some-model", 0))
        self.assertEqual(kwargs["response_format"], {"type": "json_object"})

    def test_prompt_has_no_amounts_or_email(self):
        self.create.return_value = fake_completion('{"category": null}')
        self.make_category("Groceries")
        expense = self.make_expense("123.45", merchant="Maxima", items=["Milk"])
        self.assertEqual(CategoryController.auto_categorise(expense.id), "not_recognised")
        prompt = str(self.create.call_args.kwargs["messages"])
        self.assertIn("Maxima", prompt)
        self.assertIn("Milk", prompt)
        for secret in ["123.45", "1.00", self.user.email, "a@example"]:
            self.assertNotIn(secret, prompt)

    def test_invalid_json_is_not_recognised(self):
        self.create.return_value = fake_completion("I think groceries")
        self.assertIsNone(self.suggest())

    def test_fallback_without_response_format(self):
        bad_request = llm_client.openai.BadRequestError("no json mode", response=http_error(400)[1], body=None)
        self.create.side_effect = [bad_request, fake_completion('Sure: {"category": "Groceries"}')]
        self.assertEqual(self.suggest(), "Groceries")
        self.assertNotIn("response_format", self.create.call_args.kwargs)

    def test_error_mapping(self):
        request, too_many = http_error(429)
        cases = [
            (llm_client.openai.APITimeoutError(request=request), LLMTimeout),
            (llm_client.openai.APIConnectionError(request=request), LLMUnavailable),
            (llm_client.openai.RateLimitError("429", response=too_many, body=None), LLMUnavailable),
        ]
        for error, expected in cases:
            self.create.side_effect = error
            with self.assertRaises(expected):
                self.suggest()

    @override_settings(LLM_API_KEY="")
    def test_empty_key_disables_llm(self):
        with self.assertRaises(LLMUnavailable):
            self.suggest()
        self.OpenAI.assert_not_called()
