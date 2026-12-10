from contextlib import asynccontextmanager
from datetime import datetime, timezone
import ipaddress
import logging
import os
import re
from typing import AsyncIterator, Literal
from uuid import UUID

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
import httpx
from pydantic import AliasChoices, BaseModel, Field, field_validator
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from .ai_service import (
    AIServiceUnavailable,
    TrainingPlan,
    generate_clothing_advice,
    generate_coach_feedback,
    generate_training_plan,
    localize_analysis_labels,
    set_shared_http_client as set_ai_http_client,
)
from .auth_service import (
    create_access_token,
    decode_access_token,
    hash_password,
    hash_password_async,
    validate_secret_key,
    verify_password,
    verify_password_async,
)
from .database import Base, SessionLocal, add_missing_run_columns, engine
from .models import Run, RunAnalysis, TrainingPlanEntity, TrainingPlanWorkout, User
from .heart_rate import calculate_heart_rate_zones
from .llm_quota import (
    DAILY_ANALYZE_LIMIT,
    DAILY_PLAN_LIMIT,
    DAILY_WEATHER_LIMIT,
    llm_quota,
)
from .login_limiter import ip_rate_limiter, login_limiter
from .rule_engine import RunInput, analyze_run_metrics
from .weather_service import (
    fetch_weather,
    set_shared_http_client as set_weather_http_client,
)


bearer_scheme = HTTPBearer(auto_error=False)
logger = logging.getLogger(__name__)
_DEBUG_IP_LOG_MAX = 20
_debug_ip_log_count = 0


class TrainingPlanRequest(BaseModel):
    goal: str = Field(min_length=2, max_length=160)
    fitness_level: str = Field(min_length=2, max_length=80)
    timeline_weeks: int = Field(
        ge=1,
        le=52,
        validation_alias=AliasChoices("timeline_weeks", "weeks"),
    )
    language: Literal["en", "ru"] = Field(
        default="en",
        validation_alias=AliasChoices("language", "lang"),
    )


class RegisterRequest(BaseModel):
    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=8, max_length=128)
    first_name: str = Field(min_length=1, max_length=50)
    last_name: str = Field(min_length=1, max_length=50)

    @field_validator("email")
    @classmethod
    def validate_email(cls, value: str) -> str:
        email = value.strip().lower()
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            raise ValueError("Enter a valid email address.")
        return email

    @field_validator("first_name", "last_name")
    @classmethod
    def trim_name(cls, value: str) -> str:
        name = value.strip()
        if not name:
            raise ValueError("Name cannot be blank.")
        return name


class LoginRequest(BaseModel):
    email: str = Field(min_length=3, max_length=255)
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        email = value.strip().lower()
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            raise ValueError("Enter a valid email address.")
        return email


class WeatherRequest(BaseModel):
    latitude: float = Field(ge=-90, le=90, allow_inf_nan=False)
    longitude: float = Field(ge=-180, le=180, allow_inf_nan=False)
    language: Literal["en", "ru"] = Field(
        default="en",
        validation_alias=AliasChoices("language", "lang"),
    )


class CreateTrainingPlanRequest(BaseModel):
    goal: str = Field(min_length=2, max_length=160)
    fitness_level: str = Field(min_length=2, max_length=80)
    timeline_weeks: int = Field(
        ge=1,
        le=52,
        validation_alias=AliasChoices("timeline_weeks", "weeks"),
    )
    language: Literal["en", "ru"] = Field(
        default="en",
        validation_alias=AliasChoices("language", "lang"),
    )


class WorkoutCompletionUpdate(BaseModel):
    completed: bool
    completed_at: datetime | None = None

    @field_validator("completed_at")
    @classmethod
    def normalize_completion_time(cls, value: datetime | None) -> datetime | None:
        if value is None:
            return None
        if value.tzinfo is None:
            return value.replace(tzinfo=timezone.utc)
        return value.astimezone(timezone.utc)


class WorkoutCompletionResponse(BaseModel):
    status: Literal["updated"]
    workout_id: UUID
    completed: bool
    completed_at: datetime | None


class StoredPlanWorkout(BaseModel):
    id: UUID
    day: str
    title: str
    description: str
    duration_minutes: int
    completed: bool
    completed_at: datetime | None


class StoredPlanWeek(BaseModel):
    week: int
    focus: str
    workouts: list[StoredPlanWorkout]


class StoredTrainingPlan(BaseModel):
    id: UUID
    title: str
    overview: str
    weeks: list[StoredPlanWeek]


class ProfileUpdateRequest(BaseModel):
    first_name: str | None = Field(default=None, min_length=1, max_length=50)
    last_name: str | None = Field(default=None, min_length=1, max_length=50)
    goal: str | None = Field(default=None, min_length=2, max_length=80)
    experience_level: Literal["beginner", "intermediate", "advanced"] | None = None
    weekly_mileage_km: float | None = Field(default=None, ge=0, le=300, allow_inf_nan=False)
    max_hr: int | None = Field(default=None, ge=120, le=240)
    age: int | None = Field(default=None, ge=10, le=120)
    available_training_days: list[
        Literal["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
    ] | None = Field(default=None, min_length=1, max_length=7)

    @field_validator("first_name", "last_name", "goal")
    @classmethod
    def trim_optional_text(cls, value: str | None) -> str | None:
        if value is None:
            return None
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("Value cannot be blank.")
        return trimmed

    @field_validator("available_training_days")
    @classmethod
    def deduplicate_training_days(
        cls,
        value: list[str] | None,
    ) -> list[str] | None:
        if value is None:
            return None
        deduplicated = list(dict.fromkeys(value))
        if not deduplicated:
            raise ValueError("Choose at least one training day.")
        return deduplicated


async def get_session() -> AsyncIterator[AsyncSession]:
    async with SessionLocal() as session:
        yield session


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    session: AsyncSession = Depends(get_session),
) -> User:
    if credentials is None:
        raise HTTPException(status_code=401, detail="Authentication required.")
    payload = decode_access_token(credentials.credentials)
    if payload is None:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired access token.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    try:
        user_id = UUID(payload["sub"])
    except ValueError as error:
        raise HTTPException(status_code=401, detail="Invalid access token.") from error
    user = await session.get(User, user_id)
    if user is None or not user.is_active:
        raise HTTPException(status_code=401, detail="User account is unavailable.")
    return user


@asynccontextmanager
async def lifespan(_: FastAPI) -> AsyncIterator[None]:
    validate_secret_key()
    async with engine.begin() as connection:
        await connection.run_sync(Base.metadata.create_all)
        await connection.run_sync(add_missing_run_columns)
    http_client = httpx.AsyncClient(
        limits=httpx.Limits(max_connections=100, max_keepalive_connections=20),
    )
    set_ai_http_client(http_client)
    set_weather_http_client(http_client)
    try:
        yield
    finally:
        set_ai_http_client(None)
        set_weather_http_client(None)
        await http_client.aclose()
        await engine.dispose()


def _allowed_cors_origins() -> list[str]:
    configured = os.getenv("CORS_ALLOW_ORIGINS")
    if configured:
        return [origin.strip() for origin in configured.split(",") if origin.strip()]
    return [
        "http://localhost:3000",
        "http://localhost:5173",
        "http://localhost:8000",
        "http://127.0.0.1:3000",
        "http://127.0.0.1:5173",
        "http://127.0.0.1:8000",
    ]


_IS_PRODUCTION = os.getenv("ENV", "production").strip().lower() == "production"

app = FastAPI(
    title="RunCoach AI",
    lifespan=lifespan,
    docs_url=None if _IS_PRODUCTION else "/docs",
    redoc_url=None if _IS_PRODUCTION else "/redoc",
    openapi_url=None if _IS_PRODUCTION else "/openapi.json",
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=_allowed_cors_origins(),
    allow_origin_regex=r"^https?://(?:localhost|127\.0\.0\.1)(?::\d+)?$",
    allow_methods=["*"],
    allow_headers=["*"],
)


_TRUSTED_PROXY_NETWORKS = (
    ipaddress.ip_network("10.0.0.0/8"),
    ipaddress.ip_network("172.16.0.0/12"),
    ipaddress.ip_network("192.168.0.0/16"),
    ipaddress.ip_network("100.64.0.0/10"),  # CGNAT / Render internal proxy range
    ipaddress.ip_network("127.0.0.0/8"),
    ipaddress.ip_network("::1/128"),
)


def _is_trusted_proxy(host: str) -> bool:
    try:
        addr = ipaddress.ip_address(host.strip())
    except ValueError:
        return False
    return any(addr in net for net in _TRUSTED_PROXY_NETWORKS)


def _extract_client_ip(request: Request) -> str:
    """Return real client IP behind Render proxy without trusting spoofed headers.

    - Outside production (ENV != 'production'): always use request.client.host.
    - In production: only inspect X-Forwarded-For when the direct peer is a
      trusted private/loopback proxy, and pick the rightmost non-proxy IP
      (walking right-to-left) so a client-prepended fake IP is ignored.
    """
    direct_ip = request.client.host if request.client else "unknown"
    is_prod = os.getenv("ENV", "production").strip().lower() == "production"
    if not is_prod or not _is_trusted_proxy(direct_ip):
        return direct_ip

    xff = request.headers.get("x-forwarded-for")
    if not xff:
        return direct_ip

    for raw_hop in reversed(xff.split(",")):
        hop = raw_hop.strip()
        if not hop:
            continue
        try:
            ipaddress.ip_address(hop)
        except ValueError:
            continue
        if not _is_trusted_proxy(hop):
            return hop
    return direct_ip


def _enforce_ip_rate_limit(
    request: Request,
    bucket: str,
    *,
    max_requests: int,
    window_seconds: float,
    detail: str = "Too many requests. Please try again later.",
) -> None:
    client_ip = _extract_client_ip(request)
    retry_after = ip_rate_limiter.check_and_record(
        f"{bucket}:{client_ip}",
        max_requests=max_requests,
        window_seconds=window_seconds,
    )
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail=detail,
            headers={"Retry-After": str(retry_after)},
        )


@app.get("/")
async def root() -> dict[str, str]:
    return {"message": "RunCoach AI API"}


@app.post("/api/v1/analyze_run")
@app.post("/api/v1/runs")
async def analyze_run(
    data: RunInput,
    request: Request,
    lang: Literal["en", "ru"] = Query(default="en"),
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, object]:
    _enforce_ip_rate_limit(
        request,
        "analyze_run",
        max_requests=30,
        window_seconds=3600,
        detail="run_analysis_rate_limit_exceeded",
    )
    today_runs = await session.scalar(
        select(func.count(Run.id)).where(
            Run.user_id == user.id,
            Run.date >= llm_quota.rolling_24h_cutoff(),
        )
    ) or 0
    retry_after = llm_quota.check_and_consume(
        str(user.id), "analyze_run", DAILY_ANALYZE_LIMIT, db_count=int(today_runs)
    )
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail="run_analysis_rate_limit_exceeded",
            headers={"Retry-After": str(retry_after)},
        )
    engine_result = analyze_run_metrics(data, max_hr=user.max_hr or 195)
    run_data = data.model_dump(exclude_none=True)
    profile_context = _profile_payload(user)
    runner_profile = {
        key: value
        for key, value in profile_context.items()
        if key
        in {
            "goal",
            "experience_level",
            "weekly_mileage_km",
            "max_hr",
            "available_training_days",
        }
        and value is not None
        and value != []
    }
    if runner_profile:
        run_data["runner_profile"] = runner_profile
    engine_metrics = engine_result.model_dump()
    coach_feedback = (await generate_coach_feedback(run_data, engine_metrics, lang))[:1000]
    localized_intensity, localized_recommendation = localize_analysis_labels(
        engine_result.intensity_zone,
        engine_result.base_recommendation,
        lang,
    )

    run = Run(
        user_id=user.id,
        distance_km=data.distance_km,
        time_seconds=data.time_seconds,
        pace_formatted=engine_result.pace_formatted,
        avg_hr=data.avg_hr,
        rpe=data.rpe,
        sleep_hours=data.sleep_hours,
        resting_hr=data.resting_hr,
        date=datetime.now(timezone.utc),
    )
    session.add(run)
    await session.flush()
    session.add(
        RunAnalysis(
            run_id=run.id,
            training_load=engine_result.training_load,
            intensity_zone=engine_result.intensity_zone,
            base_recommendation=engine_result.base_recommendation,
            ai_explanation=coach_feedback,
        )
    )
    await session.commit()

    return {
        "id": str(run.id),
        "date": run.date.isoformat(),
        "status": "success",
        "metrics": {
            "pace": engine_result.pace_formatted,
            "training_load": engine_result.training_load,
            "intensity_zone": localized_intensity,
        },
        "recommendation": localized_recommendation,
        "coach_feedback": coach_feedback,
    }


@app.post("/api/v1/generate-plan", response_model=TrainingPlan)
@app.post("/generate-plan", response_model=TrainingPlan, include_in_schema=False)
async def generate_plan_legacy(
    data: TrainingPlanRequest,
    request: Request,
    lang: Literal["en", "ru"] | None = Query(default=None),
    session: AsyncSession = Depends(get_session),
    _current_user: User = Depends(get_current_user),
) -> TrainingPlan:
    _enforce_ip_rate_limit(
        request,
        "training_plan",
        max_requests=10,
        window_seconds=3600,
        detail="plan_rate_limit_exceeded",
    )
    today_plans = await session.scalar(
        select(func.count(TrainingPlanEntity.id)).where(
            TrainingPlanEntity.user_id == _current_user.id,
            TrainingPlanEntity.created_at >= llm_quota.rolling_24h_cutoff(),
        )
    ) or 0
    retry_after = llm_quota.check_and_consume(
        str(_current_user.id),
        "training_plan",
        DAILY_PLAN_LIMIT,
        db_count=int(today_plans),
    )
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail="plan_rate_limit_exceeded",
            headers={"Retry-After": str(retry_after)},
        )
    try:
        return await generate_training_plan(
            goal=data.goal,
            fitness_level=data.fitness_level,
            timeline_weeks=data.timeline_weeks,
            language=lang or data.language,
        )
    except AIServiceUnavailable as error:
        raise HTTPException(
            status_code=503,
            detail=error.code,
        ) from error


@app.post("/api/v1/auth/register")
@app.post("/register")
async def register(
    data: RegisterRequest,
    request: Request,
    session: AsyncSession = Depends(get_session),
) -> dict[str, object]:
    _enforce_ip_rate_limit(
        request,
        "register",
        max_requests=5,
        window_seconds=3600,
        detail="Too many registration attempts. Try again later.",
    )
    existing_user = await session.scalar(select(User).where(User.email == data.email))
    if existing_user is not None:
        raise HTTPException(status_code=409, detail="An account with this email already exists.")
    password_hash = await hash_password_async(data.password)
    user = User(
        email=data.email,
        password_hash=password_hash,
        first_name=data.first_name,
        last_name=data.last_name,
    )
    session.add(user)
    try:
        await session.commit()
    except IntegrityError as error:
        await session.rollback()
        raise HTTPException(
            status_code=409,
            detail="An account with this email already exists.",
        ) from error
    await session.refresh(user)
    return _authentication_response(user)


def _log_debug_ip(request: Request, resolved_ip: str) -> None:
    """Temporary diagnostic IP logging (DEBUG_IP_LOG=1, max 20 lines/process)."""
    global _debug_ip_log_count
    if os.getenv("DEBUG_IP_LOG") != "1" or _debug_ip_log_count >= _DEBUG_IP_LOG_MAX:
        return
    _debug_ip_log_count += 1
    direct_ip = request.client.host if request.client else "unknown"
    xff = request.headers.get("x-forwarded-for")
    logger.warning(
        "DEBUG_IP_LOG [%d/%d] direct=%s xff=%r resolved=%s",
        _debug_ip_log_count,
        _DEBUG_IP_LOG_MAX,
        direct_ip,
        xff,
        resolved_ip,
    )


@app.post("/api/v1/auth/login")
@app.post("/login")
async def login(
    data: LoginRequest,
    request: Request,
    session: AsyncSession = Depends(get_session),
) -> dict[str, object]:
    _log_debug_ip(request, _extract_client_ip(request))
    _enforce_ip_rate_limit(
        request,
        "login",
        max_requests=30,
        window_seconds=15 * 60,
        detail="Too many failed login attempts. Try again later.",
    )
    # Keyed by normalized email only (IP-based limiting deferred until Render's
    # X-Forwarded-For chain is verified).
    limiter_key = data.email
    retry_after = login_limiter.retry_after(limiter_key)
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail="Too many failed login attempts. Try again later.",
            headers={"Retry-After": str(retry_after)},
        )
    user = await session.scalar(select(User).where(User.email == data.email))
    is_valid = (
        user is not None
        and user.password_hash is not None
        and user.is_active
        and await verify_password_async(data.password, user.password_hash)
    )
    if not is_valid:
        login_limiter.record_failure(limiter_key)
        raise HTTPException(status_code=401, detail="Email or password is incorrect.")
    login_limiter.reset(limiter_key)
    return _authentication_response(user)


@app.get("/api/v1/profile")
async def get_profile(user: User = Depends(get_current_user)) -> dict[str, object]:
    return {"user": _profile_payload(user)}


@app.patch("/api/v1/profile")
async def update_profile(
    data: ProfileUpdateRequest,
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, object]:
    updates = data.model_dump(exclude_unset=True)
    if "available_training_days" in updates:
        days = updates.pop("available_training_days")
        user.available_training_days = ",".join(days) if days is not None else None
    for key, value in updates.items():
        setattr(user, key, value)
    session.add(user)
    await session.commit()
    await session.refresh(user)
    return {"user": _profile_payload(user)}


@app.delete("/api/v1/profile")
async def delete_profile(
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, str]:
    """Delete current user account and all associated data (Google Play requirement)."""
    # Delete plan workouts and training plans explicitly so no orphans remain
    # even on SQLite databases where bulk DELETE bypasses ORM cascades.
    plan_ids_subquery = select(TrainingPlanEntity.id).where(
        TrainingPlanEntity.user_id == user.id
    )
    await session.execute(
        delete(TrainingPlanWorkout).where(
            TrainingPlanWorkout.plan_id.in_(plan_ids_subquery)
        )
    )
    await session.execute(
        delete(TrainingPlanEntity).where(TrainingPlanEntity.user_id == user.id)
    )
    await session.delete(user)
    await session.commit()
    return {"status": "deleted"}


@app.post("/api/v1/training-plan", response_model=StoredTrainingPlan)
async def create_training_plan(
    data: CreateTrainingPlanRequest,
    request: Request,
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> StoredTrainingPlan:
    """Generate and save a personalized training plan for the user.

    Any existing active plan is replaced with the new one.
    """
    _enforce_ip_rate_limit(
        request,
        "training_plan",
        max_requests=10,
        window_seconds=3600,
        detail="plan_rate_limit_exceeded",
    )
    today_plans = await session.scalar(
        select(func.count(TrainingPlanEntity.id)).where(
            TrainingPlanEntity.user_id == user.id,
            TrainingPlanEntity.created_at >= llm_quota.rolling_24h_cutoff(),
        )
    ) or 0
    retry_after = llm_quota.check_and_consume(
        str(user.id), "training_plan", DAILY_PLAN_LIMIT, db_count=int(today_plans)
    )
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail="plan_rate_limit_exceeded",
            headers={"Retry-After": str(retry_after)},
        )
    try:
        ai_plan = await generate_training_plan(
            goal=data.goal,
            fitness_level=data.fitness_level,
            timeline_weeks=data.timeline_weeks,
            language=data.language,
        )
    except AIServiceUnavailable as error:
        raise HTTPException(
            status_code=503,
            detail=error.code,
        ) from error

    stmt = select(TrainingPlanEntity).where(
        TrainingPlanEntity.user_id == user.id,
        TrainingPlanEntity.status == "active",
    )
    existing_plan = await session.scalar(stmt)
    if existing_plan is not None:
        await session.execute(
            delete(TrainingPlanWorkout).where(
                TrainingPlanWorkout.plan_id == existing_plan.id
            )
        )
        await session.delete(existing_plan)
        # No commit here: deleting the old plan and inserting the new one must be
        # a single transaction, otherwise a failed insert leaves the user with no plan.
        await session.flush()

    plan_entity = TrainingPlanEntity(
        user_id=user.id,
        title=ai_plan.title,
        overview=ai_plan.overview,
        status="active",
        current_week=1,
        language=data.language,
    )
    session.add(plan_entity)
    await session.flush()

    for week in ai_plan.weeks:
        for workout in week.workouts:
            workout_entity = TrainingPlanWorkout(
                plan_id=plan_entity.id,
                week_number=week.week,
                week_focus=week.focus,
                day_of_week=workout.day,
                title=workout.title,
                description=workout.description,
                duration_minutes=workout.duration_minutes,
                completed_at=None,
            )
            session.add(workout_entity)

    await session.commit()
    await session.refresh(plan_entity)

    workout_stmt = (
        select(TrainingPlanWorkout)
        .where(TrainingPlanWorkout.plan_id == plan_entity.id)
        .order_by(
            TrainingPlanWorkout.week_number,
            TrainingPlanWorkout.day_of_week,
        )
    )
    workouts = list((await session.execute(workout_stmt)).scalars().all())
    return _stored_plan_payload(plan_entity, workouts)


_WEEKDAY_NAMES: tuple[tuple[str, ...], ...] = (
    ("monday", "mon", "понедельник", "пн"),
    ("tuesday", "tue", "вторник", "вт"),
    ("wednesday", "wed", "среда", "ср"),
    ("thursday", "thu", "четверг", "чт"),
    ("friday", "fri", "пятница", "пт"),
    ("saturday", "sat", "суббота", "сб"),
    ("sunday", "sun", "воскресенье", "вс"),
)
_WEEKDAY_INDEX = {
    name: index for index, names in enumerate(_WEEKDAY_NAMES) for name in names
}


def _weekday_sort_key(day: str) -> int:
    """Calendar position of a day name (en/ru); unknown labels go last."""
    return _WEEKDAY_INDEX.get(day.strip().lower(), len(_WEEKDAY_NAMES))


def _stored_plan_payload(
    plan: TrainingPlanEntity,
    workouts: list[TrainingPlanWorkout],
) -> StoredTrainingPlan:
    weeks_dict: dict[int, list[TrainingPlanWorkout]] = {}
    for workout in workouts:
        weeks_dict.setdefault(workout.week_number, []).append(workout)

    def completion_timestamp(workout: TrainingPlanWorkout) -> datetime | None:
        completed_at = workout.completed_at
        if completed_at is not None and completed_at.tzinfo is None:
            return completed_at.replace(tzinfo=timezone.utc)
        return completed_at

    return StoredTrainingPlan(
        id=plan.id,
        title=plan.title,
        overview=plan.overview,
        weeks=[
            StoredPlanWeek(
                week=week_num,
                focus=workouts_list[0].week_focus
                or f"Week {week_num} Focus",
                workouts=[
                    StoredPlanWorkout(
                        id=workout.id,
                        day=workout.day_of_week,
                        title=workout.title,
                        description=workout.description,
                        duration_minutes=workout.duration_minutes,
                        completed=workout.completed_at is not None,
                        completed_at=completion_timestamp(workout),
                    )
                    for workout in sorted(
                        workouts_list,
                        key=lambda item: _weekday_sort_key(item.day_of_week),
                    )
                ],
            )
            for week_num, workouts_list in sorted(weeks_dict.items())
        ],
    )


@app.get("/api/v1/training-plan", response_model=StoredTrainingPlan)
async def get_training_plan(
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> StoredTrainingPlan:
    """Get the current active training plan for the authenticated user."""
    stmt = select(TrainingPlanEntity).where(
        TrainingPlanEntity.user_id == user.id,
        TrainingPlanEntity.status == "active",
    )
    plan = await session.scalar(stmt)
    if plan is None:
        raise HTTPException(status_code=404, detail="No active training plan found.")

    workout_stmt = (
        select(TrainingPlanWorkout)
        .where(TrainingPlanWorkout.plan_id == plan.id)
        .order_by(
            TrainingPlanWorkout.week_number,
            TrainingPlanWorkout.day_of_week,
        )
    )
    workouts = list((await session.execute(workout_stmt)).scalars().all())
    return _stored_plan_payload(plan, workouts)


@app.patch(
    "/api/v1/training-plan/{plan_id}/workouts/{workout_id}",
    response_model=WorkoutCompletionResponse,
)
async def update_workout_completion(
    plan_id: UUID,
    workout_id: UUID,
    update: WorkoutCompletionUpdate,
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> WorkoutCompletionResponse:
    """Update the completion status of a workout."""
    stmt = select(TrainingPlanWorkout).join(TrainingPlanEntity).where(
        TrainingPlanWorkout.id == workout_id,
        TrainingPlanWorkout.plan_id == plan_id,
        TrainingPlanEntity.user_id == user.id,
    )
    workout = await session.scalar(stmt)
    if workout is None:
        raise HTTPException(status_code=404, detail="Workout not found.")

    workout.completed_at = (
        update.completed_at or datetime.now(timezone.utc)
        if update.completed
        else None
    )
    await session.commit()

    return WorkoutCompletionResponse(
        status="updated",
        workout_id=workout_id,
        completed=workout.completed_at is not None,
        completed_at=workout.completed_at,
    )


@app.delete("/api/v1/training-plan/{plan_id}")
async def delete_training_plan(
    plan_id: UUID,
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, str]:
    """Delete an inactive training plan."""
    stmt = select(TrainingPlanEntity).where(
        TrainingPlanEntity.id == plan_id,
        TrainingPlanEntity.user_id == user.id,
    )
    plan = await session.scalar(stmt)
    if plan is None:
        raise HTTPException(status_code=404, detail="Training plan not found.")

    if plan.status == "active":
        raise HTTPException(
            status_code=409,
            detail="Active training plan cannot be deleted. Create a new plan to replace it.",
        )

    await session.delete(plan)
    await session.commit()
    return {"status": "deleted"}


@app.get("/api/v1/heart-rate-zones")
async def get_heart_rate_zones(
    user: User = Depends(get_current_user),
) -> dict[str, object]:
    """Calculate and return heart rate zones Z1-Z5 for the current user."""
    if user.max_hr is None:
        raise HTTPException(
            status_code=400,
            detail="Maximum heart rate not set. Please update your profile with max_hr.",
        )

    try:
        zones = calculate_heart_rate_zones(user.max_hr)
        return {
            "max_hr": user.max_hr,
            "age": user.age,
            "zones": [
                {
                    "zone": zone.zone,
                    "min_bpm": zone.min_bpm,
                    "max_bpm": zone.max_bpm,
                }
                for zone in zones
            ],
        }
    except ValueError as error:
        raise HTTPException(status_code=400, detail=str(error))


def _authentication_response(user: User) -> dict[str, object]:
    return {
        "user": _profile_payload(user),
        "token": create_access_token(str(user.id), user.email),
        "token_type": "bearer",
    }


def _profile_payload(user: User) -> dict[str, object]:
    return {
        "id": str(user.id),
        "email": user.email,
        "first_name": user.first_name,
        "last_name": user.last_name,
        "goal": user.goal,
        "experience_level": user.experience_level,
        "weekly_mileage_km": user.weekly_mileage_km,
        "max_hr": user.max_hr,
        "age": user.age,
        "available_training_days": _training_days(user.available_training_days),
    }


def _training_days(value: str | None) -> list[str]:
    if not value:
        return []
    return [day for day in value.split(",") if day]


@app.post("/api/v1/weather")
async def current_weather(
    data: WeatherRequest,
    request: Request,
    _current_user: User = Depends(get_current_user),
) -> dict[str, object]:
    _enforce_ip_rate_limit(
        request,
        "weather",
        max_requests=30,
        window_seconds=3600,
        detail="weather_rate_limit_exceeded",
    )
    retry_after = llm_quota.check_and_consume(
        str(_current_user.id), "weather", DAILY_WEATHER_LIMIT
    )
    if retry_after is not None:
        raise HTTPException(
            status_code=429,
            detail="weather_rate_limit_exceeded",
            headers={"Retry-After": str(retry_after)},
        )
    try:
        weather = await fetch_weather(data.latitude, data.longitude, data.language)
        advice = await generate_clothing_advice(weather["current"], data.language)
    except httpx.HTTPError as error:
        raise HTTPException(
            status_code=502,
            detail="The weather service is temporarily unavailable.",
        ) from error
    except (KeyError, IndexError, TypeError, ValueError) as error:
        raise HTTPException(
            status_code=502,
            detail="The weather service returned invalid data.",
        ) from error
    return {**weather, "clothing_recommendation": advice}


@app.get("/api/v1/runs")
async def list_runs(
    limit: int = Query(default=20, ge=1, le=100),
    lang: Literal["en", "ru"] = Query(default="en"),
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, list[dict[str, object]]]:
    statement = (
        select(Run, RunAnalysis)
        .outerjoin(RunAnalysis, RunAnalysis.run_id == Run.id)
        .where(Run.user_id == user.id)
        .order_by(Run.date.desc())
        .limit(limit)
    )
    records = (await session.execute(statement)).all()
    runs = []
    user_max_hr = user.max_hr or 195
    for run, analysis in records:
        if analysis is not None and analysis.base_recommendation and run.pace_formatted:
            pace = run.pace_formatted
            intensity = analysis.intensity_zone
            recommendation = analysis.base_recommendation
        else:
            metrics = analyze_run_metrics(
                RunInput(
                    distance_km=run.distance_km,
                    time_seconds=run.time_seconds,
                    avg_hr=run.avg_hr,
                    rpe=run.rpe,
                    sleep_hours=run.sleep_hours,
                    resting_hr=run.resting_hr,
                ),
                max_hr=user_max_hr,
            )
            pace = run.pace_formatted or metrics.pace_formatted
            intensity = analysis.intensity_zone if analysis else metrics.intensity_zone
            recommendation = (
                analysis.base_recommendation
                if (analysis and analysis.base_recommendation)
                else metrics.base_recommendation
            )
        localized_intensity, localized_recommendation = localize_analysis_labels(
            intensity,
            recommendation,
            lang,
        )
        runs.append(
            {
                "id": str(run.id),
                "date": run.date.isoformat(),
                "distance_km": run.distance_km,
                "time_seconds": run.time_seconds,
                "pace": pace,
                "avg_hr": run.avg_hr,
                "rpe": run.rpe,
                "sleep_hours": run.sleep_hours,
                "resting_hr": run.resting_hr,
                "training_load": analysis.training_load if analysis else None,
                "intensity_zone": localized_intensity,
                "recommendation": localized_recommendation,
                "coach_feedback": analysis.ai_explanation if analysis else None,
            }
        )
    return {
        "runs": runs,
    }


@app.delete("/api/v1/runs/{run_id}")
async def delete_run(
    run_id: UUID,
    session: AsyncSession = Depends(get_session),
    user: User = Depends(get_current_user),
) -> dict[str, str]:
    result = await session.execute(
        delete(Run).where(Run.id == run_id, Run.user_id == user.id)
    )
    if result.rowcount == 0:
        raise HTTPException(status_code=404, detail="Run not found.")
    await session.commit()
    return {"status": "deleted"}
