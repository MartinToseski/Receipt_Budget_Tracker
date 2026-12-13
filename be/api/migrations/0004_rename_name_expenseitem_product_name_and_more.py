import re
from decimal import Decimal, InvalidOperation

from django.db import migrations, models


def migrate_expense_items(apps, schema_editor):
    ExpenseItem = apps.get_model("api", "ExpenseItem")

    pattern = re.compile(
        r"^\s*([\d.,]+)\s*([a-zA-Z]+)?\s*[×x]\s*€?\s*([\d.,]+)\s*$"
    )

    for item in ExpenseItem.objects.all().iterator():
        quantity = Decimal("1")
        unit_price = None
        detail = (item.detail or "").strip()

        match = pattern.match(detail)

        if match:
            try:
                quantity = Decimal(match.group(1).replace(",", "."))
                unit_price = Decimal(match.group(3).replace(",", "."))
            except InvalidOperation:
                quantity = Decimal("1")
                unit_price = None

        item.quantity = quantity
        item.unit_price = unit_price
        item.save(update_fields=["quantity", "unit_price"])


class Migration(migrations.Migration):

    dependencies = [
        ("api", "0003_expense_source_receipt_recurringexpense_and_more"),
    ]

    operations = [
        migrations.RenameField(
            model_name="expenseitem",
            old_name="name",
            new_name="product_name",
        ),
        migrations.RenameField(
            model_name="expenseitem",
            old_name="amount",
            new_name="total_price",
        ),
        migrations.AlterField(
            model_name="expenseitem",
            name="total_price",
            field=models.DecimalField(
                max_digits=12,
                decimal_places=2,
                null=True,
                blank=True,
            ),
        ),
        migrations.AddField(
            model_name="expenseitem",
            name="quantity",
            field=models.DecimalField(
                decimal_places=3,
                default=1,
                max_digits=12,
            ),
        ),
        migrations.AddField(
            model_name="expenseitem",
            name="unit_price",
            field=models.DecimalField(
                blank=True,
                decimal_places=4,
                max_digits=12,
                null=True,
            ),
        ),
        migrations.RunPython(
            migrate_expense_items,
            migrations.RunPython.noop,
        ),
    ]