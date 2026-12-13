from django.urls import path, include
from rest_framework.routers import DefaultRouter

from .views import (
    RegistrationView,
    LoginView,
    ForgotPasswordView,
    ResetPasswordView,
    LogoutView,
    CurrentUserView,
    ResendVerificationView,
    ReportEmailScheduleView,
    VerifyEmailView,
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
    path("verify-email/", VerifyEmailView.as_view(), name="verify-email"),
    path("resend-verification/", ResendVerificationView.as_view(), name="resend-verification"),
    path("login/", LoginView.as_view(), name="login"),
    path("forgot-password/", ForgotPasswordView.as_view(), name="forgot-password"),
    path("reset-password/", ResetPasswordView.as_view(), name="reset-password"),
    path("logout/", LogoutView.as_view(), name="logout"),
    path("me/", CurrentUserView.as_view(), name="current-user"),
    path(
        "report-email-schedule/",
        ReportEmailScheduleView.as_view(),
        name="report-email-schedule",
    ),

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
