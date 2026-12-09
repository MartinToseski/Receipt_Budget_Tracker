import secrets
from calendar import monthrange
from datetime import date, timedelta

from django.conf import settings
from django.contrib.auth.hashers import check_password, make_password
from django.core.mail import send_mail
from django.utils import timezone

from .models import EmailVerification


VERIFICATION_CODE_TTL = timedelta(minutes=10)
VERIFICATION_RESEND_COOLDOWN = timedelta(seconds=60)


def is_email_verified(user):
    """Users created before email verification was introduced remain compatible."""
    verification = EmailVerification.objects.filter(user=user).first()
    return verification is None or verification.verified_at is not None


def issue_verification_code(user):
    code = f"{secrets.randbelow(1_000_000):06d}"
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
    send_mail(
        "Verify your Budget Tracker email",
        (
            f"Your Budget Tracker verification code is {code}.\n\n"
            "It expires in 10 minutes. If you did not create this account, "
            "you can ignore this email."
        ),
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
        fail_silently=False,
    )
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
    user.is_active = True
    user.save(update_fields=["is_active"])
    return True, "Email verified successfully."


def previous_month(year, month):
    return (year - 1, 12) if month == 1 else (year, month - 1)


def report_email_body(user, report):
    from .insights import calculate_spending

    first = date(report.year, report.month, 1)
    last = first.replace(day=monthrange(report.year, report.month)[1])
    previous_end = first - timedelta(days=1)
    analysis = calculate_spending(
        user,
        first,
        last,
        previous_end.replace(day=1),
        previous_end,
    )
    categories = "\n".join(
        f"- {row['category']}: {row['total']}"
        for row in analysis["category_totals"]
    ) or "- No expenses"
    change = analysis["trend"]["percentage_change"]
    trend = analysis["trend"]["direction"]
    if change is not None:
        trend = f"{trend} ({abs(change):.2f}% change)"

    return (
        f"Hello {user.first_name or 'there'},\n\n"
        f"Your Budget Tracker report for {first.strftime('%B %Y')}\n\n"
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


def send_monthly_report_email(user, report):
    send_mail(
        f"Your Budget Tracker report for {report.month:02d}/{report.year}",
        report_email_body(user, report),
        settings.DEFAULT_FROM_EMAIL,
        [user.email],
        fail_silently=False,
    )


def due_schedule_for_now(schedule, local_now):
    last_day = monthrange(local_now.year, local_now.month)[1]
    scheduled_day = min(schedule.day_of_month, last_day)
    return (
        schedule.enabled
        and local_now.day == scheduled_day
        and (local_now.hour, local_now.minute)
        >= (schedule.send_time.hour, schedule.send_time.minute)
    )
