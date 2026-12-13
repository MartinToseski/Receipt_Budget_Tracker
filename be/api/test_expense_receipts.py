import json
from datetime import date, timedelta
from decimal import Decimal
from io import BytesIO
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.urls import reverse
from django.utils import timezone
from openai import BadRequestError
from PIL import Image
from rest_framework.test import APITestCase

from .models import Expense, ExpenseItem, Receipt, RecurringExpense
from .receipts.service import ReceiptProcessingError
from .recurring import generate_due_expenses


class ExpenseReceiptTests(APITestCase):
    def setUp(self):
        user_model = get_user_model()
        self.user = user_model.objects.create_user(username="owner")
        self.other_user = user_model.objects.create_user(username="other")
        self.client.force_authenticate(self.user)
        media = self.enterContext(TemporaryDirectory())
        self.enterContext(self.settings(MEDIA_ROOT=media, RECEIPT_LLM_API_KEY=""))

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
        self.assertEqual(response.status_code, 201, response.data)
        return response.data

    def test_receipt_ownership_edit_and_delete(self):
        upload = self.upload_receipt()
        receipt = Receipt.objects.get(pk=upload["receipt_id"])
        self.assertEqual(receipt.ocr_text, "Milk 2.00")
        self.assertTrue(receipt.image.storage.exists(receipt.image.name))
        url = reverse("receipt-save", args=[receipt.pk])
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
        self.client.force_authenticate(self.other_user)
        self.assertEqual(self.client.post(url, payload, format="json").status_code, 404)
        self.client.force_authenticate(self.user)
        invalid = {**payload, "items": [{"product_name": "Unpriced item"}]}
        self.assertEqual(self.client.post(url, invalid, format="json").status_code, 400)
        self.assertFalse(Expense.objects.filter(user=self.user).exists())
        created = self.client.post(url, payload, format="json")
        self.assertEqual(created.status_code, 201, created.data)
        self.assertEqual(created.data["currency"], "USD")
        self.assertEqual(created.data["source"], "receipt")
        self.assertEqual(created.data["amount"], "5.20")
        self.assertEqual(self.client.post(url, payload, format="json").status_code, 409)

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
        self.assertFalse(Receipt.objects.filter(pk=receipt.pk).exists())
        self.assertFalse(receipt.image.storage.exists(receipt.image.name))
        self.assertFalse(ExpenseItem.objects.filter(expense_id=expense_id).exists())

    def test_receipt_requires_configured_provider(self):
        with patch("api.receipts.service.OpenAI") as provider:
            upload = self.upload_receipt()
        provider.assert_not_called()
        self.assertEqual(upload["status"], Receipt.Status.FAILED)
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

    def test_receipt_trace_logs_input_and_raw_output_only_in_debug_mode(self):
        ocr_text = "Pienas 1,70 A\nMokėti 1,70"
        card_line = "\nbankinė kortelė 123456******7890 1,70"
        raw_response = '{"merchant":"Parduotuvė","items":[]}'
        logger = "api.receipts.service"
        with self.settings(
            RECEIPT_DEBUG_LOGGING=True, DEBUG=True,
            RECEIPT_LLM_API_KEY="test",
            RECEIPT_LLM_BASE_URL="https://example.test/",
            RECEIPT_LLM_MODEL="test-model",
        ), patch("api.receipts.service.OpenAI") as provider:
            create = provider.return_value.chat.completions.create
            create.return_value.choices = [
                SimpleNamespace(message=SimpleNamespace(content=raw_response))
            ]
            with self.assertLogs(logger, level="INFO") as logs:
                upload = self.upload_receipt(ocr_text=ocr_text + card_line)
            self.assertIn(ocr_text, logs.records[0].getMessage())
            self.assertNotIn("123456", logs.records[0].getMessage())
            self.assertIn(raw_response, logs.records[1].getMessage())
            messages = create.call_args.kwargs["messages"]
            self.assertIn("Lithuanian", messages[0]["content"])
            self.assertIn("every readable product row", messages[0]["content"])
            self.assertNotIn('"total":', messages[0]["content"])
            self.assertEqual(
                json.loads(messages[1]["content"])["ocr_text"],
                ocr_text + "\nbankinė kortelė [redacted] 1,70",
            )
            self.assertEqual(
                Receipt.objects.get(pk=upload["receipt_id"]).ocr_text, ocr_text + card_line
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
            self.assertEqual(upload["status"], Receipt.Status.FAILED)
            self.assertIn("Retry extraction", upload["error"])
            self.assertNotIn("items", upload)

            create.reset_mock()
            create.side_effect = BadRequestError("Bad request", response=response, body={
                "error": {"message": "The input was blocked by a safety filter: private text"}
            })
            with self.assertLogs("api.receipts.service", level="WARNING") as logs:
                upload = self.upload_receipt()
            create.assert_called_once()
            self.assertEqual(upload["status"], Receipt.Status.FAILED)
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
            self.assertEqual(upload["status"], Receipt.Status.FAILED)
            self.assertIn("JSONDecodeError, finish_reason=length", logs.output[0])

    def test_failed_ocr_can_be_saved_manually_and_scheduled(self):
        upload = self.upload_receipt(ocr_text=None)
        self.assertTrue(upload["can_review_manually"])
        response = self.client.post(
            reverse("receipt-save", args=[upload["receipt_id"]]),
            {"merchant": "Hosting", "date": "2028-01-31", "amount": "12.00",
             "recurring": True, "currency": "GBP",
             "items": [{"product_name": "Hosting service", "total_price": "12.00"}]},
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.data)
        schedule = RecurringExpense.objects.get(user=self.user)
        self.assertEqual(schedule.next_due_date, date(2028, 2, 29))
        self.assertEqual(generate_due_expenses(date(2028, 2, 29)), 1)
        self.assertEqual(generate_due_expenses(date(2028, 2, 29)), 0)
        occurrence = Expense.objects.get(source=Expense.Source.RECURRING)
        self.assertEqual((occurrence.amount, occurrence.currency), (Decimal("12.00"), "GBP"))
        detail = reverse("expense-detail", args=[response.data["id"]])
        self.assertEqual(
            self.client.patch(detail, {"recurring": False}, format="json").status_code,
            200,
        )
        self.assertFalse(RecurringExpense.objects.filter(pk=schedule.pk).exists())
        self.assertTrue(Expense.objects.filter(pk=occurrence.pk).exists())

    def test_receipt_schedule_uses_selected_frequency_and_calculates_prices(self):
        upload = self.upload_receipt(ocr_text=None)
        response = self.client.post(
            reverse("receipt-save", args=[upload["receipt_id"]]),
            {"merchant": "Market", "date": "2028-01-31", "recurring": True,
             "frequency": "weekly", "items": [
                 {"product_name": "Weighted item", "quantity": "0.244",
                  "unit_price": "15.99", "total_price": "99.00"},
             ]},
            format="json",
        )
        self.assertEqual(response.status_code, 201, response.data)
        self.assertEqual(response.data["amount"], "3.90")
        schedule = RecurringExpense.objects.get(user=self.user)
        self.assertEqual(schedule.frequency, "weekly")
        self.assertEqual(schedule.next_due_date, date(2028, 2, 7))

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
        november = Expense.objects.create(
            user=self.user, merchant="November", amount="1.00",
            date=date(2026, 11, 30), category="Groceries",
        )
        december = Expense.objects.create(
            user=self.user, merchant="December", amount="2.00",
            date=date(2026, 12, 1), category="Groceries",
        )
        uncategorised = Expense.objects.create(
            user=self.user, merchant="Other", amount="3.00",
            date=date(2026, 12, 2), category="Uncategorised",
        )
        Expense.objects.create(
            user=self.other_user, merchant="Private", amount="4.00",
            date=date(2026, 12, 1), category="Groceries",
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

    def test_invalid_upload_can_be_followed_by_ocr_retry_and_discard(self):
        upload_url = reverse("receipt-upload")
        invalid = SimpleUploadedFile("receipt.png", b"invalid image", "image/png")
        self.assertEqual(self.client.post(upload_url, {"image": invalid}).status_code, 400)
        self.assertFalse(Receipt.objects.exists())

        upload = self.upload_receipt(ocr_text=None)
        receipt = Receipt.objects.get(pk=upload["receipt_id"])
        self.assertEqual(receipt.status, Receipt.Status.FAILED)
        url = reverse("receipt-draft", args=[receipt.pk])
        self.client.force_authenticate(self.other_user)
        self.assertEqual(self.client.post(url).status_code, 404)
        self.assertEqual(self.client.delete(url).status_code, 404)

        self.client.force_authenticate(self.user)
        extracted = {"merchant": "Market", "date": "2026-12-08", "total": "3.00",
                     "currency": "EUR", "items": [], "warnings": []}
        with patch("api.receipts.service.run_ocr", return_value="Market"), patch(
            "api.receipts.service.extract_receipt_data", return_value=extracted,
        ):
            retried = self.client.post(url)
        self.assertEqual(retried.status_code, 200, retried.data)
        self.assertEqual(retried.data["receipt_id"], receipt.pk)
        self.assertEqual(retried.data["merchant"], "Market")
        receipt.refresh_from_db()
        self.assertEqual(receipt.status, Receipt.Status.PROCESSED)
        self.assertEqual(receipt.ocr_text, "Market")
        self.assertFalse(Expense.objects.filter(user=self.user).exists())
        with self.captureOnCommitCallbacks(execute=True):
            self.assertEqual(self.client.delete(url).status_code, 204)
        self.assertFalse(Receipt.objects.filter(pk=receipt.pk).exists())
        self.assertFalse(receipt.image.storage.exists(receipt.image.name))
