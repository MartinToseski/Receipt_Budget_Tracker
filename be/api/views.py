import logging

from django.contrib.auth import authenticate
from django.contrib.auth.hashers import check_password
from django.contrib.auth.models import Group, User
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.db.models import Q
from django.db.models.functions import Trim
from django.utils import timezone
from rest_framework import serializers, status, viewsets
from rest_framework.authtoken.models import Token
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .categorisation.challenge_service import evaluate_expense_for_challenges
from .categorisation.service import DEFAULT_CATEGORY_NAME
from .emailing import (
    PASSWORD_RESET_RESEND_COOLDOWN,
    VERIFICATION_RESEND_COOLDOWN,
    is_email_verified,
    issue_password_reset_code,
    issue_verification_code,
    verify_code,
)
from .models import (
    EmailVerification,
    Expense,
    MonthlyReportEmailSchedule,
    PasswordResetCode,
)
from .serializers import (
    ExpenseSerializer,
    ForgotPasswordSerializer,
    LoginSerializer,
    RegistrationSerializer,
    ResetPasswordSerializer,
    ReportEmailScheduleSerializer,
)


logger = logging.getLogger(__name__)
PASSWORD_RESET_GENERIC_MESSAGE = (
    "If an account exists for this email, password reset instructions have been sent."
)


def _user_is_organiser(user) -> bool:
    return user.groups.filter(name__iexact="organiser").exists()


class RegistrationView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = RegistrationSerializer(data=request.data)

        if serializer.is_valid():
            try:
                user = serializer.save()
            except Exception:
                logger.exception("Unable to send registration verification email")
                return Response(
                    {"detail": "Unable to send the verification email. Please try again later."},
                    status=status.HTTP_503_SERVICE_UNAVAILABLE,
                )

            return Response(
                {
                    "message": "Registration successful. Check your email for a verification code.",
                    "email_verification_required": True,
                    "user": {
                        "id": user.id,
                        "full_name": user.first_name,
                        "email": user.email,
                    },
                },
                status=status.HTTP_201_CREATED,
            )

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST,
        )


class VerifyEmailView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        email = str(request.data.get("email", "")).strip().lower()
        code = str(request.data.get("code", "")).strip()
        if not email or len(code) != 6 or not code.isdigit():
            return Response(
                {"detail": "Enter the 6-digit verification code."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user = User.objects.filter(
            email__iexact=email,
        ).first()
        if user is None:
            return Response(
                {"detail": "Invalid verification code."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        with transaction.atomic():
            user = type(user).objects.select_for_update().get(pk=user.pk)
            verified, message = verify_code(user, code)
        if not verified:
            return Response({"detail": message}, status=status.HTTP_400_BAD_REQUEST)
        return Response({"message": message}, status=status.HTTP_200_OK)


class ResendVerificationView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        email = str(request.data.get("email", "")).strip().lower()
        if not email:
            return Response(
                {"detail": "Email is required."},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user = User.objects.filter(email__iexact=email).first()
        generic = {
            "message": "If an unverified account exists, a verification code has been sent."
        }
        if user is None or is_email_verified(user):
            return Response(generic, status=status.HTTP_200_OK)

        try:
            with transaction.atomic():
                verification = EmailVerification.objects.select_for_update().get(
                    user=user,
                )
                retry_at = verification.last_sent_at + VERIFICATION_RESEND_COOLDOWN
                now = timezone.now()
                if retry_at > now:
                    return Response(
                        {
                            "detail": "Please wait before requesting another code.",
                            "retry_after": int((retry_at - now).total_seconds()),
                        },
                        status=status.HTTP_429_TOO_MANY_REQUESTS,
                    )
                issue_verification_code(user)
        except Exception:
            logger.exception("Unable to resend verification email")
            return Response(
                {"detail": "Unable to send the verification email. Please try again later."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        return Response(generic, status=status.HTTP_200_OK)


class LoginView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = LoginSerializer(data=request.data)

        if serializer.is_valid():
            user = serializer.validated_data["user"]

            token, created = Token.objects.get_or_create(user=user)
            is_organiser = _user_is_organiser(user)

            return Response(
                {
                    "message": "Login successful.",
                    "token": token.key,
                    "user": {
                        "id": user.id,
                        "full_name": user.first_name,
                        "email": user.email,
                        "is_organiser": is_organiser,
                    },
                },
                status=status.HTTP_200_OK,
            )

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST,
        )


class ForgotPasswordView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = ForgotPasswordSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        email = serializer.validated_data["email"].strip().lower()
        user = User.objects.filter(email__iexact=email).first()
        if user is not None:
            try:
                with transaction.atomic():
                    reset = PasswordResetCode.objects.select_for_update().filter(
                        user=user,
                    ).first()
                    now = timezone.now()
                    if (
                            reset is None
                            or reset.last_sent_at + PASSWORD_RESET_RESEND_COOLDOWN <= now
                    ):
                        issue_password_reset_code(user)
            except Exception:
                # Keep the response indistinguishable from the unknown-email case.
                logger.exception("Unable to send password reset email")

        return Response(
            {"message": PASSWORD_RESET_GENERIC_MESSAGE},
            status=status.HTTP_200_OK,
        )


class ResetPasswordView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = ResetPasswordSerializer(data=request.data)
        if not serializer.is_valid():
            return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

        email = serializer.validated_data["email"].strip().lower()
        code = serializer.validated_data["code"]
        new_password = serializer.validated_data["new_password"]
        user = User.objects.filter(email__iexact=email).first()
        invalid_code = {"code": ["Invalid or expired reset code."]}

        if user is None:
            return Response(invalid_code, status=status.HTTP_400_BAD_REQUEST)

        try:
            with transaction.atomic():
                user = User.objects.select_for_update().get(pk=user.pk)
                reset = PasswordResetCode.objects.select_for_update().filter(
                    user=user,
                ).first()
                now = timezone.now()
                if (
                        reset is None
                        or reset.used_at is not None
                        or reset.expires_at <= now
                        or not check_password(code, reset.code_hash)
                ):
                    return Response(invalid_code, status=status.HTTP_400_BAD_REQUEST)

                try:
                    validate_password(new_password, user)
                except DjangoValidationError as error:
                    return Response(
                        {"new_password": error.messages},
                        status=status.HTTP_400_BAD_REQUEST,
                    )

                user.set_password(new_password)
                user.save(update_fields=["password"])
                Token.objects.filter(user=user).delete()
                reset.code_hash = ""
                reset.used_at = now
                reset.save(update_fields=["code_hash", "used_at"])
        except User.DoesNotExist:
            return Response(invalid_code, status=status.HTTP_400_BAD_REQUEST)

        return Response(
            {"message": "Password changed successfully. You can now log in."},
            status=status.HTTP_200_OK,
        )


class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        request.auth.delete()

        return Response(
            {"message": "Logout successful."},
            status=status.HTTP_200_OK,
        )


class CurrentUserView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        user = request.user

        return Response(
            {
                "id": user.id,
                "full_name": user.first_name,
                "email": user.email,
                "is_organiser": _user_is_organiser(user),
            }
        )


class ExpenseListFilters(serializers.Serializer):
    category = serializers.CharField(required=False, allow_blank=True)
    date_from = serializers.DateField(required=False)
    date_to = serializers.DateField(required=False)
    uncategorised = serializers.BooleanField(required=False)

    def validate(self, attrs):
        start = attrs.get("date_from")
        end = attrs.get("date_to")
        if start is not None and end is not None and start > end:
            raise serializers.ValidationError({"date_to": "Use a date on or after the start date."})
        return attrs


class ReportEmailScheduleView(APIView):
    permission_classes = [IsAuthenticated]

    def _get_schedule(self, user):
        schedule, _ = MonthlyReportEmailSchedule.objects.get_or_create(
            user=user,
            defaults={"timezone": timezone.get_current_timezone_name()},
        )
        return schedule

    def get(self, request):
        return Response(
            ReportEmailScheduleSerializer(
                self._get_schedule(request.user),
                context={"request": request},
            ).data
        )

    def put(self, request):
        return self._update(request, partial=False)

    def patch(self, request):
        return self._update(request, partial=True)

    def _update(self, request, partial):
        schedule = self._get_schedule(request.user)
        serializer = ReportEmailScheduleSerializer(
            schedule,
            data=request.data,
            partial=partial,
            context={"request": request},
        )
        serializer.is_valid(raise_exception=True)
        schedule = serializer.save()
        if schedule.timezone != timezone.get_current_timezone_name():
            schedule.timezone = timezone.get_current_timezone_name()
            schedule.save(update_fields=["timezone", "updated_at"])
        return Response(
            ReportEmailScheduleSerializer(
                schedule,
                context={"request": request},
            ).data
        )


class ExpenseViewSet(viewsets.ModelViewSet):
    serializer_class = ExpenseSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        queryset = Expense.objects.filter(
            user=self.request.user
        ).prefetch_related("items")

        if self.action != "list":
            return queryset

        filters = ExpenseListFilters(data=self.request.query_params)
        filters.is_valid(raise_exception=True)
        criteria = filters.validated_data
        category = criteria.get("category")
        date_from = criteria.get("date_from")
        date_to = criteria.get("date_to")

        if category or criteria.get("uncategorised"):
            queryset = queryset.alias(category_name=Trim("category"))
            if criteria.get("uncategorised"):
                queryset = queryset.filter(
                    Q(category_name="") | Q(category_name__iexact=DEFAULT_CATEGORY_NAME)
                )
            else:
                queryset = queryset.filter(category_name__iexact=category)

        if date_from:
            queryset = queryset.filter(date__gte=date_from)

        if date_to:
            queryset = queryset.filter(date__lte=date_to)

        return queryset

    def perform_create(self, serializer):
        expense = serializer.save(user=self.request.user)
        transaction.on_commit(lambda: evaluate_expense_for_challenges(expense.id))

    def perform_update(self, serializer):
        expense = serializer.save()
        transaction.on_commit(lambda: evaluate_expense_for_challenges(expense.id))