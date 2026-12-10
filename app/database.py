"""Database adapter for local SQLite development and managed PostgreSQL deployments."""
from contextlib import contextmanager
import sqlite3
from pathlib import Path
from .config import settings


SCHEMA = (
    """CREATE TABLE IF NOT EXISTS content_items (
        id TEXT PRIMARY KEY, title TEXT NOT NULL, premise TEXT NOT NULL DEFAULT '',
        script TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'idea',
        target_date TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT NOT NULL)""",
    """CREATE TABLE IF NOT EXISTS media_assets (
        file_path TEXT PRIMARY KEY, name TEXT NOT NULL, media_type TEXT NOT NULL,
        size_bytes BIGINT NOT NULL, created_at TEXT NOT NULL)""",
    """CREATE TABLE IF NOT EXISTS app_secrets (
        secret_key TEXT PRIMARY KEY, secret_value TEXT NOT NULL, updated_at TEXT NOT NULL)""",
)


def execute(db, query, params=()):
    if not isinstance(db, sqlite3.Connection):
        query = query.replace("?", "%s")
    return db.execute(query, params)


@contextmanager
def connection():
    """Yield a transaction-ready connection and initialize the small app schema."""
    if settings.database_url:
        import psycopg
        from psycopg.rows import dict_row
        url = settings.database_url.replace("postgres://", "postgresql://", 1)
        db = psycopg.connect(url, row_factory=dict_row, connect_timeout=10)
    else:
        path = Path(settings.database_file)
        path.parent.mkdir(parents=True, exist_ok=True)
        db = sqlite3.connect(path, timeout=15)
        db.row_factory = sqlite3.Row
        db.execute("PRAGMA busy_timeout=15000")
        db.execute("PRAGMA journal_mode=WAL")
        db.execute("PRAGMA synchronous=FULL")
    try:
        for statement in SCHEMA:
            execute(db, statement)
        db.commit()
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def database_backend():
    return "postgresql" if settings.database_url else "sqlite"


def save_secret(key, value, updated_at):
    with connection() as db:
        execute(
            db,
            """INSERT INTO app_secrets(secret_key,secret_value,updated_at)
               VALUES(?,?,?) ON CONFLICT(secret_key) DO UPDATE SET
               secret_value=excluded.secret_value, updated_at=excluded.updated_at""",
            (key, value, updated_at),
        )


def load_secret(key):
    with connection() as db:
        row = execute(
            db, "SELECT secret_value FROM app_secrets WHERE secret_key=?", (key,)
        ).fetchone()
        return row["secret_value"] if row else None
