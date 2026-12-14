from django.db import migrations


class Migration(migrations.Migration):
    dependencies = [
        ("api", "0008_monthlyreport_date_range"),
    ]

    operations = [
        migrations.RemoveField(
            model_name="monthlyreport",
            name="email_sent",
        ),
        migrations.RemoveField(
            model_name="monthlyreport",
            name="sent_at",
        ),
        migrations.DeleteModel(
            name="MonthlyReportEmailSchedule",
        ),
    ]
