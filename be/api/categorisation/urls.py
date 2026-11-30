from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import CategoryViewSet, ExpenseCategoryController

# SimpleRouter: no second API root view next to the expenses DefaultRouter.
router = SimpleRouter()
router.register("categories", CategoryViewSet, basename="category")

urlpatterns = [
    path("expenses/<int:pk>/category/", ExpenseCategoryController.as_view(), name="expense-category"),
    *router.urls,
]
