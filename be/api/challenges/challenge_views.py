from django.db import transaction
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import permissions, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from .challenge_serializers import ChallengeSerializer, LeaderboardEntrySerializer
from .challenge_service import calculate_score, refresh_progress
from ..models import Category, Challenge, ChallengeCategory, ChallengeParticipant


def _is_organiser(user) -> bool:
    return user.is_authenticated and user.is_organiser


class IsChallengeOrganiser(permissions.BasePermission):
    message = "Only the organiser who owns this challenge can modify or delete it."

    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return _is_organiser(request.user) and obj.organiser_id == request.user.id


class ChallengeViewSet(viewsets.ModelViewSet):
    serializer_class = ChallengeSerializer
    permission_classes = [permissions.IsAuthenticated, IsChallengeOrganiser]
    http_method_names = ["get", "post", "patch", "delete", "head", "options"]

    def get_queryset(self):
        qs = (
            Challenge.objects.select_related("organiser")
            .prefetch_related("participants", "challenge_categories__category")
        )
        filter_param = self.request.query_params.get("status")
        today = timezone.localdate()

        if filter_param == "upcoming":
            qs = qs.filter(start_date__gt=today, is_active=True)
        elif filter_param == "active":
            qs = qs.filter(start_date__lte=today, end_date__gte=today, is_active=True)
        elif filter_param == "past":
            qs = qs.filter(end_date__lt=today)
        return qs

    def perform_create(self, serializer):
        if not _is_organiser(self.request.user):
            raise PermissionDenied("Only users with the Challenge Organiser role can create challenges.")
        serializer.save(organiser=self.request.user)

    @action(detail=True, methods=["get"], url_path="leaderboard")
    def leaderboard(self, request, pk=None):
        challenge = self.get_object()
        participants = list(challenge.participants.select_related("user"))
        for participant in participants:
            refresh_progress(participant, challenge)
            participant.score = calculate_score(participant, challenge)

        participants.sort(key=lambda p: (-p.score, p.strike_count, p.joined_date, p.id))
        for idx, participant in enumerate(participants, start=1):
            participant.rank = idx

        serializer = LeaderboardEntrySerializer(participants, many=True)
        return Response({
            "challenge_id": challenge.id,
            "title": challenge.title,
            "leaderboard": serializer.data,
        })

    @action(detail=True, methods=["get"], url_path="participants")
    def participants(self, request, pk=None):
        challenge = self.get_object()
        if not _is_organiser(request.user) or challenge.organiser_id != request.user.id:
            return Response(
                {"detail": "Only the challenge organiser can view participants."},
                status=status.HTTP_403_FORBIDDEN,
            )

        participants = list(challenge.participants.select_related("user").order_by("joined_date", "id"))
        for participant in participants:
            refresh_progress(participant, challenge)
        data = [
            {
                "id": p.id,
                "user_id": p.user_id,
                "username": p.user.username,
                "email": p.user.email,
                "status": p.status,
                "strike_count": p.strike_count,
                "score": calculate_score(p, challenge),
                "joined_date": p.joined_date,
            }
            for p in participants
        ]
        return Response({"participants": data})

    @action(
        detail=True,
        methods=["delete", "post"],
        url_path=r"participants/(?P<identifier>[^/]+)",
    )
    def remove_participant(self, request, pk=None, identifier=None):
        challenge = self.get_object()
        if not _is_organiser(request.user) or challenge.organiser_id != request.user.id:
            return Response(
                {"detail": "Only the challenge organiser can remove participants."},
                status=status.HTTP_403_FORBIDDEN,
            )

        qs = ChallengeParticipant.objects.filter(challenge=challenge)
        if identifier and identifier.isdigit():
            participant = qs.filter(user_id=int(identifier)).first()
        else:
            participant = (
                    qs.filter(user__email__iexact=identifier).first()
                    or qs.filter(user__username__iexact=identifier).first()
            )

        if not participant:
            return Response(
                {"detail": "Participant not found in this challenge."},
                status=status.HTTP_404_NOT_FOUND,
            )

        removed_user_id = participant.user_id
        participant.delete()
        return Response(
            {"detail": "Participant removed.", "user_id": removed_user_id},
            status=status.HTTP_200_OK,
        )


class ChallengeJoinView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request, pk):
        challenge = get_object_or_404(Challenge, pk=pk, is_active=True)
        if timezone.localdate() > challenge.end_date:
            return Response({"detail": "This challenge has already ended."}, status=status.HTTP_400_BAD_REQUEST)

        raw_ids = request.data.get("tracked_category_ids")
        if raw_ids is None and request.data.get("category_id") is not None:
            raw_ids = [request.data.get("category_id")]

        raw_names = request.data.get("tracked_category_names")
        if raw_names is None and request.data.get("category"):
            raw_names = [request.data.get("category")]

        categories_to_link = []
        if isinstance(raw_ids, list) and raw_ids:
            categories_to_link = list(Category.objects.filter(user=request.user, id__in=raw_ids))
        elif isinstance(raw_names, list) and raw_names:
            lowered = {str(n).strip().lower() for n in raw_names if str(n).strip()}
            if lowered:
                categories_to_link = [
                    cat
                    for cat in Category.objects.filter(user=request.user)
                    if cat.name.strip().lower() in lowered
                ]

        participant, created = ChallengeParticipant.objects.get_or_create(
            challenge=challenge,
            user=request.user,
        )
        if not created:
            return Response({"detail": "You have already joined this challenge."}, status=status.HTTP_409_CONFLICT)

        ChallengeCategory.objects.filter(challenge=challenge, category__user=request.user).exclude(
            category__in=categories_to_link,
        ).delete()
        for cat in categories_to_link:
            ChallengeCategory.objects.get_or_create(challenge=challenge, category=cat)

        return Response(
            {
                "detail": "Joined challenge.",
                "participant_id": participant.id,
                "status": participant.status,
                "linked_category_ids": [cat.id for cat in categories_to_link],
            },
            status=status.HTTP_201_CREATED,
        )


class ChallengeWithdrawView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk):
        challenge = get_object_or_404(Challenge, pk=pk)
        participant = get_object_or_404(ChallengeParticipant, challenge=challenge, user=request.user)
        participant.delete()
        return Response({"detail": "Withdrawn from challenge."}, status=status.HTTP_200_OK)
