from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import CategoryController, ExpenseCategoryController

# SimpleRouter: no second API root view next to the expenses DefaultRouter.
router = SimpleRouter()
router.register("categories", CategoryController, basename="category")  # POST, GET {id}, PATCH {id}, DELETE {id}

urlpatterns = [
    # Before router.urls, or the router reads "summary" as a category id.
    path("categories/summary/", ExpenseCategoryController.as_view(), name="category-summary"),  # UC6
    path(
        "expenses/<int:pk>/category/",
        CategoryController.as_view({"put": "assign_to_expense"}, http_method_names=["put", "options"]),
        name="expense-category",
    ),  # UC1
    path(
        "expenses/<int:pk>/categorisation/",
        CategoryController.as_view({"post": "retry_auto_categorisation"}),
        name="expense-categorisation",
    ),  # UC2
    *router.urls,
]
