"""LLM provider clients and factory."""

from typing import Protocol

import httpx

from .settings import Settings, get_settings


FALLBACK_MODELS = ("openai/gpt-4o-mini",)
RETRIABLE_STATUS_CODES = {404, 429}

MOCK_WORKOUT_ANALYSIS_JSON = """{
  "recovery_index": 80,
  "actionable_recommendations": [
    "Use the rule-based next-workout recommendation shown in the analysis.",
    "Hydrate and allow adequate recovery before your next run."
  ],
  "training_load_metrics": {
    "duration_minutes": 30.0,
    "rpe": 5,
    "training_load": 150.0,
    "pace_formatted": "6:00",
    "intensity_zone": "Easy/Aerobic",
    "base_recommendation": "Base Aerobic Run"
  },
  "coach_feedback": "Great work completing your run. Follow the recommended next session and recover well."
}"""


class LLMClient(Protocol):
    """Completion interface shared by gateway and local mock providers."""

    async def complete(
        self,
        messages: list[dict[str, str]],
        *,
        timeout_seconds: float,
    ) -> str: ...


class GatewayLLMClient:
    """Client for an OpenAI-compatible LLM gateway."""

    def __init__(self, settings: Settings) -> None:
        self.settings = settings

    async def complete(
        self,
        messages: list[dict[str, str]],
        *,
        timeout_seconds: float,
    ) -> str:
        if not self.settings.llm_gateway_url.strip():
            raise RuntimeError("LLM_GATEWAY_URL is not configured")

        headers = {"Content-Type": "application/json"}
        if self.settings.llm_api_key:
            headers["Authorization"] = f"Bearer {self.settings.llm_api_key}"

        models = [self.settings.llm_model] + [
            model
            for model in FALLBACK_MODELS
            if model != self.settings.llm_model
        ]
        async with httpx.AsyncClient(timeout=timeout_seconds) as client:
            for index, model in enumerate(models):
                response = await client.post(
                    self.settings.llm_gateway_url,
                    headers=headers,
                    json={
                        "model": model,
                        "messages": messages,
                        "temperature": 0.4,
                        "max_tokens": 800,
                    },
                )
                if (
                    response.status_code in RETRIABLE_STATUS_CODES
                    and index < len(models) - 1
                ):
                    continue
                response.raise_for_status()
                response_data = response.json()
                content = response_data["choices"][0]["message"]["content"]
                if not isinstance(content, str) or not content.strip():
                    raise ValueError("LLM gateway response contained no content")
                return content.strip()
        raise RuntimeError("LLM gateway model list is empty")


class MockLLMClient:
    """Offline provider that never creates an HTTP client."""

    async def complete(
        self,
        messages: list[dict[str, str]],
        *,
        timeout_seconds: float,
    ) -> str:
        del timeout_seconds
        if messages and '"recovery_index"' in messages[0]["content"]:
            return MOCK_WORKOUT_ANALYSIS_JSON
        raise ValueError("Mock provider supports workout analysis only")


def create_llm_client(settings: Settings | None = None) -> LLMClient:
    """Create the configured provider, defaulting to the network gateway."""
    configured = settings or get_settings()
    if configured.llm_provider == "mock":
        return MockLLMClient()
    return GatewayLLMClient(configured)
