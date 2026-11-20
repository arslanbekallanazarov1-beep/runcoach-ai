"""In-memory brute-force protection for the login endpoint.

Limitation: state lives in the process. Valid only while the API runs as a
single Uvicorn worker / single instance (current Dockerfile and render.yaml).
With several workers each one counts separately and the limit multiplies.
"""

from collections import deque
import time
from typing import Callable


class LoginRateLimiter:
    def __init__(
        self,
        max_failures: int = 10,
        window_seconds: float = 15 * 60,
        max_keys: int = 10_000,
        clock: Callable[[], float] = time.monotonic,
    ) -> None:
        self.max_failures = max_failures
        self.window_seconds = window_seconds
        self.max_keys = max_keys
        self._clock = clock
        self._failures: dict[str, deque[float]] = {}

    def _prune(self, key: str, now: float) -> deque[float] | None:
        attempts = self._failures.get(key)
        if attempts is None:
            return None
        while attempts and now - attempts[0] >= self.window_seconds:
            attempts.popleft()
        if not attempts:
            del self._failures[key]
            return None
        return attempts

    def retry_after(self, key: str) -> int | None:
        """Seconds until the key may try again, or None if not blocked."""
        now = self._clock()
        attempts = self._prune(key, now)
        if attempts is None or len(attempts) < self.max_failures:
            return None
        return max(1, int(self.window_seconds - (now - attempts[0])) + 1)

    def record_failure(self, key: str) -> None:
        now = self._clock()
        attempts = self._prune(key, now)
        if attempts is None:
            if len(self._failures) >= self.max_keys:
                self._evict_expired(now)
            attempts = self._failures.setdefault(key, deque())
        attempts.append(now)

    def reset(self, key: str | None = None) -> None:
        if key is None:
            self._failures.clear()
        else:
            self._failures.pop(key, None)

    def _evict_expired(self, now: float) -> None:
        for key in list(self._failures):
            self._prune(key, now)
        # Still full: drop the oldest keys so memory stays bounded.
        while len(self._failures) >= self.max_keys:
            self._failures.pop(next(iter(self._failures)))


login_limiter = LoginRateLimiter()
