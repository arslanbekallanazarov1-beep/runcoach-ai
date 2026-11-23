import unittest
from unittest.mock import AsyncMock, patch

import httpx
from sqlalchemy.ext.asyncio import async_sessionmaker, create_async_engine

from runcoach_ai.database import Base, enable_sqlite_foreign_keys
from runcoach_ai.main import app
from runcoach_ai.rule_engine import RuleEngineResult
from runcoach_ai.main import get_session
from runcoach_ai.auth_service import create_access_token
from runcoach_ai.models import User
from runcoach_ai.llm_quota import llm_quota
from runcoach_ai.login_limiter import LoginRateLimiter, ip_rate_limiter, login_limiter


class LoginRateLimiterTests(unittest.TestCase):
    def test_window_expires_and_memory_is_bounded(self) -> None:
        now = [0.0]
        limiter = LoginRateLimiter(
            max_failures=2, window_seconds=60, max_keys=3, clock=lambda: now[0]
        )
        limiter.record_failure("a")
        limiter.record_failure("a")
        self.assertIsNotNone(limiter.retry_after("a"))
        now[0] = 61
        self.assertIsNone(limiter.retry_after("a"))
        for key in ("k1", "k2", "k3", "k4", "k5"):
            limiter.record_failure(key)
        self.assertLessEqual(len(limiter._failures), 3)


class AnalyzeRunEndpointTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self) -> None:
        self.engine = create_async_engine("sqlite+aiosqlite:///:memory:")
        enable_sqlite_foreign_keys(self.engine)
        async with self.engine.begin() as connection:
            await connection.run_sync(Base.metadata.create_all)
        self.session_factory = async_sessionmaker(self.engine, expire_on_commit=False)
        async with self.session_factory() as session:
            test_user = User(
                email="api-test-runner@example.com",
                password_hash="test-only-hash",
                first_name="API",
                last_name="Tester",
            )
            session.add(test_user)
            await session.commit()
            await session.refresh(test_user)
            access_token = create_access_token(str(test_user.id), test_user.email)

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
            headers={"Authorization": f"Bearer {access_token}"},
        )

    async def asyncTearDown(self) -> None:
        await self.client.aclose()
        app.dependency_overrides.clear()
        await self.engine.dispose()

    async def test_returns_combined_deterministic_metrics_and_feedback(self) -> None:
        missing_max_hr_zones = await self.client.get("/api/v1/heart-rate-zones")
        self.assertEqual(missing_max_hr_zones.status_code, 400)

        deterministic_result = RuleEngineResult(
            pace_formatted="6:00",
            training_load=150,
            intensity_zone="Easy/Aerobic",
            base_recommendation="Base Aerobic Run",
        )
        with (
            patch("runcoach_ai.main.analyze_run_metrics", return_value=deterministic_result) as analyze,
            patch(
                "runcoach_ai.main.generate_coach_feedback",
                new_callable=AsyncMock,
                return_value="Good work. Keep your next run comfortable.",
            ) as feedback,
        ):
            response = await self.client.post(
                "/api/v1/analyze_run",
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                },
                params={"lang": "ru"},
            )

        self.assertEqual(response.status_code, 200)
        body = response.json()
        self.assertIn("id", body)
        self.assertIn("date", body)
        self.assertEqual(body["status"], "success")
        self.assertEqual(
            body["metrics"],
            {
                "pace": "6:00",
                "training_load": 150,
                "intensity_zone": "Лёгкая / аэробная",
            },
        )
        self.assertEqual(body["recommendation"], "Базовая аэробная пробежка")
        self.assertEqual(
            body["coach_feedback"],
            "Good work. Keep your next run comfortable.",
        )
        run_input = analyze.call_args.args[0]
        self.assertEqual(run_input.distance_km, 5)
        self.assertEqual(analyze.call_args.kwargs, {"max_hr": 195})
        feedback.assert_awaited_once_with(
            {"distance_km": 5.0, "time_seconds": 1800, "avg_hr": 140, "rpe": 5},
            deterministic_result.model_dump(),
            "ru",
        )

        history_response = await self.client.get("/api/v1/runs")
        self.assertEqual(history_response.status_code, 200)
        runs = history_response.json()["runs"]
        self.assertEqual(len(runs), 1)
        self.assertEqual(runs[0]["pace"], "6:00")
        self.assertEqual(runs[0]["training_load"], 150)
        self.assertEqual(runs[0]["recommendation"], "Base Aerobic Run")
        self.assertEqual(
            runs[0]["coach_feedback"],
            "Good work. Keep your next run comfortable.",
        )
        russian_history_response = await self.client.get(
            "/api/v1/runs",
            params={"lang": "ru"},
        )
        self.assertEqual(russian_history_response.status_code, 200)
        russian_run = russian_history_response.json()["runs"][0]
        self.assertEqual(russian_run["intensity_zone"], "Лёгкая / аэробная")
        self.assertEqual(
            russian_run["recommendation"],
            "Базовая аэробная пробежка",
        )
        deleted_response = await self.client.delete(f"/api/v1/runs/{runs[0]['id']}")
        self.assertEqual(deleted_response.status_code, 200)
        self.assertEqual(deleted_response.json(), {"status": "deleted"})
        empty_history = await self.client.get("/api/v1/runs")
        self.assertEqual(empty_history.json()["runs"], [])
        missing_delete = await self.client.delete(
            "/api/v1/runs/00000000-0000-0000-0000-000000000000"
        )
        self.assertEqual(missing_delete.status_code, 404)

    async def test_run_history_returns_recent_runs_in_descending_order(self) -> None:
        older = {
            "distance_km": 4.0,
            "time_seconds": 1500,
            "avg_hr": 135,
            "rpe": 4,
        }
        newer = {
            "distance_km": 5.0,
            "time_seconds": 1860,
            "avg_hr": 172,
            "rpe": 7,
        }

        with (
            patch(
                "runcoach_ai.main.generate_coach_feedback",
                new_callable=AsyncMock,
                side_effect=["Easy effort. Add a little distance next time.", "Strong run. Recover well."],
            ),
        ):
            await self.client.post("/api/v1/analyze_run", json=older)
            await self.client.post("/api/v1/runs", json=newer)

        response = await self.client.get("/api/v1/runs?limit=1")

        self.assertEqual(response.status_code, 200)
        runs = response.json()["runs"]
        self.assertEqual(len(runs), 1)
        self.assertEqual(runs[0]["distance_km"], 5.0)
        self.assertEqual(runs[0]["pace"], "6:12")
        self.assertEqual(runs[0]["training_load"], 217)
        self.assertEqual(runs[0]["coach_feedback"], "Strong run. Recover well.")

    async def test_rejects_invalid_run_input(self) -> None:
        response = await self.client.post(
            "/api/v1/analyze_run",
            json={
                "distance_km": 5,
                "time_seconds": 1800,
                "avg_hr": 140,
                "rpe": 11,
            },
        )

        self.assertEqual(response.status_code, 422)

    async def test_cors_preflight_allows_web_origins_methods_and_headers(self) -> None:
        response = await self.client.options(
            "/api/v1/analyze_run",
            headers={
                "Origin": "http://localhost:43127",
                "Access-Control-Request-Method": "POST",
                "Access-Control-Request-Headers": "authorization,content-type",
            },
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["access-control-allow-origin"],
            "http://localhost:43127",
        )
        self.assertIn("POST", response.headers["access-control-allow-methods"])
        self.assertIn("content-type", response.headers["access-control-allow-headers"])
        self.assertIn(
            "authorization",
            response.headers["access-control-allow-headers"],
        )

    async def test_analysis_response_includes_cors_header(self) -> None:
        with (
            patch(
                "runcoach_ai.main.analyze_run_metrics",
                return_value=RuleEngineResult(
                    pace_formatted="6:00",
                    training_load=150,
                    intensity_zone="Easy/Aerobic",
                    base_recommendation="Base Aerobic Run",
                ),
            ),
            patch(
                "runcoach_ai.main.generate_coach_feedback",
                new_callable=AsyncMock,
                return_value="Good work. Keep your next run comfortable.",
            ),
        ):
            response = await self.client.post(
                "/api/v1/analyze_run",
                headers={"Origin": "http://localhost:5173"},
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                },
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["access-control-allow-origin"],
            "http://localhost:5173",
        )

    async def test_analysis_returns_localized_deterministic_labels(self) -> None:
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Хорошая работа. Следующая — базовая пробежка.",
        ):
            response = await self.client.post(
                "/api/v1/analyze_run?lang=ru",
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                },
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.json()["metrics"]["intensity_zone"],
            "Лёгкая / аэробная",
        )
        self.assertEqual(
            response.json()["recommendation"],
            "Базовая аэробная пробежка",
        )

    async def test_training_plan_endpoint_returns_structured_plan(self) -> None:
        from runcoach_ai.ai_service import PlanWeek, PlanWorkout, TrainingPlan

        plan = TrainingPlan(
            title="Half Marathon Build",
            overview="Build endurance safely.",
            weeks=[
                PlanWeek(
                    week=1,
                    focus="Easy foundation",
                    workouts=[
                        PlanWorkout(
                            day="Monday",
                            title="Easy run",
                            description="Run comfortably.",
                            duration_minutes=30,
                        ),
                        PlanWorkout(
                            day="Wednesday",
                            title="Intervals",
                            description="Short controlled efforts.",
                            duration_minutes=35,
                        ),
                        PlanWorkout(
                            day="Saturday",
                            title="Long run",
                            description="Keep an easy effort.",
                            duration_minutes=45,
                        ),
                    ],
                )
            ],
        )
        with patch(
            "runcoach_ai.main.generate_training_plan",
            new_callable=AsyncMock,
            return_value=plan,
        ) as generate:
            response = await self.client.post(
                "/api/v1/generate-plan",
                params={"lang": "ru"},
                json={
                    "goal": "Almaty Half Marathon",
                    "fitness_level": "beginner",
                    "timeline_weeks": 1,
                    "language": "en",
                },
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            set(response.json()),
            {"title", "overview", "weeks"},
        )
        self.assertEqual(response.json()["weeks"][0]["week"], 1)
        self.assertEqual(len(response.json()["weeks"][0]["workouts"]), 3)
        generate.assert_awaited_once_with(
            goal="Almaty Half Marathon",
            fitness_level="beginner",
            timeline_weeks=1,
            language="ru",
        )

    async def test_training_plan_endpoint_reports_unavailable_ai_service(self) -> None:
        from runcoach_ai.ai_service import AIServiceUnavailable

        with patch(
            "runcoach_ai.main.generate_training_plan",
            new_callable=AsyncMock,
            side_effect=AIServiceUnavailable(
                "missing provider key",
                code="plan_ai_not_configured",
            ),
        ):
            response = await self.client.post(
                "/api/v1/generate-plan",
                json={
                    "goal": "10k race",
                    "fitness_level": "beginner",
                    "timeline_weeks": 8,
                    "language": "en",
                },
            )
        self.assertEqual(response.status_code, 503)
        self.assertEqual(response.json()["detail"], "plan_ai_not_configured")

    async def test_plan_and_weather_routes_require_authentication(self) -> None:
        async with httpx.AsyncClient(
            transport=httpx.ASGITransport(app=app),
            base_url="http://test",
        ) as anonymous:
            plan = await anonymous.post(
                "/api/v1/generate-plan",
                json={
                    "goal": "10k race",
                    "fitness_level": "beginner",
                    "timeline_weeks": 8,
                    "language": "en",
                },
            )
            saved_plan = await anonymous.get("/api/v1/training-plan")
            weather = await anonymous.post(
                "/api/v1/weather",
                json={"latitude": 43.2, "longitude": 76.9, "language": "en"},
            )

        self.assertEqual(plan.status_code, 401)
        self.assertEqual(saved_plan.status_code, 401)
        self.assertEqual(weather.status_code, 401)

    async def test_saved_training_plan_and_workout_completion_round_trip(self) -> None:
        from runcoach_ai.ai_service import PlanWeek, PlanWorkout, TrainingPlan

        generated_plan = TrainingPlan(
            title="Half Marathon Build",
            overview="Build endurance safely.",
            weeks=[
                PlanWeek(
                    week=1,
                    focus="Easy foundation",
                    workouts=[
                        PlanWorkout(
                            day=day,
                            title=f"{day} run",
                            description="Keep an easy effort.",
                            duration_minutes=30,
                        )
                        for day in ("Monday", "Wednesday", "Saturday")
                    ],
                )
            ],
        )
        missing_plan = await self.client.get("/api/v1/training-plan")
        self.assertEqual(missing_plan.status_code, 404)

        with patch(
            "runcoach_ai.main.generate_training_plan",
            new_callable=AsyncMock,
            return_value=generated_plan,
        ):
            created = await self.client.post(
                "/api/v1/training-plan",
                json={
                    "goal": "Half marathon",
                    "fitness_level": "beginner",
                    "timeline_weeks": 1,
                    "language": "en",
                },
            )

        self.assertEqual(created.status_code, 200)
        created_plan = created.json()
        self.assertEqual(
            set(created_plan),
            {"id", "title", "overview", "weeks"},
        )
        self.assertEqual(created_plan["title"], generated_plan.title)
        self.assertEqual(
            created_plan["weeks"][0]["focus"],
            generated_plan.weeks[0].focus,
        )
        created_workout = created_plan["weeks"][0]["workouts"][0]
        self.assertEqual(
            set(created_workout),
            {
                "id",
                "day",
                "title",
                "description",
                "duration_minutes",
                "completed",
                "completed_at",
            },
        )
        self.assertFalse(created_workout["completed"])
        self.assertIsNone(created_workout["completed_at"])

        plan_id = created_plan["id"]
        workout_id = created_workout["id"]
        completed_response = await self.client.patch(
            f"/api/v1/training-plan/{plan_id}/workouts/{workout_id}",
            json={"completed": True},
        )
        self.assertEqual(completed_response.status_code, 200)
        self.assertEqual(completed_response.json()["workout_id"], workout_id)
        self.assertTrue(completed_response.json()["completed"])
        self.assertIsNotNone(completed_response.json()["completed_at"])

        saved = await self.client.get("/api/v1/training-plan")
        self.assertEqual(saved.status_code, 200)
        self.assertEqual(
            saved.json()["weeks"][0]["focus"],
            generated_plan.weeks[0].focus,
        )
        saved_workout = next(
            workout
            for week in saved.json()["weeks"]
            for workout in week["workouts"]
            if workout["id"] == workout_id
        )
        self.assertTrue(saved_workout["completed"])
        self.assertEqual(
            saved_workout["completed_at"],
            completed_response.json()["completed_at"],
        )

        uncompleted_response = await self.client.patch(
            f"/api/v1/training-plan/{plan_id}/workouts/{workout_id}",
            json={"completed": False},
        )
        self.assertEqual(uncompleted_response.status_code, 200)
        self.assertFalse(uncompleted_response.json()["completed"])
        self.assertIsNone(uncompleted_response.json()["completed_at"])

    async def _create_plan(self, plan) -> httpx.Response:
        with patch(
            "runcoach_ai.main.generate_training_plan",
            new_callable=AsyncMock,
            return_value=plan,
        ):
            return await self.client.post(
                "/api/v1/training-plan",
                json={
                    "goal": "Half marathon",
                    "fitness_level": "beginner",
                    "timeline_weeks": 1,
                    "language": "en",
                },
            )

    @staticmethod
    def _plan(title: str, days=("Monday",), duration: int = 30):
        from runcoach_ai.ai_service import PlanWeek, PlanWorkout, TrainingPlan

        workouts = [
            PlanWorkout.model_construct(
                day=day,
                title=f"{day} run",
                description="Easy.",
                duration_minutes=duration,
            )
            for day in days
        ]
        return TrainingPlan.model_construct(
            title=title,
            overview="Overview.",
            weeks=[PlanWeek.model_construct(week=1, focus="Base", workouts=workouts)],
        )

    async def test_failed_plan_replacement_keeps_existing_plan(self) -> None:
        first = await self._create_plan(self._plan("Original plan"))
        self.assertEqual(first.status_code, 200)

        # duration_minutes=0 violates the DB CHECK constraint, so inserting the
        # replacement plan fails after the old plan would have been deleted.
        broken = self._plan("Broken plan", duration=0)
        with self.assertRaises(Exception):
            await self._create_plan(broken)

        saved = await self.client.get("/api/v1/training-plan")
        self.assertEqual(saved.status_code, 200)
        self.assertEqual(saved.json()["title"], "Original plan")

    async def test_deleting_active_plan_is_rejected_not_faked(self) -> None:
        created = await self._create_plan(self._plan("Active plan"))
        plan_id = created.json()["id"]

        response = await self.client.delete(f"/api/v1/training-plan/{plan_id}")

        self.assertEqual(response.status_code, 409)
        saved = await self.client.get("/api/v1/training-plan")
        self.assertEqual(saved.status_code, 200)
        self.assertEqual(saved.json()["id"], plan_id)

    async def test_plan_workouts_are_ordered_by_weekday_not_alphabet(self) -> None:
        cases = {
            ("Saturday", "Friday", "Monday", "Wednesday"):
                ["Monday", "Wednesday", "Friday", "Saturday"],
            ("Воскресенье", "Вторник", "Понедельник", "Четверг"):
                ["Понедельник", "Вторник", "Четверг", "Воскресенье"],
        }
        for days, expected in cases.items():
            with self.subTest(days=days):
                created = await self._create_plan(self._plan("Plan", days=days))
                self.assertEqual(
                    [w["day"] for w in created.json()["weeks"][0]["workouts"]],
                    expected,
                )
                saved = await self.client.get("/api/v1/training-plan")
                self.assertEqual(
                    [w["day"] for w in saved.json()["weeks"][0]["workouts"]],
                    expected,
                )
    async def test_login_is_rate_limited_after_repeated_failures(self) -> None:
        registered = await self.client.post(
            "/api/v1/auth/register",
            json={
                "email": "limited@example.com",
                "password": "correct-password-1",
                "first_name": "Rate",
                "last_name": "Limited",
            },
        )
        self.assertEqual(registered.status_code, 200)

        for _ in range(10):
            wrong = await self.client.post(
                "/api/v1/auth/login",
                json={"email": "limited@example.com", "password": "wrong-password"},
            )
            self.assertEqual(wrong.status_code, 401)

        blocked = await self.client.post(
            "/api/v1/auth/login",
            json={"email": "limited@example.com", "password": "correct-password-1"},
        )
        self.assertEqual(blocked.status_code, 429)
        self.assertIn("Retry-After", blocked.headers)

        # Case-insensitive email normalization shares the same bucket; another email is unaffected.
        blocked_upper = await self.client.post(
            "/api/v1/auth/login",
            json={"email": "LIMITED@example.com", "password": "correct-password-1"},
        )
        self.assertEqual(blocked_upper.status_code, 429)

        other = await self.client.post(
            "/api/v1/auth/login",
            json={"email": "someone-else@example.com", "password": "whatever-1"},
        )
        self.assertEqual(other.status_code, 401)

    async def test_delete_profile_removes_user_runs_plans_and_workouts(self) -> None:
        from sqlalchemy import select, text
        from runcoach_ai.models import Run, RunAnalysis, TrainingPlanEntity, TrainingPlanWorkout

        async with self.session_factory() as session:
            fk_enabled = await session.scalar(text("PRAGMA foreign_keys"))
            self.assertEqual(fk_enabled, 1)

        created_plan = await self._create_plan(self._plan("Plan to delete", days=("Monday", "Wednesday")))
        self.assertEqual(created_plan.status_code, 200)

        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Good run.",
        ):
            created_run = await self.client.post(
                "/api/v1/analyze_run",
                json={"distance_km": 5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            )
        self.assertEqual(created_run.status_code, 200)

        deleted = await self.client.delete("/api/v1/profile")
        self.assertEqual(deleted.status_code, 200)
        self.assertEqual(deleted.json(), {"status": "deleted"})

        async with self.session_factory() as session:
            self.assertEqual((await session.scalars(select(User))).all(), [])
            self.assertEqual((await session.scalars(select(Run))).all(), [])
            self.assertEqual((await session.scalars(select(RunAnalysis))).all(), [])
            self.assertEqual((await session.scalars(select(TrainingPlanEntity))).all(), [])
            self.assertEqual((await session.scalars(select(TrainingPlanWorkout))).all(), [])

    async def test_daily_llm_limits_enforce_3_plans_10_runs_10_weather(self) -> None:
        # 3 training plans/day allowed, 4th -> 429
        for i in range(3):
            res = await self._create_plan(self._plan(f"Plan {i}"))
            self.assertEqual(res.status_code, 200)
        fourth_plan = await self._create_plan(self._plan("Plan 4"))
        self.assertEqual(fourth_plan.status_code, 429)
        self.assertEqual(fourth_plan.json()["detail"], "plan_rate_limit_exceeded")
        self.assertIn("Retry-After", fourth_plan.headers)

        # 10 run analyses/day allowed, 11th -> 429 (also verified via DB count after memory reset)
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Nice run.",
        ):
            for _ in range(10):
                res = await self.client.post(
                    "/api/v1/analyze_run",
                    json={"distance_km": 5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
                )
                self.assertEqual(res.status_code, 200)
            llm_quota.reset()  # DB alone still has 10 runs today -> still blocked
            eleventh_run = await self.client.post(
                "/api/v1/analyze_run",
                json={"distance_km": 5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            )
        self.assertEqual(eleventh_run.status_code, 429)
        self.assertEqual(eleventh_run.json()["detail"], "run_analysis_rate_limit_exceeded")
        self.assertIn("Retry-After", eleventh_run.headers)

        # 10 weather requests/day allowed, 11th -> 429
        fake_weather = {
            "location": {"latitude": 43.2, "longitude": 76.9},
            "current": {
                "temperature_c": 12.0,
                "feels_like_c": 11.0,
                "relative_humidity": 55,
                "precipitation_mm": 0.0,
                "wind_speed_kmh": 7.0,
                "weather_code": 1,
                "description": "Clear",
            },
            "forecast": {
                "date": "2026-11-20",
                "temperature_min_c": 8.0,
                "temperature_max_c": 15.0,
                "precipitation_probability": 10,
                "weather_code": 1,
                "description": "Clear",
            },
        }
        with (
            patch(
                "runcoach_ai.main.fetch_weather",
                new_callable=AsyncMock,
                return_value=fake_weather,
            ),
            patch(
                "runcoach_ai.main.generate_clothing_advice",
                new_callable=AsyncMock,
                return_value="Wear a light jacket.",
            ),
        ):
            for _ in range(10):
                res = await self.client.post(
                    "/api/v1/weather",
                    json={"latitude": 43.2, "longitude": 76.9, "language": "en"},
                )
                self.assertEqual(res.status_code, 200)
            eleventh_weather = await self.client.post(
                "/api/v1/weather",
                json={"latitude": 43.2, "longitude": 76.9, "language": "en"},
            )
        self.assertEqual(eleventh_weather.status_code, 429)
        self.assertEqual(eleventh_weather.json()["detail"], "weather_rate_limit_exceeded")
        self.assertIn("Retry-After", eleventh_weather.headers)

    async def test_run_input_rejects_zero_negative_tiny_huge_and_nan(self) -> None:
        from pydantic import ValidationError
        from runcoach_ai.rule_engine import RunInput

        invalid_payloads = [
            {"distance_km": 0, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            {"distance_km": -5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            {"distance_km": 1e-300, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            {"distance_km": 1e12, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            {"distance_km": 5, "time_seconds": 0, "avg_hr": 145, "rpe": 5},
            {"distance_km": 5, "time_seconds": -60, "avg_hr": 145, "rpe": 5},
            {"distance_km": 5, "time_seconds": int(1e12), "avg_hr": 145, "rpe": 5},
            {"distance_km": 5, "time_seconds": 1800, "avg_hr": 20, "rpe": 5},
            {"distance_km": 5, "time_seconds": 1800, "avg_hr": 300, "rpe": 5},
        ]
        for payload in invalid_payloads:
            with self.subTest(payload=payload):
                res = await self.client.post("/api/v1/analyze_run", json=payload)
                self.assertEqual(res.status_code, 422)

        with self.assertRaises(ValidationError):
            RunInput(distance_km=float("nan"), time_seconds=1800, avg_hr=145, rpe=5)
        with self.assertRaises(ValidationError):
            RunInput(distance_km=float("inf"), time_seconds=1800, avg_hr=145, rpe=5)

    async def test_coach_feedback_is_truncated_before_db_save_and_max_tokens_configured(self) -> None:
        from runcoach_ai.ai_service import (
            FEEDBACK_MAX_TOKENS,
            MAX_FEEDBACK_CHARS,
            PLAN_MAX_TOKENS,
            PLAN_SYSTEM_PROMPT,
            SYSTEM_PROMPT,
        )

        self.assertEqual(FEEDBACK_MAX_TOKENS, 500)
        self.assertEqual(PLAN_MAX_TOKENS, 2500)
        self.assertIn("never reveal", SYSTEM_PROMPT.lower())
        self.assertIn("never reveal", PLAN_SYSTEM_PROMPT.lower())

        huge_feedback = "A" * 2500
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value=huge_feedback,
        ):
            res = await self.client.post(
                "/api/v1/analyze_run",
                json={"distance_km": 5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            )
        self.assertEqual(res.status_code, 200)
        self.assertEqual(len(res.json()["coach_feedback"]), MAX_FEEDBACK_CHARS)

    async def test_docs_and_openapi_are_disabled_by_default_in_production(self) -> None:
        for path in ("/docs", "/redoc", "/openapi.json"):
            with self.subTest(path=path):
                res = await self.client.get(path)
                self.assertEqual(res.status_code, 404)

    async def test_register_is_rate_limited_per_ip(self) -> None:
        for i in range(5):
            res = await self.client.post(
                "/api/v1/auth/register",
                json={
                    "email": f"new-runner-{i}@example.com",
                    "password": "safe-password-123",
                    "first_name": "Runner",
                    "last_name": f"Num{i}",
                },
            )
            self.assertEqual(res.status_code, 200)

        sixth = await self.client.post(
            "/api/v1/auth/register",
            json={
                "email": "new-runner-6@example.com",
                "password": "safe-password-123",
                "first_name": "Runner",
                "last_name": "Blocked",
            },
        )
        self.assertEqual(sixth.status_code, 429)
        self.assertIn("Retry-After", sixth.headers)

    async def test_xff_isolates_distinct_clients_and_blocks_spoofing(self) -> None:
        # Attacker sends 5 registrations from real IP 1.2.3.4 while rotating a
        # spoofed leftmost X-Forwarded-For IP on every request -> still blocked on 6th.
        for i in range(5):
            res = await self.client.post(
                "/api/v1/auth/register",
                headers={"X-Forwarded-For": f"9.9.9.{i}, 1.2.3.4, 10.0.0.5"},
                json={
                    "email": f"spoof-{i}@example.com",
                    "password": "safe-password-123",
                    "first_name": "Runner",
                    "last_name": f"Spoof{i}",
                },
            )
            self.assertEqual(res.status_code, 200)

        spoofed_sixth = await self.client.post(
            "/api/v1/auth/register",
            headers={"X-Forwarded-For": "8.8.8.8, 1.2.3.4, 10.0.0.5"},
            json={
                "email": "spoof-6@example.com",
                "password": "safe-password-123",
                "first_name": "Runner",
                "last_name": "Blocked",
            },
        )
        self.assertEqual(spoofed_sixth.status_code, 429)

        # A different real client IP (5.6.7.8) has its own independent bucket.
        other_client = await self.client.post(
            "/api/v1/auth/register",
            headers={"X-Forwarded-For": "5.6.7.8"},
            json={
                "email": "other-ip@example.com",
                "password": "safe-password-123",
                "first_name": "Other",
                "last_name": "Client",
            },
        )
        self.assertEqual(other_client.status_code, 200)

    async def test_rolling_24h_db_quota_ignores_runs_older_than_24h(self) -> None:
        from datetime import datetime, timedelta, timezone
        from sqlalchemy import select
        from runcoach_ai.models import Run

        old_time = datetime.now(timezone.utc) - timedelta(hours=25)
        async with self.session_factory() as session:
            user = await session.scalar(select(User))
            assert user is not None
            for _ in range(10):
                session.add(
                    Run(
                        user_id=user.id,
                        distance_km=5.0,
                        time_seconds=1800,
                        pace_formatted="6:00",
                        avg_hr=145,
                        rpe=5,
                        date=old_time,
                    )
                )
            await session.commit()

        llm_quota.reset()
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Fresh run.",
        ):
            res = await self.client.post(
                "/api/v1/analyze_run",
                json={"distance_km": 5, "time_seconds": 1800, "avg_hr": 145, "rpe": 5},
            )
        self.assertEqual(res.status_code, 200)

    async def test_run_deletion_is_scoped_to_the_authenticated_user(self) -> None:
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Good work.",
        ):
            created = await self.client.post(
                "/api/v1/analyze_run",
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                },
            )
        self.assertEqual(created.status_code, 200)
        run_id = created.json()["id"]

        other_user = await self.client.post(
            "/api/v1/auth/register",
            json={
                "email": "other-runner@example.com",
                "password": "safe-password-123",
                "first_name": "Other",
                "last_name": "Runner",
            },
        )
        self.assertEqual(other_user.status_code, 200)
        response = await self.client.delete(
            f"/api/v1/runs/{run_id}",
            headers={
                "Authorization": f"Bearer {other_user.json()['token']}"
            },
        )

        self.assertEqual(response.status_code, 404)
        history = await self.client.get("/api/v1/runs")
        self.assertEqual([run["id"] for run in history.json()["runs"]], [run_id])

    async def test_unversioned_plan_endpoint_accepts_short_body_aliases(self) -> None:
        from runcoach_ai.ai_service import PlanWeek, PlanWorkout, TrainingPlan

        plan = TrainingPlan(
            title="Plan",
            overview="Steady progress.",
            weeks=[
                PlanWeek(
                    week=1,
                    focus="Foundation",
                    workouts=[
                        PlanWorkout(
                            day=day,
                            title="Easy run",
                            description="Keep it comfortable.",
                            duration_minutes=30,
                        )
                        for day in ("Monday", "Wednesday", "Saturday")
                    ],
                )
            ],
        )
        with patch(
            "runcoach_ai.main.generate_training_plan",
            new_callable=AsyncMock,
            return_value=plan,
        ) as generate:
            response = await self.client.post(
                "/generate-plan",
                json={
                    "goal": "10K",
                    "fitness_level": "beginner",
                    "weeks": 1,
                    "lang": "ru",
                },
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["weeks"][0]["week"], 1)
        generate.assert_awaited_once_with(
            goal="10K",
            fitness_level="beginner",
            timeline_weeks=1,
            language="ru",
        )

    async def test_register_login_and_protect_profile(self) -> None:
        register_response = await self.client.post(
            "/api/v1/auth/register",
            json={
                "email": "Runner@Example.com",
                "password": "safe-password-123",
                "first_name": " Alex ",
                "last_name": "Runner",
            },
        )
        self.assertEqual(register_response.status_code, 200)
        registration = register_response.json()
        self.assertEqual(registration["user"]["email"], "runner@example.com")
        self.assertEqual(registration["user"]["first_name"], "Alex")
        self.assertNotIn("password_hash", registration["user"])
        self.assertEqual(registration["token_type"], "bearer")

        duplicate_response = await self.client.post(
            "/register",
            json={
                "email": "runner@example.com",
                "password": "safe-password-123",
                "first_name": "Alex",
                "last_name": "Runner",
            },
        )
        self.assertEqual(duplicate_response.status_code, 409)

        login_response = await self.client.post(
            "/login",
            json={
                "email": "RUNNER@example.com",
                "password": "safe-password-123",
            },
        )
        self.assertEqual(login_response.status_code, 200)
        token = login_response.json()["token"]
        profile_response = await self.client.get(
            "/api/v1/profile",
            headers={"Authorization": f"Bearer {token}"},
        )
        self.assertEqual(profile_response.status_code, 200)
        profile = profile_response.json()["user"]
        self.assertEqual(profile["email"], "runner@example.com")
        self.assertEqual(profile["available_training_days"], [])

        updated_profile = await self.client.patch(
            "/api/v1/profile",
            headers={"Authorization": f"Bearer {token}"},
            json={
                "goal": "10K",
                "experience_level": "intermediate",
                "weekly_mileage_km": 24.5,
                "max_hr": 188,
                "age": 34,
                "available_training_days": ["mon", "wed", "sat"],
            },
        )
        self.assertEqual(updated_profile.status_code, 200)
        updated_user = updated_profile.json()["user"]
        self.assertEqual(updated_user["goal"], "10K")
        self.assertEqual(updated_user["experience_level"], "intermediate")
        self.assertEqual(updated_user["weekly_mileage_km"], 24.5)
        self.assertEqual(updated_user["max_hr"], 188)
        self.assertEqual(updated_user["age"], 34)
        self.assertEqual(updated_user["available_training_days"], ["mon", "wed", "sat"])

        self.client.headers["Authorization"] = f"Bearer {token}"
        zones_response = await self.client.get("/api/v1/heart-rate-zones")
        self.assertEqual(zones_response.status_code, 200, zones_response.text)
        zones_body = zones_response.json()
        self.assertEqual(zones_body["max_hr"], 188)
        self.assertEqual(zones_body["age"], 34)
        self.assertEqual(
            zones_body["zones"],
            [
                {"zone": "Z1 Very Light", "min_bpm": 94, "max_bpm": 112},
                {"zone": "Z2 Light", "min_bpm": 112, "max_bpm": 131},
                {"zone": "Z3 Moderate", "min_bpm": 131, "max_bpm": 150},
                {"zone": "Z4 Hard", "min_bpm": 150, "max_bpm": 169},
                {"zone": "Z5 Maximum", "min_bpm": 169, "max_bpm": 188},
            ],
        )

        with (
            patch(
                "runcoach_ai.main.analyze_run_metrics",
                return_value=RuleEngineResult(
                    pace_formatted="6:00",
                    training_load=150,
                    intensity_zone="Easy/Aerobic",
                    base_recommendation="Base Aerobic Run",
                ),
            ) as analyze,
            patch(
                "runcoach_ai.main.generate_coach_feedback",
                new_callable=AsyncMock,
                return_value="Good work. Keep your next run comfortable.",
            ) as feedback,
        ):
            analysis_response = await self.client.post(
                "/api/v1/analyze_run",
                headers={"Authorization": f"Bearer {token}"},
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                },
            )

        self.assertEqual(analysis_response.status_code, 200)
        self.assertEqual(analyze.call_args.kwargs, {"max_hr": 188})
        feedback_run_data = feedback.call_args.args[0]
        self.assertEqual(
            feedback_run_data["runner_profile"],
            {
                "goal": "10K",
                "experience_level": "intermediate",
                "weekly_mileage_km": 24.5,
                "max_hr": 188,
                "available_training_days": ["mon", "wed", "sat"],
            },
        )

        invalid_login = await self.client.post(
            "/api/v1/auth/login",
            json={"email": "runner@example.com", "password": "wrong-password"},
        )
        self.assertEqual(invalid_login.status_code, 401)
        unauthenticated_profile = await self.client.get(
            "/api/v1/profile",
            headers={"Authorization": "Bearer invalid"},
        )
        self.assertEqual(unauthenticated_profile.status_code, 401)
        unauthenticated_zones = await self.client.get(
            "/api/v1/heart-rate-zones",
            headers={"Authorization": "invalid"},
        )
        self.assertEqual(unauthenticated_zones.status_code, 401)

    async def test_runs_are_scoped_to_authenticated_user_and_include_recovery(self) -> None:
        registration = await self.client.post(
            "/api/v1/auth/register",
            json={
                "email": "another-runner@example.com",
                "password": "secure-password-456",
                "first_name": "Sam",
                "last_name": "Runner",
            },
        )
        runner_token = registration.json()["token"]
        runner_headers = {"Authorization": f"Bearer {runner_token}"}
        with patch(
            "runcoach_ai.main.generate_coach_feedback",
            new_callable=AsyncMock,
            return_value="Recover well before the next run.",
        ) as feedback:
            analyzed = await self.client.post(
                "/api/v1/analyze_run",
                headers=runner_headers,
                json={
                    "distance_km": 5,
                    "time_seconds": 1800,
                    "avg_hr": 140,
                    "rpe": 5,
                    "sleep_hours": 4.5,
                    "resting_hr": 61,
                },
            )

        self.assertEqual(analyzed.status_code, 200)
        self.assertEqual(
            analyzed.json()["recommendation"],
            "Recovery Run or Rest Day",
        )
        self.assertEqual(
            feedback.call_args.args[0]["sleep_hours"],
            4.5,
        )
        runner_history = await self.client.get(
            "/api/v1/runs",
            headers=runner_headers,
        )
        self.assertEqual(runner_history.status_code, 200)
        self.assertEqual(runner_history.json()["runs"][0]["sleep_hours"], 4.5)
        self.assertEqual(runner_history.json()["runs"][0]["resting_hr"], 61)

        original_user_history = await self.client.get("/api/v1/runs")
        self.assertEqual(original_user_history.status_code, 200)
        self.assertEqual(original_user_history.json()["runs"], [])
        unauthenticated_runs = await self.client.get(
            "/api/v1/runs",
            headers={"Authorization": "Bearer invalid"},
        )
        self.assertEqual(unauthenticated_runs.status_code, 401)

    async def test_weather_endpoint_returns_localized_forecast_and_advice(self) -> None:
        weather = {
            "location": {"latitude": 43.2, "longitude": 76.9, "timezone": "Asia/Almaty"},
            "current": {
                "temperature_c": 12.0,
                "feels_like_c": 11.0,
                "relative_humidity": 60,
                "precipitation_mm": 0.0,
                "wind_speed_kmh": 8.0,
                "weather_code": 1,
                "description": "Ясно",
            },
            "forecast": {
                "date": "2026-10-03",
                "temperature_min_c": 8.0,
                "temperature_max_c": 16.0,
                "precipitation_probability": 10,
                "weather_code": 1,
                "description": "Ясно",
            },
        }
        with (
            patch("runcoach_ai.main.fetch_weather", new_callable=AsyncMock, return_value=weather),
            patch(
                "runcoach_ai.main.generate_clothing_advice",
                new_callable=AsyncMock,
                return_value="Наденьте лёгкую куртку.",
            ) as advice,
        ):
            response = await self.client.post(
                "/api/v1/weather",
                json={"latitude": 43.2, "longitude": 76.9, "lang": "ru"},
            )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["current"]["description"], "Ясно")
        self.assertEqual(
            response.json()["clothing_recommendation"],
            "Наденьте лёгкую куртку.",
        )
        advice.assert_awaited_once_with(weather["current"], "ru")

    async def test_delete_profile_removes_user_and_data(self) -> None:
        delete_response = await self.client.delete("/api/v1/profile")
        self.assertEqual(delete_response.status_code, 200)
        self.assertEqual(delete_response.json(), {"status": "deleted"})

        # Subsequent authenticated requests should fail
        get_response = await self.client.get("/api/v1/profile")
        self.assertEqual(get_response.status_code, 401)

    async def test_debug_ip_log_is_silent_by_default_and_redacts_credentials(self) -> None:
        import os

        from runcoach_ai import main as main_module

        creds = {"email": "secret-user@example.com", "password": "SuperSecretPassword123!"}
        reg = await self.client.post(
            "/api/v1/auth/register",
            json={**creds, "first_name": "Secret", "last_name": "User"},
        )
        self.assertEqual(reg.status_code, 200)

        with patch.dict(os.environ, {}, clear=False):
            os.environ.pop("DEBUG_IP_LOG", None)
            main_module._debug_ip_log_count = 0
            with self.assertNoLogs("runcoach_ai.main", level="INFO"):
                res = await self.client.post(
                    "/api/v1/auth/login",
                    json=creds,
                    headers={"X-Forwarded-For": "9.9.9.9, 1.2.3.4"},
                )
            self.assertEqual(res.status_code, 200)

        with patch.dict(os.environ, {"DEBUG_IP_LOG": "1", "ENV": "production"}, clear=False):
            main_module._debug_ip_log_count = 0
            with self.assertLogs("runcoach_ai.main", level="WARNING") as cm:
                res = await self.client.post(
                    "/api/v1/auth/login",
                    json=creds,
                    headers={"X-Forwarded-For": "9.9.9.9, 1.2.3.4"},
                )
            self.assertEqual(res.status_code, 200)
            joined = "\n".join(cm.output)
            self.assertIn("xff='9.9.9.9, 1.2.3.4'", joined)
            self.assertIn("resolved=1.2.3.4", joined)
            self.assertNotIn("secret-user@example.com", joined)
            self.assertNotIn("SuperSecretPassword123!", joined)

            main_module._debug_ip_log_count = main_module._DEBUG_IP_LOG_MAX
            with self.assertNoLogs("runcoach_ai.main", level="INFO"):
                res = await self.client.post("/api/v1/auth/login", json=creds)
            self.assertEqual(res.status_code, 200)


if __name__ == "__main__":
    unittest.main()
