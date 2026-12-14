import json
import re

import openai
from django.conf import settings

SYSTEM_PROMPT = (
    "You sort shop receipts into a user's budget categories. "
    'Reply with JSON only: {"category": "<exact name from the list>"}, '
    'or {"category": null} if no category in the list fits.'
)


class LLMTimeout(Exception):
    pass


class LLMUnavailable(Exception):
    pass


class LLMClient:
    def suggest_category(self, merchant, item_names, category_names, timeout):
        raise NotImplementedError


def build_messages(merchant, item_names, category_names):
    receipt = {"categories": category_names, "merchant": merchant, "items": item_names}
    return [
        {"role": "system", "content": SYSTEM_PROMPT},
        {"role": "user", "content": json.dumps(receipt, ensure_ascii=False)},
    ]


def parse_answer(text):
    match = re.search(r"\{.*\}", text or "", re.DOTALL)
    try:
        data = json.loads(match.group(0)) if match else None
    except json.JSONDecodeError:
        return None
    category = data.get("category") if isinstance(data, dict) else None
    return category if isinstance(category, str) else None


class OpenAICompatibleLLM(LLMClient):
    def __init__(self):
        self.client = openai.OpenAI(
            base_url=settings.LLM_BASE_URL or None,
            api_key=settings.LLM_API_KEY,
            timeout=settings.LLM_TIMEOUT_SECONDS,
            max_retries=0,
        )

    def suggest_category(self, merchant, item_names, category_names, timeout):
        request = {
            "model": settings.LLM_MODEL,
            "messages": build_messages(merchant, item_names, category_names),
            "temperature": 0,
            "timeout": timeout,
        }
        try:
            try:
                reply = self.client.chat.completions.create(response_format={"type": "json_object"}, **request)
            except openai.BadRequestError:
                reply = self.client.chat.completions.create(**request)
        except openai.APITimeoutError as error:
            raise LLMTimeout() from error
        except openai.APIError as error:
            raise LLMUnavailable(type(error).__name__) from error
        if not reply.choices:
            return None
        return parse_answer(reply.choices[0].message.content)


class FakeLLM(LLMClient):
    def suggest_category(self, merchant, item_names, category_names, timeout):
        return getattr(settings, "LLM_FAKE_ANSWER", None)


class DisabledLLM(LLMClient):
    def suggest_category(self, merchant, item_names, category_names, timeout):
        raise LLMUnavailable("LLM is disabled")


def get_llm():
    provider = settings.LLM_PROVIDER
    if provider == "fake":
        return FakeLLM()
    if provider == "openai_compatible" and settings.LLM_API_KEY:
        return OpenAICompatibleLLM()
    return DisabledLLM()
