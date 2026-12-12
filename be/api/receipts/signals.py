import logging

from django.db import transaction
from django.db.models.signals import post_delete
from django.dispatch import receiver

from ..models import Receipt


logger = logging.getLogger(__name__)


@receiver(post_delete, sender=Receipt)
def remove_receipt_image(sender, instance, using, **kwargs):
    if not instance.image:
        return

    storage = instance.image.storage
    name = instance.image.name

    def delete_image():
        try:
            storage.delete(name)
        except Exception:
            logger.exception("Could not remove the image for receipt %s", instance.pk)

    transaction.on_commit(delete_image, using=using)
