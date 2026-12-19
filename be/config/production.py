"""Django settings for the hosted API."""

from .settings import *  # noqa: F403

SECRET_KEY = os.environ.get('DJANGO_SECRET_KEY', '')
if not SECRET_KEY:
    raise ImproperlyConfigured('DJANGO_SECRET_KEY is required in production.')
if not os.environ.get('DATABASE_URL'):
    raise ImproperlyConfigured('DATABASE_URL is required in production.')

hostname = os.environ.get('DJANGO_ALLOWED_HOST') or os.environ.get('RENDER_EXTERNAL_HOSTNAME')
if not hostname:
    raise ImproperlyConfigured('Set DJANGO_ALLOWED_HOST to the public API hostname.')

DEBUG = False
ALLOWED_HOSTS = [hostname]
CORS_ALLOW_ALL_ORIGINS = False

SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 3600
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True

static_middleware = 'whitenoise.middleware.WhiteNoiseMiddleware'
security_middleware = 'django.middleware.security.SecurityMiddleware'
MIDDLEWARE = MIDDLEWARE.copy()
MIDDLEWARE.insert(MIDDLEWARE.index(security_middleware) + 1, static_middleware)
STATIC_URL = '/static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'
