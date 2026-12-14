from decimal import Decimal
from django.db import transaction
from django.utils import timezone

from ..models import Challenge, ChallengeParticipant, Expense


def calculate_score(participant, challenge):
    """Computes a 0-100 compliance percentage dynamically without adding extra DB columns."""
    current_spent = Decimal(str(participant.current_spent))
    if challenge.challenge_type == Challenge.ChallengeType.BUDGET_CAP and challenge.max_budget:
        cap = Decimal(str(challenge.max_budget))
        if cap <= 0:
            return Decimal("0.00")
        ratio = Decimal(str((cap - current_spent) / cap))
        return max(Decimal("0.00"), min(Decimal("100.00"), ratio * Decimal("100.00"))).quantize(Decimal("0.01"))

    if challenge.max_strikes <= 0:
        return Decimal("0.00") if participant.strike_count > 0 else Decimal("100.00")
    ratio = Decimal(str((challenge.max_strikes - participant.strike_count) / challenge.max_strikes))
    return max(Decimal("0.00"), min(Decimal("100.00"), ratio * Decimal("100.00"))).quantize(Decimal("0.01"))


def refresh_progress(participant, challenge):
    """Recalculate from recorded expenses so the same expense is counted only once."""
    if not challenge.is_active or participant.status == ChallengeParticipant.Status.COMPLETED:
        return

    tracked_categories = [
        link.category_id for link in challenge.challenge_categories.all()
        if link.category.user_id == participant.user_id
    ]
    amounts = Expense.objects.filter(
        user_id=participant.user_id,
        category_id__in=tracked_categories,
        date__range=(max(challenge.start_date, participant.joined_date), min(challenge.end_date, timezone.localdate())),
        amount__gt=0,
    ).order_by("date", "id").values_list("amount", flat=True)
    spent = Decimal("0.00")
    strikes = 0
    for amount in amounts:
        spent += amount
        if challenge.challenge_type == Challenge.ChallengeType.ZERO_SPEND or (
            challenge.max_budget is not None and spent > challenge.max_budget
        ):
            strikes += 1

    participant.current_spent = float(spent)
    participant.strike_count = strikes
    participant.status = (
        ChallengeParticipant.Status.FAILED if strikes > challenge.max_strikes else ChallengeParticipant.Status.ACTIVE
    )


@transaction.atomic
def evaluate_expense_for_challenges(expense_id):
    expense = Expense.objects.filter(pk=expense_id).first()
    if expense is None:
        return

    participations = (
        ChallengeParticipant.objects.select_for_update()
        .select_related("challenge")
        .prefetch_related("challenge__challenge_categories__category")
        .filter(
            user_id=expense.user_id,
            status__in=(ChallengeParticipant.Status.ACTIVE, ChallengeParticipant.Status.FAILED),
            challenge__is_active=True,
            challenge__start_date__lte=expense.date,
            challenge__end_date__gte=expense.date,
        )
    )

    for participant in participations:
        refresh_progress(participant, participant.challenge)
        participant.save(update_fields=["current_spent", "strike_count", "status"])
