from django.db import migrations, models


def move_report_schedules_to_vilnius(apps, schema_editor):
    Schedule = apps.get_model("api", "MonthlyReportEmailSchedule")
    Schedule.objects.filter(timezone="UTC").update(timezone="Europe/Vilnius")


def restore_utc_report_schedules(apps, schema_editor):
    Schedule = apps.get_model("api", "MonthlyReportEmailSchedule")
    Schedule.objects.filter(timezone="Europe/Vilnius").update(timezone="UTC")


class Migration(migrations.Migration):
    dependencies = [
        ("api", "0005_emailverification_monthlyreportemailschedule"),
    ]

    operations = [
        migrations.RunPython(
            move_report_schedules_to_vilnius,
            restore_utc_report_schedules,
        ),
        migrations.AlterField(
            model_name="monthlyreportemailschedule",
            name="timezone",
            field=models.CharField(default="Europe/Vilnius", max_length=64),
        ),
    ]
