"""Persistent metadata index for uploaded image and audio assets."""
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from .config import settings


@contextmanager
def _connect():
    path = Path(settings.database_file)
    path.parent.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(path, timeout=15)
    # Match the content planner's database settings: concurrent readers can
    # proceed during writes, and SQLite waits briefly for transient write locks.
    db.execute("PRAGMA busy_timeout=15000")
    db.execute("PRAGMA journal_mode=WAL")
    db.execute("PRAGMA synchronous=FULL")
    db.row_factory = sqlite3.Row
    db.execute("""CREATE TABLE IF NOT EXISTS media_assets (
        file_path TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        media_type TEXT NOT NULL,
        size_bytes INTEGER NOT NULL,
        created_at TEXT NOT NULL
    )""")
    db.commit()
    try:
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def register_asset(file_path, name, media_type, size_bytes):
    path = Path(file_path).resolve()
    root = Path(settings.upload_dir).resolve()
    if not path.is_relative_to(root) or not path.is_file():
        raise ValueError("Asset must be an existing file inside the upload directory.")
    if not isinstance(name, str) or not name.strip() or len(name) > 255:
        raise ValueError("Asset name must contain 1 to 255 characters.")
    if not isinstance(media_type, str) or len(media_type) > 100:
        raise ValueError("Invalid media type.")
    if not isinstance(size_bytes, int) or size_bytes <= 0:
        raise ValueError("Invalid asset size.")
    created = datetime.now(timezone.utc).isoformat()
    with _connect() as db:
        db.execute(
            "INSERT OR REPLACE INTO media_assets VALUES(?,?,?,?,?)",
            (str(path), name.strip(), media_type, size_bytes, created),
        )
    return {"file_path": str(path), "name": name.strip(),
            "media_type": media_type, "size_bytes": size_bytes,
            "created_at": created}


def delete_asset(file_path):
    if not isinstance(file_path, str) or not file_path.strip():
        raise ValueError("Asset file path is required.")
    root = Path(settings.upload_dir).resolve()
    path = Path(file_path).resolve()
    if not path.is_relative_to(root) or path == root:
        raise ValueError("Asset must be inside the upload directory.")
    if not path.is_file():
        raise FileNotFoundError("Asset not found.")
    with _connect() as db:
        db.execute("DELETE FROM media_assets WHERE file_path = ?", (str(path),))
    path.unlink()
    return {"deleted": True, "file_path": str(path)}


def list_assets():
    root = Path(settings.upload_dir).resolve()
    with _connect() as db:
        rows = db.execute(
            "SELECT file_path,name,media_type,size_bytes,created_at "
            "FROM media_assets ORDER BY created_at DESC"
        ).fetchall()
    result = []
    for row in rows:
        path = Path(row["file_path"]).resolve()
        if path.is_relative_to(root) and path.is_file():
            item = dict(row)
            result.append(item)
    return result
