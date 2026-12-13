from decimal import Decimal, InvalidOperation

from django.db import transaction
from django.shortcuts import get_object_or_404
from PIL import Image
from rest_framework import serializers, status
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Expense, Receipt
from .serializers import ExpenseItemSerializer, ExpenseSerializer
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


class ReceiptDecimalField(serializers.DecimalField):
    def validate_empty_values(self, data):
        if isinstance(data, str):
            data = data.strip().replace(",", ".")
            if not data and self.allow_null:
                data = None
        return super().validate_empty_values(data)

    def validate_precision(self, value):
        try:
            return super().validate_precision(self.quantize(value))
        except InvalidOperation:
            self.fail("max_digits", max_digits=self.max_digits)


class ReceiptItemSerializer(ExpenseItemSerializer):
    quantity = ReceiptDecimalField(
        max_digits=12, decimal_places=3, min_value=Decimal("0.001"), default=Decimal("1")
    )
    unit_price = ReceiptDecimalField(
        max_digits=12, decimal_places=4, min_value=Decimal("0"),
        required=False, allow_null=True,
    )
    total_price = ReceiptDecimalField(
        max_digits=12, decimal_places=2, min_value=Decimal("0"),
        required=False, allow_null=True,
    )


class ReceiptExpenseSerializer(ExpenseSerializer):
    receipt_amount_from_items = True
    items = ReceiptItemSerializer(many=True, required=False, max_length=200)


def process_receipt_draft(receipt):
    try:
        extracted = process_receipt(receipt)
    except ReceiptProcessingError as exc:
        receipt.status = Receipt.Status.FAILED
        receipt.processing_error = str(exc)[:500]
        receipt.extracted_data = {}
        receipt.save(
            update_fields=["status", "processing_error", "ocr_text", "extracted_data", "updated_at"]
        )
        extracted = {}

    data = {"receipt_id": receipt.pk, "status": receipt.status, **extracted}
    if receipt.status == Receipt.Status.FAILED:
        data.update(error=receipt.processing_error, can_review_manually=True)
    return data


def saved_receipt_response():
    return Response(
        {"detail": "This receipt has already been saved."},
        status=status.HTTP_409_CONFLICT,
    )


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

        return Response(process_receipt_draft(receipt), status=status.HTTP_201_CREATED)


class ReceiptDraftView(APIView):
    permission_classes = [IsAuthenticated]

    def get_draft(self, request, receipt_id):
        return get_object_or_404(
            Receipt.objects.select_for_update(), pk=receipt_id, user=request.user
        )

    @transaction.atomic
    def post(self, request, receipt_id):
        receipt = self.get_draft(request, receipt_id)
        if receipt.expense_id is not None or receipt.status == Receipt.Status.SAVED:
            return saved_receipt_response()
        return Response(process_receipt_draft(receipt))

    @transaction.atomic
    def delete(self, request, receipt_id):
        receipt = self.get_draft(request, receipt_id)
        if receipt.expense_id is not None or receipt.status == Receipt.Status.SAVED:
            return saved_receipt_response()
        receipt.delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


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

        if receipt.expense_id is not None or receipt.status == Receipt.Status.SAVED:
            return saved_receipt_response()

        serializer = ReceiptExpenseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        expense = serializer.save(user=request.user, source=Expense.Source.RECEIPT)

        receipt.expense = expense
        receipt.status = Receipt.Status.SAVED
        receipt.save(update_fields=["expense", "status", "updated_at"])

        return Response(serializer.data, status=status.HTTP_201_CREATED)
