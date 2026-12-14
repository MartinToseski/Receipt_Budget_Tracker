from rest_framework import serializers

from ..models import Category
from .service import get_default_category

ICONS = [
    "restaurant", "shopping_cart", "directions_car", "home", "movie",
    "music_note", "coffee", "card_giftcard", "inbox",
]


class ExpenseCategoryField(serializers.CharField):
    def __init__(self):
        super().__init__(max_length=100, allow_blank=True, required=False)

    def run_validation(self, data=serializers.empty):
        name = super().run_validation(data)
        user = self.context["request"].user
        if not name:
            return get_default_category(user)
        category = Category.objects.filter(user=user, name__iexact=name).first()
        if category is None:
            raise serializers.ValidationError("Choose one of your categories.")
        return category

    def to_representation(self, value):
        return value.name


class CategorySerializer(serializers.ModelSerializer):
    name = serializers.CharField(
        max_length=100,
        error_messages={
            "blank": "Enter a name.",
            "required": "Enter a name.",
            "max_length": "Use 100 characters or fewer.",
        },
    )
    icon = serializers.ChoiceField(
        choices=ICONS,
        error_messages={"invalid_choice": "Choose an icon from the list."},
    )
    spent = serializers.DecimalField(max_digits=12, decimal_places=2, read_only=True)
    expense_count = serializers.IntegerField(read_only=True)
    is_default = serializers.BooleanField(source="isDefault", read_only=True)
    created_at = serializers.DateTimeField(source="createdAt", read_only=True)

    class Meta:
        model = Category
        fields = ["id", "name", "icon", "is_default", "created_at", "spent", "expense_count"]
        read_only_fields = ["id"]

    def validate_name(self, value):
        if self.instance and self.instance.isDefault and value != self.instance.name:
            raise serializers.ValidationError("The default category can't be renamed.")
        duplicates = Category.objects.filter(user=self.context["request"].user, name__iexact=value)
        if self.instance:
            duplicates = duplicates.exclude(pk=self.instance.pk)
        if duplicates.exists():
            raise serializers.ValidationError("A category with this name already exists.")
        return value


class AssignCategorySerializer(serializers.Serializer):
    category_id = serializers.IntegerField(error_messages={"required": "Choose a category."})

    def validate_category_id(self, value):
        category = Category.objects.filter(user=self.context["request"].user, pk=value).first()
        if category is None:
            raise serializers.ValidationError("Choose one of your categories.")
        return category
