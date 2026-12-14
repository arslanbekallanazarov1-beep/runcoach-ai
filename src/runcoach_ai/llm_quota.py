"""Per-user UTC daily quota for endpoints backed by OpenRouter LLM calls.

Uses existing DB tables (runs.date, training_plans.created_at) as a baseline
for runs and plans, combined with an in-memory per-user UTC-day counter so
replaced plans, legacy /generate-plan calls, deleted runs, and weather requests
cannot bypass daily limits — without adding new database tables or migrations.
"""

from datetime import datetime, timedelta, timezone
from typing import Callable

DAILY_PLAN_LIMIT = 3
DAILY_ANALYZE_LIMIT = 10
DAILY_WEATHER_LIMIT = 10


class DailyLLMQuota:
    def __init__(
        self,
        max_keys: int = 50_000,
        clock: Callable[[], datetime] = lambda: datetime.now(timezone.utc),
    ) -> None:
        self.max_keys = max_keys
        self._clock = clock
        self._counts: dict[tuple[str, str, str], int] = {}
        self._last_pruned_day: str | None = None

    def utc_day_start(self) -> datetime:
        now = self._clock()
        return now.replace(hour=0, minute=0, second=0, microsecond=0)

    def rolling_24h_cutoff(self) -> datetime:
        return self._clock() - timedelta(hours=24)

    def seconds_until_reset(self) -> int:
        now = self._clock()
        next_day = self.utc_day_start() + timedelta(days=1)
        return max(1, int((next_day - now).total_seconds()))

    def _today_key(self, user_id: str, bucket: str) -> tuple[str, str, str]:
        return (user_id, bucket, self._clock().strftime("%Y-%m-%d"))

    def _prune_old_days(self) -> None:
        today = self._clock().strftime("%Y-%m-%d")
        if self._last_pruned_day == today and len(self._counts) < self.max_keys:
            return
        for key in list(self._counts):
            if key[2] != today:
                del self._counts[key]
        while len(self._counts) >= self.max_keys:
            self._counts.pop(next(iter(self._counts)))
        self._last_pruned_day = today

    def check_and_consume(
        self,
        user_id: str,
        bucket: str,
        limit: int,
        db_count: int = 0,
    ) -> int | None:
        """Consume one slot or return Retry-After seconds if the daily limit is reached."""
        self._prune_old_days()
        key = self._today_key(user_id, bucket)
        used = max(db_count, self._counts.get(key, 0))
        if used >= limit:
            return self.seconds_until_reset()
        self._counts[key] = used + 1
        return None

    def reset(self) -> None:
        self._counts.clear()
        self._last_pruned_day = None


llm_quota = DailyLLMQuota()
