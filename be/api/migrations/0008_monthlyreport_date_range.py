from calendar import monthrange
from datetime import date

from django.db import migrations, models


def populate_report_ranges(apps, schema_editor):
    Report = apps.get_model("api", "MonthlyReport")
    for report in Report.objects.all().iterator():
        start = date(report.year, report.month, 1)
        report.date_from = start
        report.date_to = start.replace(day=monthrange(report.year, report.month)[1])
        report.save(update_fields=["date_from", "date_to"])


class Migration(migrations.Migration):
    dependencies = [
        ("api", "0007_passwordresetcode"),
    ]

    operations = [
        migrations.AddField(
            model_name="monthlyreport",
            name="date_from",
            field=models.DateField(null=True),
        ),
        migrations.AddField(
            model_name="monthlyreport",
            name="date_to",
            field=models.DateField(null=True),
        ),
        migrations.RunPython(populate_report_ranges, migrations.RunPython.noop),
        migrations.AlterField(
            model_name="monthlyreport",
            name="date_from",
            field=models.DateField(),
        ),
        migrations.AlterField(
            model_name="monthlyreport",
            name="date_to",
            field=models.DateField(),
        ),
        migrations.RemoveConstraint(
            model_name="monthlyreport",
            name="unique_monthly_report_per_user",
        ),
        migrations.AddConstraint(
            model_name="monthlyreport",
            constraint=models.UniqueConstraint(
                fields=("user", "date_from", "date_to"),
                name="unique_report_range_per_user",
            ),
        ),
    ]
