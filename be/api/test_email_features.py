import re
from datetime import date, timedelta

from django.conf import settings
from django.contrib.auth import get_user_model
from django.core import mail
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient

from accounts.models import UserRole

from .emailing import is_email_verified
from .models import Category, EmailVerification, Expense, MonthlyReport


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
        response = self.client.post(
            "/api/register/",
            {
                **self.payload,
                "age": 24,
                "gender": "woman",
                "nationality": "Lithuanian",
                "role": UserRole.CHALLENGE_ORGANISER,
            },
            format="json",
        )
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
        self.assertEqual(mail.outbox[0].from_email, settings.DEFAULT_FROM_EMAIL)
        self.assertEqual(mail.outbox[0].to, [self.payload["email"]])
        return re.search(r"\b(\d{6})\b", mail.outbox[0].body).group(1)

    def test_registration_creates_unverified_user_and_sends_code(self):
        code = self._register()
        user = User.objects.get(email="new@example.com")
        verification = EmailVerification.objects.get(user=user)
        self.assertFalse(user.is_active)
        self.assertFalse(is_email_verified(user))
        self.assertNotEqual(verification.code_hash, "")
        self.assertNotIn(code, verification.code_hash)
        self.assertEqual(len(mail.outbox[0].alternatives), 1)
        html = mail.outbox[0].alternatives[0][0]
        self.assertIn("Verify your email", html)
        self.assertIn("Budget Tracker", html)
        self.assertIn(code, html)

    def test_wrong_and_expired_codes_are_rejected(self):
        code = self._register()
        wrong = self.client.post(
            "/api/verify-email/",
            {
                "email": self.payload["email"],
                "code": "000000" if code != "000000" else "111111",
            },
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

    def test_automatic_schedule_endpoint_is_removed(self):
        response = self.client.get("/api/report-email-schedule/")

        self.assertEqual(response.status_code, 404)
        self.assertEqual(len(mail.outbox), 0)
        self.assertFalse(MonthlyReport.objects.exists())

    def test_manual_report_email_uses_exact_saved_range_and_authenticated_user(self):
        report = MonthlyReport.objects.create(
            user=self.user,
            date_from=date(2026, 12, 1),
            date_to=date(2026, 12, 15),
        )
        food = Category.objects.create(
            user=self.user,
            name="Food",
            icon="shopping_cart",
        )
        Expense.objects.create(
            user=self.user,
            merchant="Inside range",
            amount="12.00",
            date="2026-12-10",
            category=food,
        )
        Expense.objects.create(
            user=self.user,
            merchant="Outside range",
            amount="88.00",
            date="2026-12-16",
            category=food,
        )

        response = self.client.post(
            f"/api/monthly-reports/{report.id}/send-email/",
            format="json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].from_email, settings.DEFAULT_FROM_EMAIL)
        self.assertEqual(mail.outbox[0].to, [self.user.email])
        self.assertIn("December 2026", mail.outbox[0].subject)
        self.assertIn("1–15", mail.outbox[0].subject)
        self.assertIn("Total spending: 12.00", mail.outbox[0].body)
        self.assertNotIn("88.00", mail.outbox[0].body)
        self.assertIn("December 1–15, 2026", mail.outbox[0].alternatives[0][0])

        other = User.objects.create_user(
            username="other-report@example.com",
            email="other-report@example.com",
            password="StrongPassword123!",
        )
        other_report = MonthlyReport.objects.create(
            user=other,
            date_from=date(2026, 12, 1),
            date_to=date(2026, 12, 15),
        )
        forbidden = self.client.post(
            f"/api/monthly-reports/{other_report.id}/send-email/",
            format="json",
        )
        self.assertEqual(forbidden.status_code, 404)
        self.assertEqual(len(mail.outbox), 1)
