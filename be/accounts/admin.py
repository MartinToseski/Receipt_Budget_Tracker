from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as DjangoUserAdmin
from django.contrib.auth.forms import AdminUserCreationForm, UserChangeForm

from .models import AccountAccess, User


class AccountCreationForm(AdminUserCreationForm):
    class Meta(AdminUserCreationForm.Meta):
        model = User
        fields = ("username", "email", "role")


class AccountChangeForm(UserChangeForm):
    class Meta(UserChangeForm.Meta):
        model = User
        fields = ("username", "email", "password", "role")


class AccountAccessInline(admin.StackedInline):
    model = AccountAccess
    extra = 0


@admin.register(User)
class UserAdmin(DjangoUserAdmin):
    form = AccountChangeForm
    add_form = AccountCreationForm
    fieldsets = ((None, {"fields": ("username", "email", "password", "role")}),)
    add_fieldsets = ((None, {
        "classes": ("wide",),
        "fields": ("username", "email", "role", "usable_password", "password1", "password2"),
    }),)
    list_display = ("username", "email", "role", "is_staff")
    list_filter = ("role",)
    search_fields = ("username", "email")
    readonly_fields = ()
    filter_horizontal = ()
    inlines = [AccountAccessInline]
