from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import RegistrationView, LoginView, LogoutView, CurrentUserView, ExpenseViewSet

router = DefaultRouter()
router.register(
    "expenses",
    ExpenseViewSet,
    basename="expense",
)

urlpatterns = [
    path("register/", RegistrationView.as_view(), name="register"),
    path("login/", LoginView.as_view(), name="login"),
    path("logout/", LogoutView.as_view(), name="logout"),
    path("me/", CurrentUserView.as_view(), name="current-user"),

    path("", include("api.categorisation.urls")),
    path("", include(router.urls)),
]