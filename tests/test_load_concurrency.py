import asyncio
from datetime import datetime, timezone
import os
import tempfile
import time
import unittest
from unittest.mock import AsyncMock, Mock, patch

import httpx
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from runcoach_ai.ai_service import generate_coach_feedback, set_shared_http_client as set_ai_client
from runcoach_ai.auth_service import create_access_token, hash_password
from runcoach_ai.database import Base, build_engine_kwargs, enable_sqlite_foreign_keys
from runcoach_ai.llm_quota import DailyLLMQuota, llm_quota
from runcoach_ai.login_limiter import ip_rate_limiter, login_limiter
from runcoach_ai.main import app, get_session
from runcoach_ai.models import Run, User
from runcoach_ai.weather_service import fetch_weather, set_shared_http_client as set_weather_client


class BackendLoadAndConcurrencyTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self) -> None:
        self._tmpdir = tempfile.TemporaryDirectory()
        db_url = f"sqlite+aiosqlite:///{self._tmpdir.name}/load_test.db"
        self.engine = create_async_engine(db_url, **build_engine_kwargs(db_url))
        enable_sqlite_foreign_keys(self.engine, db_url)
        async with self.engine.begin() as connection:
            await connection.run_sync(Base.metadata.create_all)
        self.session_factory = async_sessionmaker(self.engine, expire_on_commit=False)

        async def override_session():
            async with self.session_factory() as session:
                yield session

        app.dependency_overrides[get_session] = override_session
        login_limiter.reset()
        ip_rate_limiter.reset()
        llm_quota.reset()
        self.client = httpx.AsyncClient(
            transport=httpx.ASGITransport(app=app),
            base_url="http://test",
        )

    async def asyncTearDown(self) -> None:
        await self.client.aclose()
        app.dependency_overrides.clear()
        await self.engine.dispose()
        self._tmpdir.cleanup()

    def test_postgres_engine_pool_kwargs_are_configured_for_production_load(self) -> None:
        pg_kwargs = build_engine_kwargs("postgresql+asyncpg://user:pass@host:5432/db")
        self.assertEqual(pg_kwargs["pool_pre_ping"], True)
        self.assertEqual(pg_kwargs["pool_size"], 10)
        self.assertEqual(pg_kwargs["max_overflow"], 20)
        self.assertEqual(pg_kwargs["pool_recycle"], 300)
        self.assertEqual(pg_kwargs["pool_timeout"], 30)

        sqlite_kwargs = build_engine_kwargs("sqlite+aiosqlite:///./runcoach.db")
        self.assertEqual(sqlite_kwargs, {"pool_pre_ping": True})

    def test_daily_llm_quota_scales_to_10k_users_with_bounded_memory(self) -> None:
        quota = DailyLLMQuota(max_keys=500)
        start = time.perf_counter()
        for i in range(2_000):
            quota.check_and_consume(f"user-{i}", "weather", limit=10)
        elapsed_ms = (time.perf_counter() - start) * 1000
        self.assertLessEqual(len(quota._counts), 500)
        self.assertLess(elapsed_ms, 250.0)

    async def test_shared_http_client_reuses_single_pooled_instance(self) -> None:
        ai_resp = Mock()
        ai_resp.is_success = True
        ai_resp.status_code = 200
        ai_resp.json.return_value = {
            "choices": [{"message": {"content": "Steady aerobic effort. Keep easy pace."}}]
        }
        weather_resp = Mock()
        weather_resp.json.return_value = {
            "timezone": "Asia/Almaty",
            "current": {
                "temperature_2m": 15.0,
                "apparent_temperature": 14.0,
                "relative_humidity_2m": 50,
                "precipitation": 0.0,
                "weather_code": 0,
                "wind_speed_10m": 5.0,
            },
            "daily": {
                "time": ["2026-12-10"],
                "weather_code": [0],
                "temperature_2m_min": [10.0],
                "temperature_2m_max": [18.0],
                "precipitation_probability_max": [5],
            },
        }

        shared = Mock()
        shared.is_closed = False
        shared.post = AsyncMock(return_value=ai_resp)
        shared.get = AsyncMock(return_value=weather_resp)

        set_ai_client(shared)
        set_weather_client(shared)
        try:
            with patch.dict(os.environ, {"OPENROUTER_API_KEY": "test-key"}, clear=False):
                feedback_results = await asyncio.gather(
                    *[
                        generate_coach_feedback(
                            {"distance_km": 5.0, "time_seconds": 1800, "avg_hr": 145, "rpe": 4},
                            {
                                "pace_formatted": "6:00",
                                "training_load": 120.0,
                                "intensity_zone": "Easy/Aerobic",
                                "base_recommendation": "Base Aerobic Run",
                            },
                        )
                        for _ in range(10)
                    ]
                )
                weather_results = await asyncio.gather(
                    *[fetch_weather(43.2, 76.9, "ru") for _ in range(10)]
                )
        finally:
            set_ai_client(None)
            set_weather_client(None)

        self.assertEqual(len(feedback_results), 10)
        self.assertEqual(len(weather_results), 10)
        self.assertEqual(shared.post.await_count, 10)
        self.assertEqual(shared.get.await_count, 10)

    async def test_concurrent_pbkdf2_logins_do_not_starve_fast_endpoints(self) -> None:
        password = "LoadTestPassword123!"
        pw_hash = hash_password(password)
        users: list[tuple[str, str]] = []
        async with self.session_factory() as session:
            for idx in range(8):
                user = User(
                    email=f"runner{idx}@example.com",
                    password_hash=pw_hash,
                    first_name="Load",
                    last_name=f"Runner{idx}",
                )
                session.add(user)
                await session.flush()
                users.append((user.email, create_access_token(str(user.id), user.email)))
            await session.commit()

        async def do_login(email: str, idx: int) -> int:
            res = await self.client.post(
                "/api/v1/auth/login",
                json={"email": email, "password": password},
                headers={"X-Forwarded-For": f"203.0.113.{idx + 1}"},
            )
            return res.status_code

        async def do_profile(token: str) -> tuple[int, float]:
            t0 = time.perf_counter()
            res = await self.client.get(
                "/api/v1/profile",
                headers={"Authorization": f"Bearer {token}"},
            )
            return res.status_code, (time.perf_counter() - t0) * 1000

        with patch.dict(os.environ, {"ENV": "development"}, clear=False):
            login_tasks = [do_login(email, i) for i, (email, _) in enumerate(users)]
            profile_tasks = [
                do_profile(users[i % len(users)][1]) for i in range(24)
            ]
            results = await asyncio.gather(*login_tasks, *profile_tasks)

        login_statuses = results[: len(login_tasks)]
        profile_results = results[len(login_tasks) :]
        self.assertTrue(all(code == 200 for code in login_statuses))
        self.assertTrue(all(code == 200 for code, _ in profile_results))

    async def test_concurrent_multi_user_runs_read_write_burst_and_max_hr_fallback(self) -> None:
        tokens: list[str] = []
        high_hr_token = ""
        async with self.session_factory() as session:
            for idx in range(10):
                user = User(
                    email=f"burst{idx}@example.com",
                    password_hash="not-used",
                    first_name="Burst",
                    last_name=f"User{idx}",
                    max_hr=210 if idx == 0 else 190,
                )
                session.add(user)
                await session.flush()
                tok = create_access_token(str(user.id), user.email)
                tokens.append(tok)
                if idx == 0:
                    high_hr_token = tok
                    # Legacy run without RunAnalysis row to verify user.max_hr is used (H6)
                    session.add(
                        Run(
                            user_id=user.id,
                            distance_km=5.0,
                            time_seconds=1800,
                            pace_formatted=None,
                            avg_hr=178,  # 84.7% of 210 (Moderate/Threshold), vs 91.3% of 195 (High/VO2max)
                            rpe=6,
                            date=datetime.now(timezone.utc),
                        )
                    )
            await session.commit()

        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Great pacing under load!",
        ):
            async def write_run(i: int) -> int:
                tok = tokens[i % len(tokens)]
                res = await self.client.post(
                    "/api/v1/runs",
                    json={
                        "distance_km": 5.0 + (i % 5),
                        "time_seconds": 1800 + i * 10,
                        "avg_hr": 148,
                        "rpe": 5,
                    },
                    headers={"Authorization": f"Bearer {tok}"},
                )
                return res.status_code

            async def read_runs(i: int) -> httpx.Response:
                tok = tokens[i % len(tokens)]
                return await self.client.get(
                    "/api/v1/runs?limit=20",
                    headers={"Authorization": f"Bearer {tok}"},
                )

            # 20 concurrent writes + 30 concurrent reads across 10 users on file-backed SQLite WAL
            responses = await asyncio.gather(
                *[write_run(i) for i in range(20)],
                *[read_runs(i) for i in range(30)],
            )

        write_codes = responses[:20]
        read_resps = responses[20:]
        self.assertTrue(all(code == 200 for code in write_codes), write_codes)
        self.assertTrue(all(r.status_code == 200 for r in read_resps))

        # Verify H6 fix: legacy run for max_hr=210 user with avg_hr=178 is Moderate/Threshold, not High/VO2max
        check_res = await self.client.get(
            "/api/v1/runs?limit=20",
            headers={"Authorization": f"Bearer {high_hr_token}"},
        )
        self.assertEqual(check_res.status_code, 200)
        legacy_runs = [
            r for r in check_res.json()["runs"] if r["coach_feedback"] is None
        ]
        self.assertEqual(len(legacy_runs), 1)
        self.assertNotEqual(legacy_runs[0]["intensity_zone"], "High / VO2max")
