from django.conf import settings
from django.contrib.auth.base_user import AbstractBaseUser, BaseUserManager
from django.contrib.auth.models import Group, Permission, PermissionsMixin
from django.contrib.auth.validators import UnicodeUsernameValidator
from django.db import models, transaction


class UserRole(models.TextChoices):
    USER = "user", "User"
    CHALLENGE_ORGANISER = "challenge_organiser", "Challenge organiser"


class UserManager(BaseUserManager):
    use_in_migrations = True

    def create_user(self, username, email="", password=None, **extra_fields):
        if not username:
            raise ValueError("A username is required.")
        user = self.model(
            username=self.model.normalize_username(username),
            email=self.normalize_email(email),
            **extra_fields,
        )
        user.set_password(password)
        user.save(using=self.db)
        return user

    def create_superuser(self, username, email=None, password=None, **extra_fields):
        with transaction.atomic(using=self.db):
            user = self.create_user(username, email, password, **extra_fields)
            AccountAccess.objects.using(self.db).create(user=user, is_staff=True, is_superuser=True)
        return user


class User(AbstractBaseUser, PermissionsMixin):
    last_login = None
    username = models.CharField(max_length=150, unique=True, validators=[UnicodeUsernameValidator()])
    email = models.EmailField(blank=True)
    role = models.CharField(
        max_length=20, choices=UserRole.choices, default=UserRole.USER, db_default=UserRole.USER,
    )

    USERNAME_FIELD = "username"
    REQUIRED_FIELDS = ["email"]
    objects = UserManager()

    class Meta:
        # Keep the existing account IDs and foreign-key references.
        db_table = "auth_user"
        swappable = "AUTH_USER_MODEL"
        constraints = [
            models.CheckConstraint(condition=models.Q(role__in=UserRole.values), name="known_user_role"),
        ]

    @property
    def is_organiser(self):
        return self.role == UserRole.CHALLENGE_ORGANISER

    @property
    def is_active(self):
        access = getattr(self, "access", None)
        verification = getattr(self, "email_verification", None)
        return (access is None or not access.is_disabled) and (
            verification is None or verification.verified_at is not None
        )

    @property
    def is_staff(self):
        return bool(getattr(getattr(self, "access", None), "is_staff", False))

    @property
    def is_superuser(self):
        return bool(getattr(getattr(self, "access", None), "is_superuser", False))

    @property
    def groups(self):
        access = getattr(self, "access", None)
        return access.groups if access is not None else Group.objects.none()

    @property
    def user_permissions(self):
        access = getattr(self, "access", None)
        return access.user_permissions if access is not None else Permission.objects.none()

    def get_full_name(self):
        return self.username

    def get_short_name(self):
        return self.username


class AccountAccess(models.Model):
    """Technical authentication and admin access, separate from the application role."""

    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="access")
    is_disabled = models.BooleanField(default=False)
    is_staff = models.BooleanField(default=False)
    is_superuser = models.BooleanField(default=False)
    groups = models.ManyToManyField(Group, blank=True)
    user_permissions = models.ManyToManyField(Permission, blank=True)
