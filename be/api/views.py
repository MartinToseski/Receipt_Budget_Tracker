from django.contrib.auth import authenticate
from django.db.models import Q
from django.db.models.functions import Trim
from rest_framework import serializers, status, viewsets
from rest_framework.authtoken.models import Token
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .serializers import RegistrationSerializer, LoginSerializer, ExpenseSerializer
from .models import Expense
from .categorisation.service import DEFAULT_CATEGORY_NAME


class RegistrationView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = RegistrationSerializer(data=request.data)

        if serializer.is_valid():
            user = serializer.save()

            return Response(
                {
                    "message": "Registration successful.",
                    "user": {
                        "id": user.id,
                        "full_name": user.first_name,
                        "email": user.email,
                    }
                },
                status=status.HTTP_201_CREATED
            )

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )


class LoginView(APIView):
    permission_classes = [AllowAny]

    def post(self, request):
        serializer = LoginSerializer(data=request.data)

        if serializer.is_valid():
            user = serializer.validated_data["user"]

            token, created = Token.objects.get_or_create(user=user)

            return Response(
                {
                    "message": "Login successful.",
                    "token": token.key,
                    "user": {
                        "id": user.id,
                        "full_name": user.first_name,
                        "email": user.email,
                    }
                },
                status=status.HTTP_200_OK
            )

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )


class LogoutView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        request.auth.delete()

        return Response(
            {"message": "Logout successful."},
            status=status.HTTP_200_OK
        )


class CurrentUserView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        user = request.user

        return Response({
            "id": user.id,
            "full_name": user.first_name,
            "email": user.email,
        })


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
        serializer.save(user=self.request.user)
