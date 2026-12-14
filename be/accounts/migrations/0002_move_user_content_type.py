from django.conf import settings
from django.db import migrations


def move_user_content_type(apps, schema_editor):
    if settings.AUTH_USER_MODEL != "accounts.User":
        raise RuntimeError("Run only accounts.0001 with the legacy user migration settings.")
    content_types = apps.get_model("contenttypes", "ContentType").objects.using(
        schema_editor.connection.alias,
    )
    old_user = content_types.filter(app_label="auth", model="user")
    if not old_user.exists():
        return
    if content_types.filter(app_label="accounts", model="user").exists():
        raise RuntimeError("Both legacy and custom user content types exist. Resolve them before migrating.")
    # Keep permission IDs and admin log references to this content type.
    old_user.update(app_label="accounts")


class Migration(migrations.Migration):
    dependencies = [("accounts", "0001_initial"), ("contenttypes", "0002_remove_content_type_name")]

    operations = [migrations.RunPython(move_user_content_type)]
