from decimal import Decimal, InvalidOperation

from django.core.files.uploadhandler import MemoryFileUploadHandler
from django.utils.decorators import method_decorator
from django.views.decorators.cache import never_cache
from PIL import Image
from rest_framework import serializers, status
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Expense
from .serializers import ExpenseItemSerializer, ExpenseSerializer
from .receipts.service import process_receipt, ReceiptProcessingError


MAX_RECEIPT_BYTES = 10 * 1024 * 1024
ALLOWED_FORMATS = {"JPEG", "PNG", "WEBP"}


class ReceiptUploadHandler(MemoryFileUploadHandler):
    def handle_raw_input(self, input_data, META, content_length, boundary, encoding=None):
        self.activated = True
        self.bytes_received = 0

    def receive_data_chunk(self, raw_data, start):
        self.bytes_received += len(raw_data)
        if self.bytes_received > MAX_RECEIPT_BYTES:
            raise serializers.ValidationError({"image": ["Image must be 10 MB or smaller."]})
        return super().receive_data_chunk(raw_data, start)


def validate_receipt_image(upload):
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

    def validate(self, attrs):
        if attrs.get("recurring") or "frequency" in attrs:
            raise serializers.ValidationError(
                {"recurring": "Receipt expenses cannot be recurring."}
            )
        return super().validate(attrs)

@method_decorator(never_cache, name="dispatch")
class ReceiptUploadView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    def initialize_request(self, request, *args, **kwargs):
        request.upload_handlers = [ReceiptUploadHandler(request)]
        return super().initialize_request(request, *args, **kwargs)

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

        try:
            extracted = process_receipt(upload)
        except ReceiptProcessingError as exc:
            return Response({
                "status": "failed", "error": str(exc), "can_review_manually": True,
            })
        return Response({**extracted, "status": "processed"})


class ReceiptExpenseCreateView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [JSONParser]

    def post(self, request):
        serializer = ReceiptExpenseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(user=request.user, source=Expense.Source.RECEIPT)
        return Response(serializer.data, status=status.HTTP_201_CREATED)
