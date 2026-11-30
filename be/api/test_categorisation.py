from django.contrib.auth.models import User
from rest_framework.test import APITestCase

from .models import Category


def make_user(email):
    return User.objects.create_user(username=email, email=email, password="pw-Secret-123")


class DefaultCategoryTests(APITestCase):
    def test_new_user_gets_exactly_one_default_category(self):
        user = make_user("a@example.com")
        cats = Category.objects.filter(user=user)
        self.assertEqual(cats.count(), 1)
        self.assertTrue(cats[0].is_default)
        self.assertEqual(cats[0].name, "Uncategorised")
        self.assertEqual(cats[0].icon, "inbox")
