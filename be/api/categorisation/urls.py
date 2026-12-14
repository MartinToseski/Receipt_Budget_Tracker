from django.urls import path
from rest_framework.routers import SimpleRouter

from api.challenges.challenge_views import ChallengeJoinView, ChallengeViewSet, ChallengeWithdrawView
from .views import CategoryController, ExpenseCategoryController

router = SimpleRouter()
router.register("categories", CategoryController, basename="category")
router.register("challenges", ChallengeViewSet, basename="challenge")

urlpatterns = [
    # Before router.urls, or the router reads "summary" as a category id.
    path("categories/summary/", ExpenseCategoryController.as_view(), name="category-summary"),  # UC6
    path(
        "expenses/<int:pk>/category/",
        CategoryController.as_view({"put": "assign_to_expense"}, http_method_names=["put", "options"]),
        name="expense-category",
    ),
    path(
        "expenses/<int:pk>/categorisation/",
        CategoryController.as_view({"post": "retry_auto_categorisation"}),
        name="expense-categorisation",
    ),
    path("challenges/<int:pk>/join/", ChallengeJoinView.as_view(), name="challenge-join"),
    path("challenges/<int:pk>/withdraw/", ChallengeWithdrawView.as_view(), name="challenge-withdraw"),
    *router.urls,
]
