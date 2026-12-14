import re
from datetime import datetime, time, timedelta, timezone as dt_timezone
from unittest.mock import patch
from zoneinfo import ZoneInfo

from django.contrib.auth import get_user_model
from django.core import mail
from django.core.management import call_command
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from accounts.models import UserRole
from .categorisation.service import get_default_category
from .emailing import is_email_verified
from .models import Category, EmailVerification, Expense, MonthlyReport, MonthlyReportEmailSchedule


User = get_user_model()


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class EmailVerificationTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.password = "StrongPassword123!"
        self.payload = {
            "username": "new-user",
            "email": "new@example.com",
            "password": self.password,
            "confirm_password": self.password,
        }

    def test_registration_stores_only_account_fields_and_does_not_grant_a_role(self):
        response = self.client.post("/api/register/", {
            **self.payload, "age": 24, "gender": "woman", "nationality": "Lithuanian",
            "role": UserRole.CHALLENGE_ORGANISER,
        }, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        user = User.objects.get(email=self.payload["email"])
        self.assertEqual(user.username, "new-user")
        self.assertEqual(
            {field.name for field in User._meta.local_concrete_fields},
            {"id", "username", "email", "password", "role"},
        )
        self.assertEqual(user.role, UserRole.USER)
        self.assertNotIn("password", response.data["user"])

    def _register(self):
        response = self.client.post("/api/register/", self.payload, format="json")
        self.assertEqual(response.status_code, 201)
        self.assertEqual(len(mail.outbox), 1)
        code = re.search(r"\b(\d{6})\b", mail.outbox[0].body).group(1)
        return code

    def test_registration_creates_unverified_user_and_sends_code(self):
        code = self._register()
        user = User.objects.get(email="new@example.com")
        verification = EmailVerification.objects.get(user=user)
        self.assertFalse(user.is_active)
        self.assertFalse(is_email_verified(user))
        self.assertNotEqual(verification.code_hash, "")
        self.assertNotIn(re.search(r"\b(\d{6})\b", mail.outbox[0].body).group(1), verification.code_hash)
        self.assertEqual(len(mail.outbox[0].alternatives), 1)
        html = mail.outbox[0].alternatives[0][0]
        self.assertIn("Verify your email", html)
        self.assertIn("Budget Tracker", html)
        self.assertIn(code, html)

    def test_wrong_and_expired_codes_are_rejected(self):
        code = self._register()
        wrong = self.client.post(
            "/api/verify-email/",
            {"email": self.payload["email"], "code": "000000" if code != "000000" else "111111"},
            format="json",
        )
        self.assertEqual(wrong.status_code, 400)

        verification = EmailVerification.objects.get(user__email=self.payload["email"])
        verification.expires_at = timezone.now() - timedelta(seconds=1)
        verification.save(update_fields=["expires_at"])
        expired = self.client.post(
            "/api/verify-email/",
            {"email": self.payload["email"], "code": code},
            format="json",
        )
        self.assertEqual(expired.status_code, 400)
        self.assertFalse(User.objects.get(email=self.payload["email"]).is_active)

    def test_correct_code_verifies_and_allows_login(self):
        code = self._register()
        blocked = self.client.post(
            "/api/login/",
            {"email": self.payload["email"], "password": self.password},
            format="json",
        )
        self.assertEqual(blocked.status_code, 400)
        self.assertIn("verify your email", str(blocked.data["detail"]))

        verified = self.client.post(
            "/api/verify-email/",
            {"email": self.payload["email"], "code": code},
            format="json",
        )
        self.assertEqual(verified.status_code, 200)
        self.assertTrue(User.objects.get(email=self.payload["email"]).is_active)

        login = self.client.post(
            "/api/login/",
            {"email": self.payload["email"], "password": self.password},
            format="json",
        )
        self.assertEqual(login.status_code, 200)

        old_code = self.client.post(
            "/api/verify-email/",
            {"email": self.payload["email"], "code": code},
            format="json",
        )
        self.assertEqual(old_code.status_code, 400)

    def test_resend_obeys_cooldown_and_existing_users_remain_verified(self):
        self._register()
        cooldown = self.client.post(
            "/api/resend-verification/",
            {"email": self.payload["email"]},
            format="json",
        )
        self.assertEqual(cooldown.status_code, 429)

        existing = User.objects.create_user(
            username="old@example.com",
            email="old@example.com",
            password=self.password,
        )
        self.assertTrue(existing.is_active)
        self.assertTrue(is_email_verified(existing))


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class MonthlyReportEmailTests(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(
            username="report@example.com",
            email="report@example.com",
            password="StrongPassword123!",
        )
        self.client = APIClient()
        self.client.force_authenticate(self.user)

    def test_user_can_only_update_own_schedule_and_email_is_verified_address(self):
        response = self.client.get("/api/report-email-schedule/")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["verified_email"], self.user.email)
        self.assertEqual(response.data["timezone"], "Europe/Vilnius")

        response = self.client.put(
            "/api/report-email-schedule/",
            {"enabled": True, "day_of_month": 31, "send_time": "18:30:00"},
            format="json",
        )
        self.assertEqual(response.status_code, 200)
        schedule = MonthlyReportEmailSchedule.objects.get(user=self.user)
        self.assertTrue(schedule.enabled)
        self.assertEqual(schedule.day_of_month, 31)
        self.assertEqual(schedule.send_time, time(18, 30))

        other = User.objects.create_user(
            username="other@example.com",
            email="other@example.com",
            password="StrongPassword123!",
        )
        token = Token.objects.create(user=other)
        other_client = APIClient()
        other_client.credentials(HTTP_AUTHORIZATION=f"Token {token.key}")
        other_response = other_client.get("/api/report-email-schedule/")
        self.assertEqual(other_response.status_code, 200)
        self.assertEqual(other_response.data["verified_email"], other.email)
        self.assertNotEqual(
            MonthlyReportEmailSchedule.objects.get(user=other).day_of_month,
            schedule.day_of_month,
        )

    @patch("api.management.commands.send_due_monthly_reports.send_monthly_report_email")
    def test_due_schedule_sends_previous_month_and_duplicate_is_skipped(self, send_email):
        schedule = MonthlyReportEmailSchedule.objects.create(
            user=self.user,
            enabled=True,
            day_of_month=31,
            send_time=time(9, 0),
        )
        Expense.objects.create(
            user=self.user,
            merchant="January rent",
            amount="100.00",
            date="2027-01-15",
            category=get_default_category(self.user),
        )
        now = datetime(2027, 2, 28, 9, 0, tzinfo=dt_timezone.utc)
        with patch("django.utils.timezone.now", return_value=now):
            call_command("send_due_monthly_reports")
            call_command("send_due_monthly_reports")

        self.assertEqual(send_email.call_count, 1)
        report = MonthlyReport.objects.get(user=self.user)
        self.assertEqual((report.year, report.month), (2027, 1))
        schedule.refresh_from_db()
        self.assertEqual((schedule.last_sent_year, schedule.last_sent_month), (2027, 1))

    @patch("api.management.commands.send_due_monthly_reports.send_monthly_report_email")
    def test_send_failure_does_not_mark_schedule_sent(self, send_email):
        send_email.side_effect = RuntimeError("SMTP unavailable")
        MonthlyReportEmailSchedule.objects.create(
            user=self.user,
            enabled=True,
            day_of_month=1,
            send_time=time(9, 0),
        )
        now = datetime(2027, 2, 1, 9, 0, tzinfo=dt_timezone.utc)
        with patch("django.utils.timezone.now", return_value=now):
            call_command("send_due_monthly_reports")
        schedule = MonthlyReportEmailSchedule.objects.get(user=self.user)
        self.assertIsNone(schedule.last_sent_at)
        self.assertFalse(MonthlyReport.objects.filter(user=self.user).exists())

    @patch("api.management.commands.send_due_monthly_reports.send_monthly_report_email")
    def test_non_due_schedule_does_not_send(self, send_email):
        MonthlyReportEmailSchedule.objects.create(
            user=self.user,
            enabled=True,
            day_of_month=5,
            send_time=time(18, 0),
        )
        now = datetime(2027, 2, 1, 18, 0, tzinfo=dt_timezone.utc)
        with patch("django.utils.timezone.now", return_value=now):
            call_command("send_due_monthly_reports")
        send_email.assert_not_called()

    def test_report_email_contains_totals_and_verified_recipient(self):
        MonthlyReportEmailSchedule.objects.create(
            user=self.user,
            enabled=True,
            day_of_month=1,
            send_time=time(9, 0),
        )
        food = Category.objects.create(user=self.user, name="Food", icon="shopping_cart")
        travel = Category.objects.create(user=self.user, name="Travel", icon="directions_car")
        Expense.objects.create(
            user=self.user,
            merchant="Groceries",
            amount="25.50",
            date="2026-12-10",
            category=food,
        )
        Expense.objects.create(
            user=self.user,
            merchant="Bus",
            amount="4.50",
            date="2026-12-11",
            category=travel,
        )
        Expense.objects.create(
            user=self.user,
            merchant="Previous month",
            amount="10.00",
            date="2026-11-20",
            category=food,
        )
        now = datetime(2027, 1, 1, 9, 0, tzinfo=dt_timezone.utc)
        with patch("django.utils.timezone.now", return_value=now):
            call_command("send_due_monthly_reports")

        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].to, [self.user.email])
        self.assertIn("Total spending: 30.00", mail.outbox[0].body)
        self.assertIn("Expense count: 2", mail.outbox[0].body)
        self.assertIn("Food: 25.50", mail.outbox[0].body)
        self.assertEqual(len(mail.outbox[0].alternatives), 1)
        html = mail.outbox[0].alternatives[0][0]
        self.assertIn("&euro;30.00", html)
        self.assertIn("Food", html)
        self.assertIn("85.0%", html)
        self.assertIn("Spending increased by 200.00%", html)

    @patch("api.management.commands.send_due_monthly_reports.send_monthly_report_email")
    def test_scheduler_uses_vilnius_local_time_and_dst(self, send_email):
        MonthlyReportEmailSchedule.objects.create(
            user=self.user,
            enabled=True,
            day_of_month=9,
            send_time=time(1, 35),
        )
        vilnius = ZoneInfo("Europe/Vilnius")

        before_winter = datetime(2027, 1, 9, 1, 34, tzinfo=vilnius)
        at_winter = datetime(2027, 1, 9, 1, 35, tzinfo=vilnius)
        with patch(
            "django.utils.timezone.now",
            return_value=before_winter.astimezone(dt_timezone.utc),
        ):
            call_command("send_due_monthly_reports")
        send_email.assert_not_called()

        with patch(
            "django.utils.timezone.now",
            return_value=at_winter.astimezone(dt_timezone.utc),
        ):
            call_command("send_due_monthly_reports")
        self.assertEqual(send_email.call_count, 1)

        # July has Lithuania's daylight-saving offset, but the same 01:35 wall time.
        at_summer = datetime(2027, 7, 9, 1, 35, tzinfo=vilnius)
        with patch(
            "django.utils.timezone.now",
            return_value=at_summer.astimezone(dt_timezone.utc),
        ):
            call_command("send_due_monthly_reports")
        self.assertEqual(send_email.call_count, 2)
