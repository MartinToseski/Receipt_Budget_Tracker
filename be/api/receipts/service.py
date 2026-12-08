import json
import logging
import re
from datetime import date
from decimal import Decimal, InvalidOperation

import pytesseract
from django.conf import settings
from openai import OpenAI
from PIL import Image, ImageOps

logger = logging.getLogger(__name__)


class ReceiptProcessingError(Exception):
    pass


def _normalise_amount(value, decimal_places=2):
    if value is None or value == "":
        return None

    try:
        amount = Decimal(str(value).replace(",", "."))
    except (InvalidOperation, TypeError, ValueError):
        return None

    if not amount.is_finite() or amount < 0:
        return None

    quantum = Decimal("1").scaleb(-decimal_places)
    return amount.quantize(quantum)


def _normalise_quantity(value):
    if value is None or value == "":
        return Decimal("1")

    try:
        quantity = Decimal(str(value).replace(",", "."))
    except (InvalidOperation, TypeError, ValueError):
        return Decimal("1")

    if not quantity.is_finite() or quantity <= 0:
        return Decimal("1")

    return quantity.quantize(Decimal("0.001"))


def _normalise_date(value):
    if not value:
        return date.today().isoformat()

    try:
        return date.fromisoformat(str(value)[:10]).isoformat()
    except ValueError:
        pass

    # Common European receipt formats.
    for pattern in ("%d.%m.%Y", "%d/%m/%Y", "%d-%m-%Y"):
        try:
            from datetime import datetime
            return datetime.strptime(str(value), pattern).date().isoformat()
        except ValueError:
            continue

    return date.today().isoformat()


def run_ocr(image_path):
    try:
        with Image.open(image_path) as source:
            image = ImageOps.exif_transpose(source)
            image = image.convert("RGB")
            text = pytesseract.image_to_string(
                image,
                lang=getattr(settings, "RECEIPT_OCR_LANG", "lit+eng"),
                timeout=getattr(settings, "RECEIPT_OCR_TIMEOUT", 30),
            )
    except Exception as exc:
        logger.warning("Receipt OCR failed: %s", type(exc).__name__)
        raise ReceiptProcessingError(
            "Could not read the uploaded image. Try a clearer image."
        ) from exc

    if not text.strip():
        raise ReceiptProcessingError(
            "No readable text was found in the image."
        )

    return text


def _fallback_result(ocr_text):
    """
    Return editable defaults if the LLM is disabled or unavailable.
    The user can still correct merchant, date, total and items manually.
    """
    lines = [line.strip() for line in ocr_text.splitlines() if line.strip()]

    return {
        "merchant": lines[0][:255] if lines else "",
        "date": date.today().isoformat(),
        "total": "",
        "items": [],
        "warnings": [
            "Automatic receipt interpretation was unavailable. "
            "Please enter or correct the receipt details."
        ],
    }


def extract_receipt_data(ocr_text):
    api_key = getattr(settings, "RECEIPT_LLM_API_KEY", "")
    base_url = getattr(settings, "RECEIPT_LLM_BASE_URL", "")
    model = getattr(settings, "RECEIPT_LLM_MODEL", "")

    if not api_key or not base_url or not model:
        return _fallback_result(ocr_text)

    client = OpenAI(
        api_key=api_key,
        base_url=base_url,
        timeout=getattr(settings, "RECEIPT_LLM_TIMEOUT_SECONDS", 20),
        max_retries=1,
    )

    system_prompt = """
You are an assistant that extracts structured purchase information from
OCR text obtained by scanning a retail receipt.

CONTEXT:
- The input is text extracted from a receipt using OCR, not the original image.
- The receipt is expected to be primarily in Lithuanian, but it may contain
  English words, abbreviations, product codes, or other languages.
- OCR may contain spelling errors, broken lines, misplaced characters,
  unusual spacing, and incorrectly recognised digits or punctuation.
- Lithuanian receipts commonly use a comma as the decimal separator.
- Your task is to identify the merchant, receipt date, final receipt total,
  and each separately purchased product or service.

OBJECTIVE:
Extract each purchased product or service as a separate item.
For every item, identify:
1. product_name: the product or service name.
2. quantity: the purchased quantity.
3. unit_price: the price for one unit, if identifiable.
4. total_price: the total price charged for that item.

OUTPUT:
Return one valid JSON object with exactly this structure:

{
  "merchant": "string or empty string",
  "date": "YYYY-MM-DD or empty string",
  "total": "decimal number as a string or empty string",
  "items": [
    {
      "product_name": "string",
      "quantity": "decimal number as a string",
      "unit_price": "decimal number as a string or null",
      "total_price": "decimal number as a string or null"
    }
  ],
  "warnings": ["string"]
}

EXTRACTION RULES:
- Use only information present in the OCR text. Never invent products,
  quantities, prices, merchant names, or dates.
- Extract each purchased product or service as a separate item.
- Do not combine different products into one item.
- Preserve the product name as accurately as possible. Correct obvious
  OCR errors only when the intended text is clear.
- If a quantity is explicitly shown, extract it. This includes fractional
  quantities such as kilograms or litres.
- If no quantity is shown, use quantity "1".
- Distinguish unit_price from total_price. For example:
  "2 x 1,19" means quantity "2", unit_price "1.19",
  total_price "2.38", if the receipt clearly indicates that interpretation.
- "0,82 kg x 8,99" means quantity "0.82",
  unit_price "8.99", and total_price approximately "7.37",
  if that interpretation is supported by the text.
- If the receipt explicitly provides a line total, use that as total_price.
- Do not calculate a missing price unless it can be derived unambiguously
  from the available quantity and price information.
- If unit_price cannot be identified, return null for unit_price.
- If total_price cannot be identified reliably, return null for total_price.
- Convert decimal commas to decimal points in numeric output.
- Do not include currency symbols in numeric values.
- Do not interpret a product code, discount percentage, or tax rate as
  a quantity or price.
- Do not include payment information, card details, loyalty points,
  or change given as purchased items.
- Do not include subtotals, VAT/tax summaries, discounts, deposits,
  rounding adjustments, or the final receipt total as purchased items.
- The "total" field must represent the final amount payable/paid for
  the receipt, not a subtotal.
- If the receipt contains ambiguous or unreadable information, leave the
  affected value null or empty and explain the uncertainty in warnings.
- Do not claim that item totals match the receipt total unless they do.

Return JSON only. Do not include Markdown, explanations, or text outside
the JSON object.
"""


    try:
        response = client.chat.completions.create(
            model=model,
            temperature=0,
            response_format={"type": "json_object"},
            messages=[
                {"role": "system", "content": system_prompt},
                {
                    "role": "user",
                    "content": (
                        "Extract the receipt information from the following OCR text. "
                        "Treat it as Lithuanian receipt text unless the content indicates otherwise. "
                        "Pay particular attention to identifying separate purchased items, "
                        "their quantities, unit prices, and line totals. "
                        "Do not infer information that is not supported by the text.\n\n"
                        + ocr_text[:18000]
                    ),
                },
            ],
        )

        content = response.choices[0].message.content
        parsed = json.loads(content or "{}")

    except Exception as exc:
        logger.warning(
            "Receipt LLM extraction failed: %s",
            type(exc).__name__,
        )
        result = _fallback_result(ocr_text)
        result["warnings"].append(
            "Automatic interpretation failed. Please review all fields."
        )
        return result

    merchant = str(parsed.get("merchant") or "").strip()[:255]
    total = _normalise_amount(parsed.get("total"))

    items = []

    raw_items = parsed.get("items", [])
    if not isinstance(raw_items, list):
        raw_items = []

    for item in raw_items[:200]:
        if not isinstance(item, dict):
            continue

        product_name = str(item.get("product_name") or "").strip()[:255]

        if not product_name:
            continue

        quantity = _normalise_quantity(item.get("quantity"))
        unit_price = _normalise_amount(
            item.get("unit_price"),
            decimal_places=4,
        )
        total_price = _normalise_amount(
            item.get("total_price"),
            decimal_places=2,
        )

        # Do not silently discard an item just because OCR could not
        # identify its price. The user can correct it in the review page.
        items.append({
            "product_name": product_name,
            "quantity": str(quantity),
            "unit_price": (
                str(unit_price) if unit_price is not None else None
            ),
            "total_price": (
                str(total_price) if total_price is not None else None
            ),
            "category": "",
        })

    warnings = parsed.get("warnings", [])
    if not isinstance(warnings, list):
        warnings = []

    result = {
        "merchant": merchant,
        "date": _normalise_date(parsed.get("date")),
        "total": str(total) if total is not None else "",
        "items": items,
        "warnings": [str(w)[:300] for w in warnings[:20]],
    }

    if not merchant:
        result["warnings"].append("Merchant was not identified.")

    if total is None:
        result["warnings"].append("Receipt total was not identified.")

    if not items:
        result["warnings"].append(
            "No individual purchased items could be identified. "
            "Enter them manually."
        )

    if any(item["total_price"] is None for item in items):
        result["warnings"].append(
            "One or more item prices could not be identified reliably."
        )

    return result


def process_receipt(receipt):
    ocr_text = run_ocr(receipt.image.path)
    extracted = extract_receipt_data(ocr_text)

    receipt.ocr_text = ocr_text
    receipt.extracted_data = extracted
    receipt.status = receipt.Status.PROCESSED
    receipt.processing_error = ""
    receipt.save(
        update_fields=[
            "ocr_text",
            "extracted_data",
            "status",
            "processing_error",
            "updated_at",
        ]
    )

    return extracted