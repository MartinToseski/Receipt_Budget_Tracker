import json
import os
import subprocess
from datetime import date, timedelta
from decimal import Decimal
from io import BytesIO
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import InMemoryUploadedFile, SimpleUploadedFile
from django.test import SimpleTestCase
from django.urls import reverse
from django.utils import timezone
from openai import BadRequestError
from PIL import Image
from rest_framework.test import APITestCase

from .categorisation.service import get_default_category
from .models import Category, Expense, ExpenseItem, RecurringExpense, RecurringExpenseOccurrence
from .receipts.service import ReceiptProcessingError, run_ocr
from .recurring import generate_due_expenses


class ReceiptOcrTests(SimpleTestCase):
    def test_large_photo_is_downscaled_and_tesseract_defaults_to_one_thread(self):
        image = BytesIO()
        Image.new("RGB", (2000, 4000), "white").save(image, format="PNG")
        image.seek(0)
        with patch.dict(os.environ):
            os.environ.pop("OMP_THREAD_LIMIT", None)
            with patch("api.receipts.service.subprocess.run") as tesseract:
                tesseract.return_value.stdout = b"Milk 2.00"
                self.assertEqual(run_ocr(image), "Milk 2.00")

        options = tesseract.call_args.kwargs
        self.assertEqual(options["env"]["OMP_THREAD_LIMIT"], "1")
        with Image.open(BytesIO(options["input"])) as ocr_image:
            self.assertEqual(ocr_image.size, (1200, 2400))
            self.assertEqual(ocr_image.mode, "L")

    def test_timeout_is_reported_as_a_timeout(self):
        image = BytesIO()
        Image.new("RGB", (8, 8), "white").save(image, format="PNG")
        image.seek(0)
        with (
            patch("api.receipts.service.subprocess.run", side_effect=subprocess.TimeoutExpired("tesseract", 30)),
            self.assertLogs("api.receipts.service", level="WARNING"),
            self.assertRaisesMessage(ReceiptProcessingError, "Receipt scanning timed out."),
        ):
            run_ocr(image)


class ExpenseReceiptTests(APITestCase):
    def setUp(self):
        user_model = get_user_model()
        self.user = user_model.objects.create_user(username="owner")
        self.other_user = user_model.objects.create_user(username="other")
        self.client.force_authenticate(self.user)
        self.media = Path(self.enterContext(TemporaryDirectory()))
        self.enterContext(self.settings(MEDIA_ROOT=self.media, RECEIPT_LLM_API_KEY=""))

    def upload_receipt(self, ocr_text="Milk 2.00"):
        image = BytesIO()
        Image.new("RGB", (4, 4), "white").save(image, format="PNG")
        file = SimpleUploadedFile("receipt.png", image.getvalue(), "image/png")
        with patch("api.receipts.service.run_ocr") as ocr:
            if ocr_text is None:
                ocr.side_effect = ReceiptProcessingError("No readable text")
            else:
                ocr.return_value = ocr_text
            response = self.client.post(reverse("receipt-upload"), {"image": file})
        self.assertEqual(response.status_code, 200, response.data)
        self.assertIn("no-store", response.headers["Cache-Control"])
        self.assertNotIn("receipt_id", response.data)
        self.assertNotIn("ocr_text", response.data)
        self.assertFalse(any(self.media.iterdir()))
        return response.data

    def test_receipt_ownership_edit_and_delete(self):
        self.upload_receipt()
        self.assertFalse(Expense.objects.exists())
        url = reverse("receipt-expense-create")
        payload = {
            "merchant": "Market",
            "date": "2026-12-08",
            "amount": "999.00",
            "currency": "usd",
            "category": "Groceries",
            "items": [
                {"product_name": "Milk", "quantity": "1.250", "unit_price": "1.60", "total_price": "2.00"},
                {"product_name": "Bread", "quantity": "2", "unit_price": "1.60"},
            ],
        }
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.post(url, payload, format="json").status_code, 401)
        self.client.force_authenticate(self.user)
        invalid = {**payload, "items": [{"product_name": "Unpriced item"}]}
        self.assertEqual(self.client.post(url, invalid, format="json").status_code, 400)
        self.assertFalse(Expense.objects.filter(user=self.user).exists())
        created = self.client.post(url, payload, format="json")
        self.assertEqual(created.status_code, 201, created.data)
        self.assertEqual(created.data["currency"], "USD")
        self.assertEqual(created.data["source"], "receipt")
        self.assertEqual(created.data["amount"], "5.20")

        expense_id = created.data["id"]
        expense_url = reverse("expense-detail", args=[expense_id])
        item_id = created.data["items"][0]["id"]
        ExpenseItem.objects.filter(pk=item_id).update(detail="Legacy note")
        items = created.data["items"]
        items[0]["product_name"] = "Whole milk"
        edited = self.client.patch(expense_url, {"items": items}, format="json")
        self.assertEqual(edited.status_code, 200, edited.data)
        self.assertEqual(edited.data["amount"], "5.20")
        self.assertEqual(edited.data["items"][0]["quantity"], "1.250")
        self.assertEqual(edited.data["items"][0]["detail"], "Legacy note")
        self.assertEqual(edited.data["items"][1]["total_price"], "3.20")

        updated_items = [
            {"id": item_id, "quantity": "2.5"},
            {"product_name": "Apple", "total_price": "1.00"},
        ]
        changed = self.client.patch(expense_url, {"items": updated_items}, format="json")
        self.assertEqual(changed.status_code, 200, changed.data)
        self.assertEqual(changed.data["amount"], "5.00")
        self.assertEqual([item["product_name"] for item in changed.data["items"]], ["Whole milk", "Apple"])
        rejected = self.client.patch(expense_url, {"items": []}, format="json")
        self.assertEqual(rejected.status_code, 400, rejected.data)
        self.assertEqual(self.client.get(expense_url).data["amount"], "5.00")

        self.client.force_authenticate(self.other_user)
        self.assertFalse(self.client.get(reverse("expense-list")).data)
        self.assertEqual(self.client.delete(expense_url).status_code, 404)
        self.client.force_authenticate(self.user)
        with self.captureOnCommitCallbacks(execute=True):
            self.assertEqual(self.client.delete(expense_url).status_code, 204)
        self.assertFalse(ExpenseItem.objects.filter(expense_id=expense_id).exists())

    def test_receipt_requires_configured_provider(self):
        with patch("api.receipts.service.OpenAI") as provider:
            upload = self.upload_receipt()
        provider.assert_not_called()
        self.assertEqual(upload["status"], "failed")
        self.assertIn("LLM is not configured", upload["error"])
        self.assertTrue(upload["can_review_manually"])
        self.assertNotIn("items", upload)

    def test_provider_items_fill_single_unit_price_and_exclude_total_row(self):
        extracted = {
            "merchant": "Market",
            "total": "7.00",
            "items": [
                {"product_name": "Total cereal\n500 g", "quantity": "1", "total_price": "7.00"},
                {"product_name": "Receipt total: EUR 7.00 A", "total_price": "7.00"},
                {"product_name": "Amount paid", "total_price": "7.00"},
                {"product_name": "Mokėti 7.00", "total_price": "7.00"},
                {"product_name": "A = 2,10 A = 3,23", "total_price": "3.23"},
            ],
        }
        with self.settings(
            RECEIPT_LLM_API_KEY="test",
            RECEIPT_LLM_BASE_URL="https://example.test/",
            RECEIPT_LLM_MODEL="test-model",
        ), patch("api.receipts.service.OpenAI") as provider:
            response = provider.return_value.chat.completions.create.return_value
            response.choices = [SimpleNamespace(message=SimpleNamespace(content=json.dumps(extracted)))]
            upload = self.upload_receipt()

        self.assertNotIn("total", upload)
        self.assertEqual(len(upload["items"]), 1)
        item = upload["items"][0]
        self.assertEqual(item["product_name"], "Total cereal 500 g")
        self.assertEqual((item["quantity"], item["unit_price"], item["total_price"]), ("1.000", "7.0000", "7.00"))

    def test_receipt_content_is_not_logged_even_in_debug_mode(self):
        ocr_text = "Pienas 1,70 A\nMokėti 1,70"
        card_line = "\nbankinė kortelė 123456******7890 1,70"
        raw_response = '{"merchant":"Parduotuvė","items":[]}'
        logger = "api.receipts.service"
        with self.settings(
            DEBUG=True,
            RECEIPT_LLM_API_KEY="test",
            RECEIPT_LLM_BASE_URL="https://example.test/",
            RECEIPT_LLM_MODEL="test-model",
        ), patch("api.receipts.service.OpenAI") as provider:
            create = provider.return_value.chat.completions.create
            create.return_value.choices = [
                SimpleNamespace(message=SimpleNamespace(content=raw_response))
            ]
            with self.assertNoLogs(logger, level="INFO"):
                self.upload_receipt(ocr_text=ocr_text + card_line)
            messages = create.call_args.kwargs["messages"]
            self.assertIn("Lithuanian", messages[0]["content"])
            self.assertIn("every readable product row", messages[0]["content"])
            self.assertNotIn('"total":', messages[0]["content"])
            self.assertEqual(
                json.loads(messages[1]["content"])["ocr_text"],
                ocr_text + "\nbankinė kortelė [redacted] 1,70",
            )
            with self.settings(DEBUG=False), self.assertNoLogs(logger, level="INFO"):
                self.upload_receipt(ocr_text=ocr_text)
            self.assertEqual(create.call_count, 2)

    def test_receipt_retries_opaque_bad_request_without_json_mode(self):
        response = SimpleNamespace(
            status_code=400, request=SimpleNamespace(headers={}), headers={},
            history=[], next_request=None,
        )
        with self.settings(
            RECEIPT_LLM_API_KEY="test",
            RECEIPT_LLM_BASE_URL="https://example.test/",
            RECEIPT_LLM_MODEL="test-model",
        ), patch("api.receipts.service.OpenAI") as provider:
            create = provider.return_value.chat.completions.create
            create.side_effect = [
                BadRequestError("Bad request", response=response, body=None),
                SimpleNamespace(choices=[SimpleNamespace(message=SimpleNamespace(
                    content='```json\n{"merchant":"Pavyzdys","items":[]}\n```'
                ))]),
            ]
            upload = self.upload_receipt()
            self.assertEqual(upload["merchant"], "Pavyzdys")
            first, retry = create.call_args_list
            self.assertEqual(first.kwargs["response_format"], {"type": "json_object"})
            self.assertNotIn("response_format", retry.kwargs)
            self.assertEqual(first.kwargs["messages"], retry.kwargs["messages"])

            create.reset_mock()
            create.side_effect = BadRequestError("Bad request", response=response, body=None)
            with self.assertLogs("api.receipts.service", level="WARNING"):
                upload = self.upload_receipt()
            self.assertEqual(create.call_count, 2)
            self.assertEqual(upload["status"], "failed")
            self.assertIn("Retry extraction", upload["error"])
            self.assertNotIn("items", upload)

            create.reset_mock()
            create.side_effect = BadRequestError("Bad request", response=response, body={
                "error": {"message": "The input was blocked by a safety filter: private text"}
            })
            with self.assertLogs("api.receipts.service", level="WARNING") as logs:
                upload = self.upload_receipt()
            create.assert_called_once()
            self.assertEqual(upload["status"], "failed")
            self.assertNotIn("items", upload)
            self.assertIn("HTTP 400, provider safety restriction", logs.output[0])
            self.assertNotIn("private text", logs.output[0])

            create.side_effect = None
            create.return_value.choices = [SimpleNamespace(
                finish_reason="length",
                message=SimpleNamespace(content='{"items": [{"product_name": "Milk'),
            )]
            with self.assertLogs("api.receipts.service", level="WARNING") as logs:
                upload = self.upload_receipt()
            self.assertEqual(upload["status"], "failed")
            self.assertIn("JSONDecodeError, finish_reason=length", logs.output[0])

    def test_groq_gpt_oss_uses_strict_schema_and_rejects_truncated_receipts(self):
        with self.settings(
            RECEIPT_LLM_API_KEY="test",
            RECEIPT_LLM_BASE_URL="https://api.groq.com/openai/v1",
            RECEIPT_LLM_MODEL="openai/gpt-oss-20b",
        ), patch("api.receipts.service.OpenAI") as provider:
            create = provider.return_value.chat.completions.create
            create.return_value.choices = [SimpleNamespace(
                finish_reason="stop",
                message=SimpleNamespace(content='{"items":[{"product_name":"Milk","total_price":"2.50"}]}'),
            )]
            self.assertEqual(self.upload_receipt()["items"][0]["product_name"], "Milk")
            request = create.call_args.kwargs
            self.assertEqual(request["reasoning_effort"], "low")
            self.assertEqual(request["max_completion_tokens"], 6144)
            response_format = request["response_format"]
            self.assertEqual(response_format["type"], "json_schema")
            self.assertTrue(response_format["json_schema"]["strict"])

            create.return_value.choices[0].finish_reason = "length"
            with self.assertLogs("api.receipts.service", level="WARNING"):
                upload = self.upload_receipt()
            self.assertEqual(upload["status"], "failed")
            self.assertIn("cut short", upload["error"])
            self.assertNotIn("items", upload)

    def test_recorded_expense_cannot_create_a_recurring_schedule(self):
        url = reverse("expense-list")
        payload = {"merchant": "Hosting", "date": "2028-01-31", "amount": "12.00"}
        rejected = self.client.post(url, {**payload, "recurring": True}, format="json")
        self.assertEqual(rejected.status_code, 400, rejected.data)
        self.assertFalse(Expense.objects.exists())

        expense = self.client.post(url, payload, format="json")
        self.assertEqual(expense.status_code, 201, expense.data)
        self.assertNotIn("recurring", expense.data)
        self.assertFalse(RecurringExpense.objects.exists())

    def test_deleting_a_generated_expense_keeps_its_due_date_processed(self):
        due_date = date(2028, 2, 29)
        schedule = RecurringExpense.objects.create(
            user=self.user, category=get_default_category(self.user), name="Hosting", amount=Decimal("12.00"),
            start_date=due_date, next_due_date=due_date,
            frequency=RecurringExpense.Frequency.MONTHLY,
        )
        self.assertEqual(generate_due_expenses(due_date), 1)
        expense = Expense.objects.get(source=Expense.Source.RECURRING)
        self.assertEqual(self.client.delete(reverse("expense-detail", args=[expense.pk])).status_code, 204)
        self.assertTrue(RecurringExpenseOccurrence.objects.filter(
            recurring_expense=schedule, due_date=due_date,
        ).exists())

        RecurringExpense.objects.filter(pk=schedule.pk).update(next_due_date=due_date)
        self.assertEqual(generate_due_expenses(due_date), 0)
        self.assertFalse(Expense.objects.filter(source=Expense.Source.RECURRING).exists())

    def test_receipt_expense_calculates_prices_without_allowing_recurrence(self):
        upload = self.upload_receipt(ocr_text=None)
        self.assertTrue(upload["can_review_manually"])
        payload = {
            "merchant": "Market", "date": "2028-01-31", "items": [
                {"product_name": "Weighted item", "quantity": "0.244",
                 "unit_price": "15.99", "total_price": "99.00"},
            ],
        }
        url = reverse("receipt-expense-create")
        recurring = self.client.post(url, {**payload, "recurring": True}, format="json")
        self.assertEqual(recurring.status_code, 400, recurring.data)
        self.assertFalse(Expense.objects.exists())
        response = self.client.post(url, payload, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(response.data["amount"], "3.90")
        self.assertFalse(RecurringExpense.objects.exists())

    def test_recurring_expense_api_crud(self):
        start = timezone.localdate() + timedelta(days=1)
        collection = reverse("recurring-expense-list")
        created = self.client.post(
            collection,
            {"name": "Rent", "amount": "600.00", "start_date": start.isoformat(),
             "frequency": "monthly"},
            format="json",
        )
        self.assertEqual(created.status_code, 201, created.data)
        self.assertEqual(created.data["next_due_date"], start.isoformat())
        detail = reverse("recurring-expense-detail", args=[created.data["id"]])
        updated_date = (start + timedelta(days=2)).isoformat()
        updated = self.client.patch(detail, {"start_date": updated_date}, format="json")
        self.assertEqual(updated.status_code, 200, updated.data)
        self.assertEqual(updated.data["next_due_date"], updated_date)
        self.assertEqual(self.client.get(detail).data["name"], "Rent")
        self.client.force_authenticate(self.other_user)
        self.assertEqual(self.client.get(collection).data, [])
        self.assertEqual(self.client.delete(detail).status_code, 404)
        self.client.force_authenticate(self.user)
        self.assertEqual(self.client.delete(detail).status_code, 204)

    def test_expense_list_retrieves_owned_matching_records(self):
        groceries = Category.objects.get(user=self.user, name="Groceries")
        other_groceries = Category.objects.get(user=self.other_user, name="Groceries")
        november = Expense.objects.create(
            user=self.user, merchant="November", amount="1.00",
            date=date(2026, 11, 30), category=groceries,
        )
        december = Expense.objects.create(
            user=self.user, merchant="December", amount="2.00",
            date=date(2026, 12, 1), category=groceries,
        )
        uncategorised = Expense.objects.create(
            user=self.user, merchant="Other", amount="3.00",
            date=date(2026, 12, 2), category=get_default_category(self.user),
        )
        Expense.objects.create(
            user=self.other_user, merchant="Private", amount="4.00",
            date=date(2026, 12, 1), category=other_groceries,
        )
        url = reverse("expense-list")
        self.assertEqual(
            {expense["id"] for expense in self.client.get(url).data},
            {november.pk, december.pk, uncategorised.pk},
        )
        response = self.client.get(url, {"category": "groceries", "date_from": "2026-12-01"})
        self.assertEqual([expense["id"] for expense in response.data], [december.pk])
        response = self.client.get(url, {"uncategorised": "true"})
        self.assertEqual([expense["id"] for expense in response.data], [uncategorised.pk])
        self.assertEqual(self.client.get(url, {"date_from": "tomorrow"}).status_code, 400)
        detail = reverse("expense-detail", args=[november.pk])
        self.assertEqual(self.client.get(detail, {"category": "Transport"}).status_code, 200)

    def test_invalid_upload_can_be_followed_by_an_independent_ocr_retry(self):
        upload_url = reverse("receipt-upload")
        invalid = SimpleUploadedFile("receipt.png", b"invalid image", "image/png")
        self.assertEqual(self.client.post(upload_url, {"image": invalid}).status_code, 400)

        failed = self.upload_receipt(ocr_text=None)
        self.assertEqual(failed["status"], "failed")
        self.assertTrue(failed["can_review_manually"])

        extracted = {"merchant": "Market", "date": "2026-12-08", "total": "3.00",
                     "currency": "EUR", "items": [], "warnings": []}
        with patch("api.receipts.service.extract_receipt_data", return_value=extracted):
            retried = self.upload_receipt(ocr_text="Market")
        self.assertEqual(retried["status"], "processed")
        self.assertEqual(retried["merchant"], "Market")
        self.assertFalse(Expense.objects.exists())

    def test_receipt_upload_uses_bounded_memory_instead_of_temporary_files(self):
        with self.settings(FILE_UPLOAD_MAX_MEMORY_SIZE=1), patch(
            "api.receipt_views.process_receipt", return_value={}
        ) as process:
            self.upload_receipt()
            self.assertIsInstance(process.call_args.args[0], InMemoryUploadedFile)

        with patch("api.receipt_views.MAX_RECEIPT_BYTES", 4), patch(
            "api.receipt_views.process_receipt"
        ) as process:
            oversized = SimpleUploadedFile("receipt.png", b"12345", "image/png")
            response = self.client.post(reverse("receipt-upload"), {"image": oversized})
        self.assertEqual(response.status_code, 400)
        self.assertIn("image", response.data)
        process.assert_not_called()
