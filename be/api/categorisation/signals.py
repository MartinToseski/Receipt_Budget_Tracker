from django.conf import settings
from django.db.models.signals import post_save
from django.dispatch import receiver

from .service import get_default_category


@receiver(post_save, sender=settings.AUTH_USER_MODEL)
def create_default_category(sender, instance, created, raw=False, **kwargs):
    if created and not raw:
        get_default_category(instance)
