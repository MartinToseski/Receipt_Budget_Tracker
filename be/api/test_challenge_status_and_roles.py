from datetime import timedelta

from django.contrib.auth import get_user_model
from django.contrib.auth.models import Group
from django.test import override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from accounts.models import AccountAccess, UserRole
from .models import Category, Challenge, ChallengeCategory, ChallengeParticipant


class ChallengeStatusAndRoleTests(APITestCase):
    def setUp(self):
        users = get_user_model().objects
        self.organiser = users.create_user(username="owner", role=UserRole.CHALLENGE_ORGANISER)
        self.member = users.create_user(username="member")
        self.client.force_authenticate(self.member)

    def test_list_filters_and_details_report_the_same_status(self):
        today = timezone.localdate()
        statuses = {
            "Active": (today, today, True),
            "Upcoming": (today + timedelta(days=1), today + timedelta(days=2), True),
            "Finished": (today - timedelta(days=2), today - timedelta(days=1), True),
            "Inactive": (today, today, False),
        }
        for label, (start, end, is_active) in statuses.items():
            Challenge.objects.create(
                organiser=self.organiser, title=label, start_date=start, end_date=end,
                challenge_type=Challenge.ChallengeType.ZERO_SPEND, is_active=is_active,
            )

        response = self.client.get(reverse("challenge-list"))
        self.assertEqual({row["title"]: row["status"] for row in response.data}, {s: s for s in statuses})
        for row in response.data:
            with self.subTest(status=row["status"]):
                detail = self.client.get(reverse("challenge-detail", args=[row["id"]]))
                self.assertEqual(detail.data["status"], row["status"])

        for parameter, label in (("active", "Active"), ("upcoming", "Upcoming"), ("past", "Finished")):
            with self.subTest(filter=parameter):
                filtered = self.client.get(reverse("challenge-list"), {"status": parameter})
                self.assertEqual([row["status"] for row in filtered.data], [label])

    def test_challenge_permissions_use_the_explicit_user_role(self):
        access = AccountAccess.objects.create(user=self.member)
        access.groups.add(Group.objects.create(name="Organiser"))
        challenge = {
            "title": "No spend", "challenge_type": Challenge.ChallengeType.ZERO_SPEND,
            "start_date": str(timezone.localdate()), "end_date": str(timezone.localdate()),
        }
        url = reverse("challenge-list")
        self.assertEqual(self.client.post(url, challenge, format="json").status_code, 403)

        self.client.force_authenticate(self.organiser)
        response = self.client.post(url, challenge, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        detail = reverse("challenge-detail", args=[response.data["id"]])
        self.assertEqual(self.client.patch(detail, {"description": "Updated"}, format="json").status_code, 200)
        self.client.force_authenticate(self.member)
        self.assertEqual(self.client.delete(detail).status_code, 403)

    def test_guest_must_authenticate_to_browse_challenges(self):
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.get(reverse("challenge-list")).status_code, 401)

    def test_new_participants_start_at_one_hundred_points(self):
        today = timezone.localdate()
        for start in (today, today + timedelta(days=2)):
            for kind in (Challenge.ChallengeType.BUDGET_CAP, Challenge.ChallengeType.ZERO_SPEND):
                with self.subTest(start=start, kind=kind):
                    challenge = Challenge.objects.create(
                        organiser=self.organiser, title=kind.label, start_date=start,
                        end_date=start + timedelta(days=5), challenge_type=kind, max_budget=50,
                    )
                    self.assertEqual(self.client.post(reverse("challenge-join", args=[challenge.pk]), {}).status_code, 201)
                    response = self.client.get(reverse("challenge-leaderboard", args=[challenge.pk]))
                    self.assertEqual(response.data["leaderboard"][0]["score"], "100.00")

    @override_settings(CATEGORISATION_RUN_INLINE=True)
    def test_receipt_spending_reduces_the_score_once_for_each_tracked_challenge(self):
        today = timezone.localdate()
        category = Category.objects.get(user=self.member, name="Groceries")
        challenges = []
        for kind in (Challenge.ChallengeType.BUDGET_CAP, Challenge.ChallengeType.ZERO_SPEND):
            challenge = Challenge.objects.create(
                organiser=self.organiser, title=kind.label, start_date=today - timedelta(days=3),
                end_date=today + timedelta(days=4), challenge_type=kind, max_budget=50,
            )
            ChallengeCategory.objects.create(challenge=challenge, category=category)
            ChallengeParticipant.objects.create(challenge=challenge, user=self.member)
            challenges.append(challenge)

        receipts = []
        for price, expected_spend, expected_results in (
            ("20.00", 20, (("60.00", 0), ("50.00", 1))),
            ("40.00", 60, (("0.00", 1), ("0.00", 2))),
        ):
            with self.captureOnCommitCallbacks(execute=True):
                receipt = self.client.post(reverse("receipt-expense-create"), {
                    "merchant": "Market", "date": str(today), "category": category.name,
                    "items": [{"product_name": "Groceries", "total_price": price}],
                }, format="json")
            self.assertEqual(receipt.status_code, 201, receipt.data)
            receipts.append(receipt.data["id"])

            for challenge, (score, strikes) in zip(challenges, expected_results):
                with self.subTest(kind=challenge.challenge_type, price=price):
                    participant = challenge.participants.get()
                    self.assertEqual((participant.current_spent, participant.strike_count), (expected_spend, strikes))
                    leaderboard = reverse("challenge-leaderboard", args=[challenge.pk])
                    for _ in range(2):
                        result = self.client.get(leaderboard).data["leaderboard"][0]
                        self.assertEqual((result["score"], result["strike_count"]), (score, strikes))

        for expense_id in receipts:
            self.assertEqual(self.client.delete(reverse("expense-detail", args=[expense_id])).status_code, 204)
        for challenge in challenges:
            result = self.client.get(reverse("challenge-leaderboard", args=[challenge.pk])).data["leaderboard"][0]
            self.assertEqual((result["score"], result["strike_count"]), ("100.00", 0))
