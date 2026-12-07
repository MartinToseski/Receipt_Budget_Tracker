from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import permissions, status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.views import APIView

from .challenge_serializers import ChallengeSerializer, LeaderboardEntrySerializer
from .challenge_service import calculate_score
from ..models import Challenge, ChallengeParticipant


class IsChallengeOrganiser(permissions.BasePermission):
    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        return obj.organiser_id == request.user.id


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
        serializer.save(organiser=self.request.user)

    @action(detail=True, methods=["get"], url_path="leaderboard")
    def leaderboard(self, request, pk=None):
        challenge = self.get_object()
        participants = list(challenge.participants.select_related("user"))
        for participant in participants:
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


class ChallengeJoinView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        challenge = get_object_or_404(Challenge, pk=pk, is_active=True)
        if timezone.localdate() > challenge.end_date:
            return Response({"detail": "This challenge has already ended."}, status=status.HTTP_400_BAD_REQUEST)

        participant, created = ChallengeParticipant.objects.get_or_create(
            challenge=challenge,
            user=request.user,
        )
        if not created:
            return Response({"detail": "You have already joined this challenge."}, status=status.HTTP_409_CONFLICT)

        return Response(
            {"detail": "Joined challenge.", "participant_id": participant.id, "status": participant.status},
            status=status.HTTP_201_CREATED,
        )


class ChallengeWithdrawView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, pk):
        challenge = get_object_or_404(Challenge, pk=pk)
        participant = get_object_or_404(ChallengeParticipant, challenge=challenge, user=request.user)
        participant.delete()
        return Response({"detail": "Withdrawn from challenge."}, status=status.HTTP_200_OK)