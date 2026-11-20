"""Application settings loaded from environment variables and the root .env file."""

from pathlib import Path
from typing import Literal

from pydantic import AliasChoices, Field
from pydantic_settings import BaseSettings, SettingsConfigDict


PROJECT_ROOT = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    """Runtime configuration for the API and its external integrations."""

    model_config = SettingsConfigDict(
        env_file=PROJECT_ROOT / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
        case_sensitive=False,
    )

    database_url: str = "sqlite+aiosqlite:///./runcoach.db"
    secret_key: str = ""
    cors_allow_origins: str = ""
    llm_provider: Literal["gateway", "mock"] = "gateway"
    llm_gateway_url: str = ""
    llm_api_key: str | None = Field(
        default=None,
        validation_alias=AliasChoices("LLM_API_KEY", "OPENROUTER_API_KEY"),
    )
    llm_model: str = "anthropic/claude-3.5-sonnet"


def get_settings() -> Settings:
    """Load current settings so tests and runtime environment overrides apply."""
    return Settings()
