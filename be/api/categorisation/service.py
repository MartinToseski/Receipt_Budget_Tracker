from ..models import Category

DEFAULT_CATEGORY_NAME = "Uncategorised"
DEFAULT_CATEGORY_ICON = "inbox"


def get_default_category(user):
    category, _ = Category.objects.get_or_create(
        user=user,
        is_default=True,
        defaults={"name": DEFAULT_CATEGORY_NAME, "icon": DEFAULT_CATEGORY_ICON},
    )
    return category
