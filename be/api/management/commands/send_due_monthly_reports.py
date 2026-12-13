import logging
from zoneinfo import ZoneInfo

from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from api.emailing import (
    due_schedule_for_now,
    is_email_verified,
    previous_month,
    send_monthly_report_email,
)
from api.models import MonthlyReport, MonthlyReportEmailSchedule


logger = logging.getLogger(__name__)


class Command(BaseCommand):
    help = "Send due previous-month reports to users with enabled schedules."

    def handle(self, *args, **options):
        sent = 0
        skipped = 0
        failed = 0

        for schedule_id in MonthlyReportEmailSchedule.objects.filter(
            enabled=True,
        ).values_list("id", flat=True):
            try:
                result = self._send_schedule(schedule_id)
            except Exception:
                failed += 1
                logger.exception(
                    "Monthly report email failed for schedule %s",
                    schedule_id,
                )
                continue

            if result == "sent":
                sent += 1
            else:
                skipped += 1

        self.stdout.write(
            self.style.SUCCESS(
                f"Monthly reports: {sent} sent, {skipped} not due/already sent, {failed} failed."
            )
        )

    def _send_schedule(self, schedule_id):
        with transaction.atomic():
            schedule = (
                MonthlyReportEmailSchedule.objects.select_for_update()
                .select_related("user")
                .get(pk=schedule_id)
            )
            if not schedule.enabled or not is_email_verified(schedule.user):
                return "skipped"

            now = timezone.now()
            try:
                local_now = timezone.localtime(now, ZoneInfo(schedule.timezone))
            except Exception:
                local_now = timezone.localtime(now)

            if not due_schedule_for_now(schedule, local_now):
                return "skipped"

            report_year, report_month = previous_month(
                local_now.year,
                local_now.month,
            )
            if (
                schedule.last_sent_year == report_year
                and schedule.last_sent_month == report_month
            ):
                return "skipped"

            report, _ = MonthlyReport.objects.get_or_create(
                user=schedule.user,
                year=report_year,
                month=report_month,
            )
            send_monthly_report_email(schedule.user, report)

            schedule.last_sent_at = now
            schedule.last_sent_year = report_year
            schedule.last_sent_month = report_month
            schedule.save(
                update_fields=[
                    "last_sent_at",
                    "last_sent_year",
                    "last_sent_month",
                    "updated_at",
                ]
            )
            report.email_sent = True
            report.sent_at = now
            report.save(update_fields=["email_sent", "sent_at"])
            return "sent"
