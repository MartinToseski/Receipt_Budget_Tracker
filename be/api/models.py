
from django.conf import settings
from django.db import models
from django.db.models.functions import Lower


class EmailVerification(models.Model):
    """The current email verification challenge for a newly registered user."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="email_verification",
    )
    code_hash = models.CharField(max_length=128)
    expires_at = models.DateTimeField()
    last_sent_at = models.DateTimeField()
    verified_at = models.DateTimeField(null=True, blank=True)

    def __str__(self):
        return f"Email verification for {self.user.email}"


class PasswordResetCode(models.Model):
    """The current single-use password reset challenge for a user."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="password_reset_code",
    )
    code_hash = models.CharField(max_length=128)
    created_at = models.DateTimeField(auto_now_add=True)
    expires_at = models.DateTimeField()
    last_sent_at = models.DateTimeField()
    used_at = models.DateTimeField(null=True, blank=True)

    def __str__(self):
        return f"Password reset code for {self.user.email}"


class MonthlyReportEmailSchedule(models.Model):
    """Per-user schedule for sending the previous completed month's report."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="monthly_report_email_schedule",
    )
    enabled = models.BooleanField(default=False)
    day_of_month = models.PositiveSmallIntegerField(default=1)
    send_time = models.TimeField(default="09:00:00")
    timezone = models.CharField(max_length=64, default=settings.TIME_ZONE)
    last_sent_at = models.DateTimeField(null=True, blank=True)
    last_sent_year = models.PositiveSmallIntegerField(null=True, blank=True)
    last_sent_month = models.PositiveSmallIntegerField(null=True, blank=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        constraints = [
            models.CheckConstraint(
                condition=models.Q(day_of_month__gte=1, day_of_month__lte=31),
                name="monthly_schedule_day_between_1_and_31",
            ),
        ]

    def __str__(self):
        return f"Monthly report schedule for {self.user.email}"


class Expense(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="expenses",
    )

    merchant = models.CharField(max_length=255)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    date = models.DateField()
    category = models.CharField(
        max_length=100,
        blank=True,
        default="",
    )
    recurring = models.BooleanField(default=False)

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-date", "-created_at"]

    def __str__(self):
        return f"{self.merchant} - {self.amount}"


class ExpenseItem(models.Model):
    expense = models.ForeignKey(
        Expense,
        on_delete=models.CASCADE,
        related_name="items",
    )

    name = models.CharField(max_length=255)
    detail = models.CharField(max_length=255, blank=True, default="")
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    category = models.CharField(
        max_length=100,
        blank=True,
        default="",
    )
    is_summary = models.BooleanField(default=False)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return f"{self.name} - {self.amount}"


class Category(models.Model):
    """«entity» Category (robustness diagrams UC1–UC6). Fields follow the team's DB schema."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="categories",
    )
    name = models.CharField(max_length=100)
    icon = models.CharField(max_length=40)
    is_default = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(Lower("name"), "user", name="unique_category_name_per_user"),
            models.UniqueConstraint(
                fields=["user"],
                condition=models.Q(is_default=True),
                name="one_default_category_per_user",
            ),
        ]
        ordering = ["name"]

    def __str__(self):
        return self.name

class Visualisation(models.Model):
    CHART_TYPES = [
        ("donut", "Donut"),
        ("bar", "Bar"),
        ("line", "Line"),
    ]

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="visualisations",
    )

    name = models.CharField(max_length=100)

    chart_type = models.CharField(
        max_length=20,
        choices=CHART_TYPES,
        default="donut",
    )

    date_from = models.DateField()
    date_to = models.DateField()

    categories = models.JSONField(
        default=list,
        blank=True,
    )

    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return self.name


class SpendingAnalysis(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="spending_analyses",
    )

    period_start = models.DateField()
    period_end = models.DateField()

    total_spending = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        default=0,
    )

    average_spending = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        default=0,
    )

    min_spending = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        default=0,
    )

    max_spending = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        default=0,
    )

    top_category = models.CharField(
        max_length=100,
        blank=True,
        default="",
    )

    spending_trend = models.CharField(
        max_length=50,
        blank=True,
        default="",
    )

    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return f"{self.period_start} - {self.period_end}"


class MonthlyReport(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="monthly_reports",
    )

    month = models.PositiveSmallIntegerField()
    year = models.PositiveSmallIntegerField()

    recommendation_summary = models.TextField(
        blank=True,
        default="",
    )

    generated_at = models.DateTimeField(auto_now_add=True)

    email_sent = models.BooleanField(default=False)

    sent_at = models.DateTimeField(
        null=True,
        blank=True,
    )

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["user", "year", "month"], name="unique_monthly_report_per_user",
            ),
        ]

    def __str__(self):
        return f"{self.month}/{self.year}"
