from django.db import transaction
from rest_framework import serializers

from ..models import Category, Challenge, ChallengeCategory, ChallengeParticipant


class ChallengeSerializer(serializers.ModelSerializer):
    organiser_username = serializers.CharField(source="organiser.username", read_only=True)
    participant_count = serializers.IntegerField(source="participants.count", read_only=True)
    is_joined = serializers.SerializerMethodField()
    is_organiser = serializers.SerializerMethodField()
    category_ids = serializers.ListField(
        child=serializers.IntegerField(),
        write_only=True,
        required=False,
    )
    tracked_categories = serializers.SerializerMethodField(read_only=True)

    class Meta:
        model = Challenge
        fields = [
            "id",
            "organiser",
            "organiser_username",
            "is_organiser",
            "title",
            "description",
            "challenge_type",
            "start_date",
            "end_date",
            "created_date",
            "max_budget",
            "max_strikes",
            "is_active",
            "category_ids",
            "tracked_categories",
            "participant_count",
            "is_joined",
        ]
        read_only_fields = ["id", "organiser", "is_organiser", "created_date"]

    def get_is_organiser(self, obj):
        request = self.context.get("request")
        if not request or not request.user or not request.user.is_authenticated:
            return False
        return obj.organiser_id == request.user.id

    def get_is_joined(self, obj):
        request = self.context.get("request")
        if not request or not request.user.is_authenticated:
            return False
        return obj.participants.filter(user=request.user).exists()

    def get_tracked_categories(self, obj):
        return [
            {"id": link.category.id, "name": link.category.name}
            for link in obj.challenge_categories.select_related("category").all()
        ]

    def validate(self, attrs):
        start_date = attrs.get("start_date", getattr(self.instance, "start_date", None))
        end_date = attrs.get("end_date", getattr(self.instance, "end_date", None))
        challenge_type = attrs.get("challenge_type", getattr(self.instance, "challenge_type", None))
        max_budget = attrs.get("max_budget", getattr(self.instance, "max_budget", None))

        if start_date and end_date and end_date < start_date:
            raise serializers.ValidationError({"end_date": "End date must be on or after start date."})

        if challenge_type == Challenge.ChallengeType.BUDGET_CAP and (max_budget is None or max_budget <= 0):
            raise serializers.ValidationError({"max_budget": "Max budget must be greater than 0 for Budget_Cap challenges."})

        if self.instance and self.instance.has_started:
            restricted_fields = {"challenge_type", "start_date", "end_date", "max_budget", "max_strikes", "category_ids"}
            if any(field in attrs for field in restricted_fields):
                raise serializers.ValidationError("Challenge rules cannot be modified once the challenge has started.")

        return attrs

    def get_is_organiser(self, obj):
        request = self.context.get("request")
        if not request or not request.user or not request.user.is_authenticated:
            return False
        return obj.organiser_id == request.user.id

    def _sync_categories(self, challenge, category_ids):
        if category_ids is None:
            return
        ChallengeCategory.objects.filter(challenge=challenge).delete()
        valid_categories = Category.objects.filter(pk__in=category_ids)
        ChallengeCategory.objects.bulk_create(
            [ChallengeCategory(challenge=challenge, category=cat) for cat in valid_categories],
            ignore_conflicts=True,
        )

    @transaction.atomic
    def create(self, validated_data):
        category_ids = validated_data.pop("category_ids", None)
        challenge = super().create(validated_data)
        self._sync_categories(challenge, category_ids)
        return challenge

    @transaction.atomic
    def update(self, instance, validated_data):
        category_ids = validated_data.pop("category_ids", None)
        challenge = super().update(instance, validated_data)
        self._sync_categories(challenge, category_ids)
        return challenge


class LeaderboardEntrySerializer(serializers.ModelSerializer):
    rank = serializers.IntegerField(read_only=True)
    username = serializers.CharField(source="user.username", read_only=True)
    score = serializers.DecimalField(max_digits=6, decimal_places=2, read_only=True)

    class Meta:
        model = ChallengeParticipant
        fields = ["rank", "username", "score", "strike_count", "status"]

