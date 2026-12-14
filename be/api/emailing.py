import secrets
from calendar import monthrange
from datetime import date, timedelta
from decimal import Decimal

from django.conf import settings
from django.contrib.auth.hashers import check_password, make_password
from django.core.mail import EmailMultiAlternatives
from django.template.loader import render_to_string
from django.utils import timezone

from .models import EmailVerification, PasswordResetCode


VERIFICATION_CODE_TTL = timedelta(minutes=10)
VERIFICATION_RESEND_COOLDOWN = timedelta(seconds=60)
PASSWORD_RESET_CODE_TTL = timedelta(minutes=10)
PASSWORD_RESET_RESEND_COOLDOWN = timedelta(seconds=60)


def is_email_verified(user):
    """Users created before email verification was introduced remain compatible."""
    verification = EmailVerification.objects.filter(user=user).first()
    return verification is None or verification.verified_at is not None


def verification_email_body(user, code):
    return (
        f"Hi {user.username or 'there'},\n\n"
        "Thanks for creating your Budget Tracker account.\n\n"
        f"Use this verification code to verify your email: {code}\n\n"
        "This code will expire in 10 minutes. If you did not create this account, "
        "you can safely ignore this email.\n\n"
        "Budget Tracker\n"
        "Personal finance made easier"
    )


def verification_email_html(user, code):
    return render_to_string(
        "api/emails/verification.html",
        {
            "user_name": user.username or "there",
            "code": code,
            "expiration": "10 minutes",
        },
    )


def password_reset_email_body(user, code):
    return (
        f"Hi {user.username or 'there'},\n\n"
        "We received a request to reset your Budget Tracker password.\n\n"
        f"Use this password reset code: {code}\n\n"
        "This code will expire in 10 minutes. If you did not request a password reset, "
        "you can safely ignore this email.\n\n"
        "Budget Tracker\n"
        "Personal finance made easier"
    )


def password_reset_email_html(user, code):
    return render_to_string(
        "api/emails/password_reset.html",
        {
            "user_name": user.username or "there",
            "code": code,
            "expiration": "10 minutes",
        },
    )


def _new_six_digit_code():
    return f"{secrets.randbelow(1_000_000):06d}"


def issue_verification_code(user):
    code = _new_six_digit_code()
    now = timezone.now()
    EmailVerification.objects.update_or_create(
        user=user,
        defaults={
            "code_hash": make_password(code),
            "expires_at": now + VERIFICATION_CODE_TTL,
            "last_sent_at": now,
            "verified_at": None,
        },
    )
    message = EmailMultiAlternatives(
        "Verify your Budget Tracker email",
        verification_email_body(user, code),
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
    )
    message.attach_alternative(verification_email_html(user, code), "text/html")
    message.send(fail_silently=False)
    return code


def issue_password_reset_code(user):
    code = _new_six_digit_code()
    now = timezone.now()
    PasswordResetCode.objects.update_or_create(
        user=user,
        defaults={
            "code_hash": make_password(code),
            "expires_at": now + PASSWORD_RESET_CODE_TTL,
            "last_sent_at": now,
            "used_at": None,
        },
    )
    message = EmailMultiAlternatives(
        "Reset your Budget Tracker password",
        password_reset_email_body(user, code),
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
    )
    message.attach_alternative(password_reset_email_html(user, code), "text/html")
    message.send(fail_silently=False)
    return code


def verify_code(user, code):
    verification = EmailVerification.objects.filter(user=user).first()
    if verification is None or verification.verified_at is not None:
        return False, "Invalid verification code."
    if verification.expires_at <= timezone.now():
        return False, "This verification code has expired."
    if not check_password(code, verification.code_hash):
        return False, "Invalid verification code."

    now = timezone.now()
    verification.code_hash = ""
    verification.verified_at = now
    verification.save(update_fields=["code_hash", "verified_at"])
    return True, "Email verified successfully."


def _report_analysis(user, report):
    from .insights import calculate_report_range

    first = getattr(report, "date_from", None)
    last = getattr(report, "date_to", None)
    if first is None:
        first = date(report.year, report.month, 1)
    if last is None:
        last = first.replace(day=monthrange(first.year, first.month)[1])
    return first, last, calculate_report_range(user, first, last)


def _date_range_label(first, last):
    if first == last:
        return f"{first.day} {first.strftime('%B %Y')}"
    if first.year == last.year and first.month == last.month:
        return f"{first.strftime('%B')} {first.day}–{last.day}, {first.year}"
    return (
        f"{first.day} {first.strftime('%B %Y')} – "
        f"{last.day} {last.strftime('%B %Y')}"
    )


def _report_title_label(first, last):
    if first.year == last.year and first.month == last.month:
        return f"{first.strftime('%B %Y')} ({first.day}–{last.day})"
    return _date_range_label(first, last)


def _report_context(user, report, first, last, analysis):
    total = Decimal(analysis["total_spending"])
    category_rows = []
    for row in analysis["category_totals"]:
        category_total = Decimal(row["total"])
        percentage = (category_total / total * Decimal("100")) if total else Decimal("0")
        category_rows.append({
            **row,
            "percentage": f"{percentage:.1f}%",
        })

    trend = analysis["trend"]
    change = trend["percentage_change"]
    if change is None:
        trend_label = "No previous spending baseline available."
        trend_detail = "There is no previous-month spending baseline to compare against."
        trend_tone = "#718078"
        trend_background = "#F3F6F4"
    elif trend["direction"] == "increasing":
        trend_label = f"Spending increased by {abs(change):.2f}%"
        trend_detail = "Compared with the previous month."
        trend_tone = "#A34A3B"
        trend_background = "#FFF4F1"
    elif trend["direction"] == "decreasing":
        trend_label = f"Spending decreased by {abs(change):.2f}%"
        trend_detail = "Compared with the previous month."
        trend_tone = "#08785C"
        trend_background = "#EAF6F0"
    else:
        trend_label = "Spending was unchanged compared with last month."
        trend_detail = "Your total spending matched the previous month."
        trend_tone = "#08785C"
        trend_background = "#EAF6F0"

    return {
        "user_name": user.username or "there",
        "report_title": _report_title_label(first, last),
        "period_label": _date_range_label(first, last),
        "analysis": analysis,
        "category_rows": category_rows,
        "trend_label": trend_label,
        "trend_detail": trend_detail,
        "trend_tone": trend_tone,
        "trend_background": trend_background,
        "top_category": analysis["top_category"] or "None",
    }


def _report_email_body_from_analysis(user, first, last, analysis):
    categories = "\n".join(
        f"- {row['category']}: {row['total']}"
        for row in analysis["category_totals"]
    ) or "- No expenses"
    change = analysis["trend"]["percentage_change"]
    trend = analysis["trend"]["direction"]
    if change is not None:
        trend = f"{trend} ({abs(change):.2f}% change)"
    else:
        trend = "no previous spending baseline available"

    return (
        f"Hello {user.username or 'there'},\n\n"
        f"Your Budget Tracker report for {_date_range_label(first, last)}\n\n"
        f"Total spending: {analysis['total_spending']}\n"
        f"Expense count: {analysis['expense_count']}\n"
        f"Average expense: {analysis['average_spending']}\n"
        f"Minimum expense: {analysis['min_spending']}\n"
        f"Maximum expense: {analysis['max_spending']}\n"
        f"Top category: {analysis['top_category'] or 'None'}\n"
        f"Trend compared with the previous month: {trend}\n\n"
        f"Category totals:\n{categories}\n\n"
        "-- Budget Tracker"
    )


def report_email_body(user, report):
    first, last, analysis = _report_analysis(user, report)
    return _report_email_body_from_analysis(user, first, last, analysis)


def report_email_html(user, report, first=None, last=None, analysis=None):
    if first is None or last is None or analysis is None:
        first, last, analysis = _report_analysis(user, report)
    return render_to_string(
        "api/emails/monthly_report.html",
        _report_context(user, report, first, last, analysis),
    )


def send_monthly_report_email(user, report):
    first, last, analysis = _report_analysis(user, report)
    message = EmailMultiAlternatives(
        f"Budget Report — {_report_title_label(first, last)}",
        _report_email_body_from_analysis(user, first, last, analysis),
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
    )
    message.attach_alternative(
        report_email_html(
            user,
            report,
            first=first,
            last=last,
            analysis=analysis,
        ),
        "text/html",
    )
    message.send(fail_silently=False)
