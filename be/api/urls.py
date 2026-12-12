from django.urls import path, include
from rest_framework.routers import DefaultRouter

from .views import (
    RegistrationView,
    LoginView,
    LogoutView,
    CurrentUserView,
    ExpenseViewSet,
)
from .receipt_views import ReceiptDraftView, ReceiptUploadView, ReceiptSaveView
from .recurring_views import RecurringExpenseViewSet
from .insights import (
    MonthlyReportViewSet,
    SpendingAnalysisView,
    VisualisationViewSet,
)


router = DefaultRouter()

router.register(
    "expenses",
    ExpenseViewSet,
    basename="expense",
)
router.register(
    "recurring-expenses",
    RecurringExpenseViewSet,
    basename="recurring-expense",
)
router.register(
    "visualisations",
    VisualisationViewSet,
    basename="visualisation",
)
router.register(
    "monthly-reports",
    MonthlyReportViewSet,
    basename="monthly-report",
)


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

    path(
        "receipts/upload/",
        ReceiptUploadView.as_view(),
        name="receipt-upload",
    ),
    path(
        "receipts/<int:receipt_id>/",
        ReceiptDraftView.as_view(),
        name="receipt-draft",
    ),
    path(
        "receipts/<int:receipt_id>/save/",
        ReceiptSaveView.as_view(),
        name="receipt-save",
    ),

    path("", include(router.urls)),
]
