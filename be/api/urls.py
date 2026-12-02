from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import (
    RegistrationView,
    LoginView,
    LogoutView,
    CurrentUserView,
    ExpenseViewSet,
)

from .insights import MonthlyReportViewSet, SpendingAnalysisView, VisualisationViewSet

router = DefaultRouter()
router.register(
    "expenses",
    ExpenseViewSet,
    basename="expense",
)

router.register("visualisations", VisualisationViewSet, basename="visualisation")
router.register("monthly-reports", MonthlyReportViewSet, basename="monthly-report")

urlpatterns = [
    path("register/", RegistrationView.as_view(), name="register"),
    path("login/", LoginView.as_view(), name="login"),
    path("logout/", LogoutView.as_view(), name="logout"),
    path("me/", CurrentUserView.as_view(), name="current-user"),

    path("", include("api.categorisation.urls")),
    path(
        "spending-analysis/",
        SpendingAnalysisView.as_view(),
        name="spending-analysis",
    ),
    path("", include(router.urls)),
]