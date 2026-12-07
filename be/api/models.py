from django.conf import settings
from django.db import models
from django.db.models import Q
from django.db.models.functions import Lower
from decimal import Decimal
from django.conf import settings
from django.db import models
from django.utils import timezone


class Challenge(models.Model):
    class ChallengeType(models.TextChoices):
        BUDGET_CAP = "Budget_Cap", "Budget Cap"
        ZERO_SPEND = "Zero_Spend", "Zero Spend"

    organiser = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="organised_challenges",
    )
    title = models.CharField(max_length=150)
    description = models.TextField(blank=True, default="")
    challenge_type = models.CharField(max_length=20, choices=ChallengeType.choices)
    start_date = models.DateField()
    end_date = models.DateField()
    created_date = models.DateField(auto_now_add=True)
    max_budget = models.IntegerField(null=True, blank=True)
    max_strikes = models.IntegerField(default=2)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["-created_date", "-id"]

    def __str__(self):
        return self.title

    @property
    def has_started(self):
        return timezone.localdate() >= self.start_date


class ChallengeCategory(models.Model):
    challenge = models.ForeignKey(
        Challenge,
        on_delete=models.CASCADE,
        related_name="challenge_categories",
    )
    category = models.ForeignKey(
        "Category",
        on_delete=models.CASCADE,
        related_name="challenge_links",
    )

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=["challenge", "category"], name="unique_challenge_category"),
        ]

    def __str__(self):
        return f"{self.challenge.title} -> {self.category.name}"


class ChallengeParticipant(models.Model):
    class Status(models.TextChoices):
        ACTIVE = "Active", "Active"
        FAILED = "Failed", "Failed"
        COMPLETED = "Completed", "Completed"

    challenge = models.ForeignKey(
        Challenge,
        on_delete=models.CASCADE,
        related_name="participants",
    )
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="challenge_participations",
    )
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.ACTIVE)
    strike_count = models.IntegerField(default=0)
    current_spent = models.FloatField(default=0.0)
    joined_date = models.DateField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(fields=["challenge", "user"], name="unique_challenge_participant"),
        ]
        ordering = ["-joined_date", "id"]

    def __str__(self):
        return f"{self.user} in {self.challenge} ({self.status})"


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
    class Source(models.TextChoices):
        MANUAL = "manual", "Manual"
        RECEIPT = "receipt", "Receipt"
        RECURRING = "recurring", "Recurring"

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="expenses",
    )
    merchant = models.CharField(max_length=255)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=3, default="EUR")
    date = models.DateField()
    category = models.CharField(max_length=100, blank=True, default="")
    recurring = models.BooleanField(default=False)
    source = models.CharField(
        max_length=20,
        choices=Source.choices,
        default=Source.MANUAL,
    )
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
    product_name = models.CharField(max_length=255)
    quantity = models.DecimalField(
        max_digits=12,
        decimal_places=3,
        default=1,
    )
    unit_price = models.DecimalField(
        max_digits=12,
        decimal_places=4,
        null=True,
        blank=True,
    )
    total_price = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        null=True,
        blank=True,
    )
    category = models.CharField(max_length=100, blank=True, default="")

    # Retained to preserve historical information from the old schema.
    # New receipt items should use quantity/unit_price instead.
    detail = models.CharField(max_length=255, blank=True, default="")
    is_summary = models.BooleanField(default=False)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["id"]

    def __str__(self):
        return f"{self.product_name} - {self.total_price}"


class Receipt(models.Model):
    class Status(models.TextChoices):
        UPLOADED = "uploaded", "Uploaded"
        PROCESSED = "processed", "Processed"
        FAILED = "failed", "Failed"
        SAVED = "saved", "Saved"

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="receipts",
    )
    expense = models.OneToOneField(
        Expense,
        on_delete=models.CASCADE,
        null=True,
        blank=True,
        related_name="receipt",
    )
    image = models.ImageField(upload_to="receipts/%Y/%m/")
    ocr_text = models.TextField(blank=True, default="")
    extracted_data = models.JSONField(default=dict, blank=True)
    status = models.CharField(
        max_length=20,
        choices=Status.choices,
        default=Status.UPLOADED,
    )
    processing_error = models.CharField(
        max_length=500,
        blank=True,
        default="",
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"Receipt {self.pk} ({self.status})"


class RecurringExpense(models.Model):
    class Frequency(models.TextChoices):
        WEEKLY = "weekly", "Weekly"
        MONTHLY = "monthly", "Monthly"
        YEARLY = "yearly", "Yearly"

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="recurring_expenses",
    )
    name = models.CharField(max_length=255)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=3, default="EUR")
    category = models.CharField(max_length=100, blank=True, default="")
    start_date = models.DateField()
    frequency = models.CharField(
        max_length=20,
        choices=Frequency.choices,
    )
    next_due_date = models.DateField()
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["next_due_date", "name"]

    def __str__(self):
        return f"{self.name} ({self.frequency})"


class RecurringExpenseOccurrence(models.Model):
    recurring_expense = models.ForeignKey(
        RecurringExpense,
        on_delete=models.CASCADE,
        related_name="occurrences",
    )
    expense = models.OneToOneField(
        Expense,
        on_delete=models.CASCADE,
        related_name="recurring_occurrence",
    )
    due_date = models.DateField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["recurring_expense", "due_date"],
                name="unique_recurring_expense_occurrence",
            ),
        ]
        ordering = ["-due_date"]

    def __str__(self):
        return f"{self.recurring_expense.name} - {self.due_date}"


class Category(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="categories",
    )
    name = models.CharField(max_length=100)
    icon = models.CharField(max_length=40)
    isDefault = models.BooleanField(default=False)
    createdAt = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                Lower("name"),
                "user",
                name="unique_category_name_per_user",
            ),
            models.UniqueConstraint(
                fields=["user"],
                condition=Q(isDefault=True),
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
                fields=["user", "year", "month"],
                name="unique_monthly_report_per_user",
            ),
        ]

    def __str__(self):
        return f"{self.month}/{self.year}"
