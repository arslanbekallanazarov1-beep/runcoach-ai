import os

from sqlalchemy import event, inspect, make_url, text
from sqlalchemy.engine import Connection
from sqlalchemy.ext.asyncio import AsyncEngine, AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase


def normalize_database_url(database_url: str) -> str:
    """Select async drivers for common cloud-provided database URLs.

    Compatible with:
    - postgresql:// / postgres:// (automatically converted to postgresql+asyncpg://)
    - postgresql+asyncpg:// (kept as is)
    - sqlite:// (converted to sqlite+aiosqlite://)
    - sqlite+aiosqlite:// (kept as is)
    """
    raw = (database_url or "").strip()
    default_url = "sqlite+aiosqlite:///./runcoach.db"
    if not raw or "your-database-url" in raw:
        return default_url
    try:
        url = make_url(raw)
        if url.drivername in {"postgres", "postgresql", "postgresql+psycopg2"}:
            url = url.set(drivername="postgresql+asyncpg")
        elif url.drivername == "sqlite":
            url = url.set(drivername="sqlite+aiosqlite")
        return url.render_as_string(hide_password=False)
    except Exception:
        return default_url


def enable_sqlite_foreign_keys(target_engine: AsyncEngine, database_url: str = "") -> None:
    """Ensure SQLite enforces ON DELETE CASCADE and handles concurrent access."""
    is_memory = ":memory:" in database_url

    @event.listens_for(target_engine.sync_engine, "connect")
    def _set_sqlite_pragma(dbapi_connection, _connection_record) -> None:
        cursor = dbapi_connection.cursor()
        try:
            cursor.execute("PRAGMA foreign_keys=ON")
            cursor.execute("PRAGMA busy_timeout=5000")
            if not is_memory:
                cursor.execute("PRAGMA journal_mode=WAL")
                cursor.execute("PRAGMA synchronous=NORMAL")
        finally:
            cursor.close()


def build_engine_kwargs(database_url: str) -> dict[str, object]:
    """Return SQLAlchemy engine options tuned for production concurrency."""
    kwargs: dict[str, object] = {"pool_pre_ping": True}
    if not database_url.startswith("sqlite"):
        kwargs.update(
            {
                "pool_size": max(1, int(os.getenv("DB_POOL_SIZE", "10"))),
                "max_overflow": max(0, int(os.getenv("DB_MAX_OVERFLOW", "20"))),
                "pool_recycle": max(60, int(os.getenv("DB_POOL_RECYCLE", "300"))),
                "pool_timeout": max(5, int(os.getenv("DB_POOL_TIMEOUT", "30"))),
            }
        )
    return kwargs


DATABASE_URL = normalize_database_url(
    os.getenv("DATABASE_URL") or "sqlite+aiosqlite:///./runcoach.db"
)
engine = create_async_engine(DATABASE_URL, **build_engine_kwargs(DATABASE_URL))
if DATABASE_URL.startswith("sqlite"):
    enable_sqlite_foreign_keys(engine, DATABASE_URL)
SessionLocal = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)


class Base(DeclarativeBase):
    pass


def add_missing_run_columns(connection: Connection) -> None:
    """Add profile and run columns to databases created by earlier MVP versions."""
    inspector = inspect(connection)
    tables = set(inspector.get_table_names())

    if "training_plan_workouts" in tables:
        workout_columns = {
            column["name"]
            for column in inspector.get_columns("training_plan_workouts")
        }
        if "week_focus" not in workout_columns:
            connection.execute(
                text(
                    "ALTER TABLE training_plan_workouts "
                    "ADD COLUMN week_focus VARCHAR(200)"
                )
            )

    if "users" in tables:
        user_columns = {column["name"] for column in inspector.get_columns("users")}
        user_additions = {
            "password_hash": "VARCHAR(255)",
            "first_name": "VARCHAR(50)",
            "last_name": "VARCHAR(50)",
            "goal": "VARCHAR(80)",
            "experience_level": "VARCHAR(40)",
            "weekly_mileage_km": "FLOAT",
            "max_hr": "INTEGER",
            "age": "INTEGER",
            "available_training_days": "VARCHAR(80)",
            "is_active": "BOOLEAN NOT NULL DEFAULT TRUE",
        }
        for column, definition in user_additions.items():
            if column not in user_columns:
                connection.execute(
                    text(f"ALTER TABLE users ADD COLUMN {column} {definition}")
                )

    if "runs" not in inspector.get_table_names():
        return

    run_columns = {column["name"] for column in inspector.get_columns("runs")}
    run_additions = {
        "pace_formatted": "VARCHAR(10)",
        "sleep_hours": "FLOAT",
        "resting_hr": "INTEGER",
    }
    for column, definition in run_additions.items():
        if column not in run_columns:
            connection.execute(
                text(f"ALTER TABLE runs ADD COLUMN {column} {definition}")
            )

    if "run_analyses" in tables:
        analysis_columns = {
            column["name"] for column in inspector.get_columns("run_analyses")
        }
        if "base_recommendation" not in analysis_columns:
            connection.execute(
                text("ALTER TABLE run_analyses ADD COLUMN base_recommendation VARCHAR(100)")
            )

    if "training_plans" not in tables:
        connection.execute(
            text(
                """
                CREATE TABLE training_plans (
                    id VARCHAR(36) PRIMARY KEY,
                    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
                    title VARCHAR(160) NOT NULL,
                    overview VARCHAR(1000) NOT NULL,
                    status VARCHAR(20) NOT NULL DEFAULT 'active',
                    current_week INTEGER NOT NULL DEFAULT 1,
                    language VARCHAR(5) NOT NULL DEFAULT 'en',
                    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
                    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
                )
                """
            )
        )
        if "training_plan_workouts" not in tables:
            connection.execute(
                text(
                    """
                    CREATE TABLE training_plan_workouts (
                        id VARCHAR(36) PRIMARY KEY,
                        plan_id VARCHAR(36) NOT NULL REFERENCES training_plans(id) ON DELETE CASCADE,
                        week_number INTEGER NOT NULL CHECK (week_number >= 1),
                        week_focus VARCHAR(200),
                        day_of_week VARCHAR(40) NOT NULL,
                        title VARCHAR(100) NOT NULL,
                        description VARCHAR(500) NOT NULL,
                        duration_minutes INTEGER NOT NULL CHECK (duration_minutes >= 1),
                        completed_at TIMESTAMP WITH TIME ZONE
                    )
                    """
                )
            )
