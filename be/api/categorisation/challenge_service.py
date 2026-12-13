from decimal import Decimal
from django.db import transaction

from ..models import Challenge, ChallengeParticipant


def _tracked_names_for_challenge(challenge):
    return {
        link.category.name.strip().casefold()
        for link in challenge.challenge_categories.all()
        if link.category and link.category.name
    }


def _matching_amount_for_expense(expense, tracked_names):
    matched_items = [
        item.amount
        for item in expense.items.all()
        if not item.is_summary and item.category and item.category.strip().casefold() in tracked_names
    ]
    if matched_items:
        return sum(matched_items, Decimal("0.00"))
    if expense.category and expense.category.strip().casefold() in tracked_names:
        return expense.amount
    return Decimal("0.00")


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


@transaction.atomic
def evaluate_expense_for_challenges(expense_id):
    from ..models import Expense

    expense = Expense.objects.filter(pk=expense_id).select_related("user").prefetch_related("items").first()
    if expense is None:
        return

    participations = (
        ChallengeParticipant.objects.select_for_update()
        .select_related("challenge")
        .prefetch_related("challenge__challenge_categories__category")
        .filter(
            user=expense.user,
            status=ChallengeParticipant.Status.ACTIVE,
            challenge__is_active=True,
            challenge__start_date__lte=expense.date,
            challenge__end_date__gte=expense.date,
        )
    )

    for participant in participations:
        challenge = participant.challenge
        tracked_names = _tracked_names_for_challenge(challenge)
        if not tracked_names:
            continue

        matched_amount = _matching_amount_for_expense(expense, tracked_names)
        if matched_amount <= Decimal("0.00"):
            continue

        updated_spent = Decimal(str(participant.current_spent)) + matched_amount
        participant.current_spent = float(updated_spent)

        if challenge.challenge_type == Challenge.ChallengeType.ZERO_SPEND:
            participant.strike_count += 1
        elif challenge.challenge_type == Challenge.ChallengeType.BUDGET_CAP and challenge.max_budget is not None:
            if updated_spent > Decimal(str(challenge.max_budget)):
                participant.strike_count += 1

        if participant.strike_count > challenge.max_strikes or (
            challenge.challenge_type == Challenge.ChallengeType.BUDGET_CAP
            and challenge.max_budget is not None
            and updated_spent > Decimal(str(challenge.max_budget))
        ):
            participant.status = ChallengeParticipant.Status.FAILED

        participant.save(update_fields=["current_spent", "strike_count", "status"])