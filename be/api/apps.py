from django.apps import AppConfig


class ApiConfig(AppConfig):
    name = 'api'

    def ready(self):
        from .categorisation import signals  # noqa: F401
        from .receipts import signals as receipt_signals  # noqa: F401
