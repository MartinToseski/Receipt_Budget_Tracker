from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import CategoryController, ExpenseCategoryController

router = SimpleRouter()
router.register("categories", CategoryController, basename="category")

urlpatterns = [
    path("categories/summary/", ExpenseCategoryController.as_view(), name="category-summary"),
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
    *router.urls,
]
