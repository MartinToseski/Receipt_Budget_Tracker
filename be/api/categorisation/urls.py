from rest_framework.routers import SimpleRouter

from .views import CategoryViewSet

# SimpleRouter: no second API root view next to the expenses DefaultRouter.
router = SimpleRouter()
router.register("categories", CategoryViewSet, basename="category")

urlpatterns = router.urls
