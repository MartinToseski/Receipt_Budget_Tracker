from decimal import Decimal, InvalidOperation
from pathlib import Path

from django.db import transaction
from django.shortcuts import get_object_or_404
from PIL import Image
from rest_framework import status
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Expense, ExpenseItem, Receipt
from .receipts.service import process_receipt, ReceiptProcessingError


MAX_RECEIPT_BYTES = 10 * 1024 * 1024
ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}


def validate_receipt_image(upload):
    if upload.size > MAX_RECEIPT_BYTES:
        return "Image must be 10 MB or smaller."

    try:
        upload.seek(0)
        with Image.open(upload) as image:
            if image.format not in ALLOWED_FORMATS:
                return "Upload a JPEG, PNG or WebP image."
            image.verify()
        upload.seek(0)
    except Exception:
        upload.seek(0)
        return "The uploaded file is not a valid image."

    return None


class ReceiptUploadView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    def post(self, request):
        upload = request.FILES.get("image")

        if upload is None:
            return Response(
                {"image": ["An image file is required."]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        error = validate_receipt_image(upload)
        if error:
            return Response(
                {"image": [error]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        receipt = Receipt.objects.create(
            user=request.user,
            image=upload,
        )

        try:
            extracted = process_receipt(receipt)
        except ReceiptProcessingError as exc:
            receipt.status = Receipt.Status.FAILED
            receipt.processing_error = str(exc)[:500]
            receipt.save(
                update_fields=["status", "processing_error", "updated_at"]
            )
            return Response(
                {
                    "receipt_id": receipt.pk,
                    "error": str(exc),
                    "can_review_manually": True,
                },
                status=status.HTTP_201_CREATED,
            )

        return Response(
            {
                "receipt_id": receipt.pk,
                "status": receipt.status,
                "merchant": extracted["merchant"],
                "date": extracted["date"],
                "total": extracted["total"],
                "items": extracted["items"],
                "warnings": extracted["warnings"],
            },
            status=status.HTTP_201_CREATED,
        )


class ReceiptSaveView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [JSONParser]

    @transaction.atomic
    def post(self, request, receipt_id):
        receipt = get_object_or_404(
            Receipt.objects.select_for_update(),
            pk=receipt_id,
            user=request.user,
        )

        if receipt.expense_id is not None:
            return Response(
                {"detail": "This receipt has already been saved."},
                status=status.HTTP_409_CONFLICT,
            )

        merchant = str(request.data.get("merchant") or "").strip()
        date_value = request.data.get("date")
        category = str(request.data.get("category") or "").strip()
        raw_amount = request.data.get("amount")
        items_data = request.data.get("items", [])

        if not merchant:
            return Response(
                {"merchant": ["Merchant is required."]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if not isinstance(items_data, list):
            return Response(
                {"items": ["Items must be a list."]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if len(items_data) > 200:
            return Response(
                {"items": ["A receipt cannot contain more than 200 items."]},
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            from datetime import date

            expense_date = date.fromisoformat(str(date_value))
            amount = Decimal(str(raw_amount).replace(",", "."))
            amount = amount.quantize(Decimal("0.01"))

            if not amount.is_finite() or amount <= 0:
                raise ValueError("Invalid expense amount.")

        except (ValueError, TypeError, InvalidOperation):
            return Response(
                {"detail": "Enter a valid date and amount greater than zero."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        item_objects = []

        for index, item in enumerate(items_data):
            if not isinstance(item, dict):
                return Response(
                    {"items": [f"Item {index + 1} is invalid."]},
                    status=status.HTTP_400_BAD_REQUEST,
                )

            product_name = str(
                item.get("product_name") or ""
            ).strip()

            if not product_name:
                return Response(
                    {"items": [f"Item {index + 1} needs a product name."]},
                    status=status.HTTP_400_BAD_REQUEST,
                )

            try:
                quantity = Decimal(
                    str(item.get("quantity") or "1").replace(",", ".")
                ).quantize(Decimal("0.001"))

                if not quantity.is_finite() or quantity <= 0:
                    raise ValueError("Invalid quantity.")

                raw_unit_price = item.get("unit_price")
                unit_price = (
                    None
                    if raw_unit_price in (None, "")
                    else Decimal(
                        str(raw_unit_price).replace(",", ".")
                    ).quantize(Decimal("0.0001"))
                )

                raw_total_price = item.get("total_price")
                total_price = (
                    None
                    if raw_total_price in (None, "")
                    else Decimal(
                        str(raw_total_price).replace(",", ".")
                    ).quantize(Decimal("0.01"))
                )

                if unit_price is not None and (
                    not unit_price.is_finite() or unit_price < 0
                ):
                    raise ValueError("Invalid unit price.")

                if total_price is not None and (
                    not total_price.is_finite() or total_price < 0
                ):
                    raise ValueError("Invalid total price.")

            except (ValueError, TypeError, InvalidOperation):
                return Response(
                    {"items": [f"Invalid quantity or price for {product_name}."]},
                    status=status.HTTP_400_BAD_REQUEST,
                )

            item_objects.append(
                ExpenseItem(
                    product_name=product_name[:255],
                    quantity=quantity,
                    unit_price=unit_price,
                    total_price=total_price,
                    category=str(item.get("category") or "")[:100],
                    detail="",
                    is_summary=False,
                )
            )

        expense = Expense.objects.create(
            user=request.user,
            merchant=merchant[:255],
            amount=amount,
            date=expense_date,
            category=category[:100],
            recurring=False,
            source=Expense.Source.RECEIPT,
        )

        for item in item_objects:
            item.expense = expense

        if item_objects:
            ExpenseItem.objects.bulk_create(item_objects)

        receipt.expense = expense
        receipt.status = Receipt.Status.SAVED
        receipt.save(
            update_fields=["expense", "status", "updated_at"]
        )

        return Response(
            {
                "id": expense.pk,
                "merchant": expense.merchant,
                "amount": str(expense.amount),
                "date": expense.date.isoformat(),
                "category": expense.category,
                "recurring": expense.recurring,
                "source": expense.source,
                "items": [
                    {
                        "id": item.pk,
                        "product_name": item.product_name,
                        "quantity": str(item.quantity),
                        "unit_price": (
                            str(item.unit_price)
                            if item.unit_price is not None
                            else None
                        ),
                        "total_price": (
                            str(item.total_price)
                            if item.total_price is not None
                            else None
                        ),
                        "category": item.category,
                        "detail": item.detail,
                        "is_summary": item.is_summary,
                    }
                    for item in expense.items.all()
                ],
            },
            status=status.HTTP_201_CREATED,
        )