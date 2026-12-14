from decimal import Decimal
from django.db import transaction

from ..models import Challenge, ChallengeParticipant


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

    expense = Expense.objects.filter(pk=expense_id).first()
    if expense is None or expense.amount <= 0:
        return

    participations = (
        ChallengeParticipant.objects.select_for_update()
        .select_related("challenge")
        .prefetch_related("challenge__challenge_categories__category")
        .filter(
            user_id=expense.user_id,
            status=ChallengeParticipant.Status.ACTIVE,
            challenge__is_active=True,
            challenge__start_date__lte=expense.date,
            challenge__end_date__gte=expense.date,
        )
    )

    for participant in participations:
        challenge = participant.challenge
        if not any(
            link.category_id == expense.category_id and link.category.user_id == participant.user_id
            for link in challenge.challenge_categories.all()
        ):
            continue

        updated_spent = Decimal(str(participant.current_spent)) + expense.amount
        participant.current_spent = float(updated_spent)

        if challenge.challenge_type == Challenge.ChallengeType.ZERO_SPEND:
            participant.strike_count += 1
        elif challenge.challenge_type == Challenge.ChallengeType.BUDGET_CAP and challenge.max_budget is not None:
            if updated_spent > Decimal(str(challenge.max_budget)):
                participant.strike_count += 1

        if participant.strike_count > challenge.max_strikes:
            participant.status = ChallengeParticipant.Status.FAILED

        participant.save(update_fields=["current_spent", "strike_count", "status"])
