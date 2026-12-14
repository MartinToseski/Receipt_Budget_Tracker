"""Use only to run accounts.0001 against a database created with auth.User."""

from .settings import *  # noqa: F403

AUTH_USER_MODEL = "auth.User"
