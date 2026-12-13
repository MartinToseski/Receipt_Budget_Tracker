from ..models import Category

DEFAULT_CATEGORY_NAME = "Uncategorised"
DEFAULT_CATEGORY_ICON = "inbox"

# Given to each new user, so automatic categorisation has categories to pick from at once.
STARTER_CATEGORIES = [
    ("Groceries", "shopping_cart"),
    ("Eating out", "restaurant"),
    ("Transport", "directions_car"),
    ("Housing", "home"),
    ("Entertainment", "movie"),
    ("Subscriptions", "music_note"),
    ("Coffee", "coffee"),
    ("Gifts", "card_giftcard"),
]


def get_default_category(user):
    category, _ = Category.objects.get_or_create(
        user=user,
        isDefault=True,
        defaults={"name": DEFAULT_CATEGORY_NAME, "icon": DEFAULT_CATEGORY_ICON},
    )
    return category


def create_starter_categories(user):
    Category.objects.bulk_create(
        [Category(user=user, name=name, icon=icon) for name, icon in STARTER_CATEGORIES],
        ignore_conflicts=True,  # keeps any category the user already has
    )

