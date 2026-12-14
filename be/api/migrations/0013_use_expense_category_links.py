import django.db.models.deletion
from django.db import migrations, models


def backfill_categories(apps, schema_editor):
    database = schema_editor.connection.alias
    categories = apps.get_model("api", "Category").objects.using(database)
    by_name = {}
    defaults = {}
    for category in categories.all().iterator(chunk_size=1000):
        by_name[(category.user_id, category.name.casefold())] = category.pk
        if category.isDefault:
            defaults[category.user_id] = category.pk

    for model_name in ("Expense", "RecurringExpense"):
        records = apps.get_model("api", model_name).objects.using(database)
        batch = []
        for record in records.only("id", "user_id", "category").iterator(chunk_size=1000):
            user_id = record.user_id
            default_id = defaults.get(user_id)
            if default_id is None:
                default_id = by_name.get((user_id, "uncategorised"))
                if default_id is None:
                    default_id = categories.create(
                        user_id=user_id, name="Uncategorised", icon="inbox", isDefault=True,
                    ).pk
                else:
                    categories.filter(pk=default_id).update(isDefault=True)
                defaults[user_id] = default_id

            record.category_link_id = by_name.get(
                (user_id, record.category.strip().casefold()), default_id,
            )
            batch.append(record)
            if len(batch) == 1000:
                records.bulk_update(batch, ["category_link"])
                batch.clear()
        if batch:
            records.bulk_update(batch, ["category_link"])

    if schema_editor.connection.vendor == "postgresql":
        # Flush deferred FK checks before changing the columns in this transaction.
        schema_editor.execute("SET CONSTRAINTS ALL IMMEDIATE")


class Migration(migrations.Migration):
    dependencies = [("api", "0012_unlink_recurring_occurrence_expense")]

    operations = [
        migrations.AddField(
            model_name="expense",
            name="category_link",
            field=models.ForeignKey(
                null=True, on_delete=django.db.models.deletion.RESTRICT,
                related_name="expenses", to="api.category",
            ),
        ),
        migrations.AddField(
            model_name="recurringexpense",
            name="category_link",
            field=models.ForeignKey(
                null=True, on_delete=django.db.models.deletion.RESTRICT,
                related_name="recurring_expenses", to="api.category",
            ),
        ),
        migrations.RunPython(backfill_categories, migrations.RunPython.noop),
        migrations.RemoveField(model_name="expenseitem", name="category"),
        migrations.RemoveField(model_name="expense", name="recurring"),
        migrations.RemoveField(model_name="expense", name="category"),
        migrations.RemoveField(model_name="recurringexpense", name="category"),
        migrations.RenameField(model_name="expense", old_name="category_link", new_name="category"),
        migrations.RenameField(model_name="recurringexpense", old_name="category_link", new_name="category"),
        migrations.AlterField(
            model_name="expense",
            name="category",
            field=models.ForeignKey(
                on_delete=django.db.models.deletion.RESTRICT, related_name="expenses", to="api.category",
            ),
        ),
        migrations.AlterField(
            model_name="recurringexpense",
            name="category",
            field=models.ForeignKey(
                on_delete=django.db.models.deletion.RESTRICT,
                related_name="recurring_expenses", to="api.category",
            ),
        ),
        # Item categories and the original recurrence flags cannot be reconstructed.
        migrations.RunPython(migrations.RunPython.noop),
    ]
