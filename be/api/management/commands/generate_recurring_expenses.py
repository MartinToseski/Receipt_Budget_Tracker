from django.core.management.base import BaseCommand

from api.recurring import generate_due_expenses


class Command(BaseCommand):
    help = "Generate expenses for recurring templates that are due."

    def handle(self, *args, **options): 
        count = generate_due_expenses()

        self.stdout.write(
            self.style.SUCCESS(
                f"Generated {count} recurring expense(s)."
            )
        )