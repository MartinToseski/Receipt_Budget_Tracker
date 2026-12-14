import re
from datetime import timedelta
from unittest.mock import patch

from django.contrib.auth import get_user_model
from django.conf import settings
from django.core import mail
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from .models import PasswordResetCode


User = get_user_model()


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class PasswordResetTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.password = "OriginalPassword123!"
        self.user = User.objects.create_user(
            username="reset@example.com",
            email="reset@example.com",
            password=self.password,
        )

    def _request_code(self, email="reset@example.com"):
        response = self.client.post(
            "/api/forgot-password/",
            {"email": email},
            format="json",
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.data["message"],
            "If an account exists for this email, password reset instructions have been sent.",
        )
        return re.search(r"\b(\d{6})\b", mail.outbox[-1].body).group(1)

    def _reset(self, code, **changes):
        payload = {
            "email": self.user.email,
            "code": code,
            "new_password": "NewPassword456!",
            "confirm_password": "NewPassword456!",
            **changes,
        }
        return self.client.post("/api/reset-password/", payload, format="json")

    def test_existing_and_unknown_email_have_same_generic_response(self):
        existing = self.client.post(
            "/api/forgot-password/",
            {"email": self.user.email},
            format="json",
        )
        unknown = self.client.post(
            "/api/forgot-password/",
            {"email": "unknown@example.com"},
            format="json",
        )

        self.assertEqual(existing.status_code, unknown.status_code)
        self.assertEqual(existing.data, unknown.data)
        self.assertEqual(len(mail.outbox), 1)
        self.assertEqual(mail.outbox[0].from_email, settings.DEFAULT_FROM_EMAIL)
        self.assertEqual(mail.outbox[0].to, [self.user.email])

        code = re.search(r"\b(\d{6})\b", mail.outbox[0].body).group(1)
        reset = PasswordResetCode.objects.get(user=self.user)
        self.assertNotIn(code, reset.code_hash)
        self.assertEqual(len(mail.outbox[0].alternatives), 1)
        self.assertIn(code, mail.outbox[0].alternatives[0][0])
        self.assertIn("Reset your password", mail.outbox[0].alternatives[0][0])

    def test_reset_code_wrong_and_expired_are_rejected(self):
        code = self._request_code()
        wrong = self._reset("000000" if code != "000000" else "111111")
        self.assertEqual(wrong.status_code, 400)
        self.assertIn("code", wrong.data)

        reset = PasswordResetCode.objects.get(user=self.user)
        reset.expires_at = timezone.now() - timedelta(seconds=1)
        reset.save(update_fields=["expires_at"])
        expired = self._reset(code)
        self.assertEqual(expired.status_code, 400)
        self.assertIn("code", expired.data)

    def test_resend_is_rate_limited_and_invalidates_old_code(self):
        with patch("api.emailing.secrets.randbelow", side_effect=[123456, 654321]):
            first_code = self._request_code()
            blocked = self.client.post(
                "/api/forgot-password/",
                {"email": self.user.email},
                format="json",
            )
            self.assertEqual(blocked.status_code, 200)
            self.assertEqual(len(mail.outbox), 1)

            reset = PasswordResetCode.objects.get(user=self.user)
            reset.last_sent_at = timezone.now() - timedelta(minutes=2)
            reset.save(update_fields=["last_sent_at"])
            second_code = self._request_code()

        self.assertNotEqual(first_code, second_code)
        self.assertEqual(len(mail.outbox), 2)
        old_code = self._reset(first_code)
        self.assertEqual(old_code.status_code, 400)
        new_code = self._reset(second_code)
        self.assertEqual(new_code.status_code, 200)

    def test_password_mismatch_and_weak_password_are_rejected(self):
        code = self._request_code()
        mismatch = self._reset(code, confirm_password="DifferentPassword456!")
        self.assertEqual(mismatch.status_code, 400)
        self.assertIn("confirm_password", mismatch.data)

        weak = self._reset(code, new_password="password", confirm_password="password")
        self.assertEqual(weak.status_code, 400)
        self.assertIn("new_password", weak.data)

    def test_successful_reset_changes_password_invalidates_tokens_and_is_single_use(self):
        code = self._request_code()
        token = Token.objects.create(user=self.user)

        response = self._reset(code)

        self.assertEqual(response.status_code, 200)
        self.assertTrue(response.data["message"].startswith("Password changed successfully"))
        self.user.refresh_from_db()
        self.assertTrue(self.user.check_password("NewPassword456!"))
        self.assertFalse(self.user.check_password(self.password))
        self.assertFalse(Token.objects.filter(key=token.key).exists())

        old_login = self.client.post(
            "/api/login/",
            {"email": self.user.email, "password": self.password},
            format="json",
        )
        new_login = self.client.post(
            "/api/login/",
            {"email": self.user.email, "password": "NewPassword456!"},
            format="json",
        )
        self.assertEqual(old_login.status_code, 400)
        self.assertEqual(new_login.status_code, 200)

        self.client.credentials(HTTP_AUTHORIZATION=f"Token {token.key}")
        self.assertEqual(self.client.get("/api/me/").status_code, 401)

        self.client.credentials()
        reused = self._reset(code, new_password="AnotherPassword789!", confirm_password="AnotherPassword789!")
        self.assertEqual(reused.status_code, 400)
