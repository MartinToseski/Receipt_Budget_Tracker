from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import CategoryViewSet, ExpenseCategorisationView, ExpenseCategoryController

# SimpleRouter: no second API root view next to the expenses DefaultRouter.
router = SimpleRouter()
router.register("categories", CategoryViewSet, basename="category")

urlpatterns = [
    path("expenses/<int:pk>/category/", ExpenseCategoryController.as_view(), name="expense-category"),
    path(
        "expenses/<int:pk>/categorisation/", ExpenseCategorisationView.as_view(), name="expense-categorisation"
    ),
    *router.urls,
]
