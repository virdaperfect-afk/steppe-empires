"""Persistent metadata index for uploaded image and audio assets."""
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from .config import settings
from .database import connection as db_connection, execute
from .object_storage import enabled as object_storage_enabled, is_remote, store_file, delete_file


@contextmanager
def _connect():
    with db_connection() as db:
        yield db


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
    stored_path = store_file(str(path), prefix="media") if object_storage_enabled() else str(path)
    try:
        with _connect() as db:
            execute(db,
                """INSERT INTO media_assets VALUES(?,?,?,?,?) ON CONFLICT(file_path) DO UPDATE SET
                   name=excluded.name, media_type=excluded.media_type,
                   size_bytes=excluded.size_bytes, created_at=excluded.created_at""",
                (stored_path, name.strip(), media_type, size_bytes, created),
            )
    except Exception:
        if is_remote(stored_path):
            delete_file(stored_path)
        raise
    if is_remote(stored_path):
        path.unlink(missing_ok=True)
    return {"file_path": stored_path, "name": name.strip(),
            "media_type": media_type, "size_bytes": size_bytes,
            "created_at": created}


def delete_asset(file_path):
    if not isinstance(file_path, str) or not file_path.strip():
        raise ValueError("Asset file path is required.")
    if is_remote(file_path):
        with _connect() as db:
            row = execute(db, "SELECT file_path FROM media_assets WHERE file_path=?", (file_path,)).fetchone()
            if row is None:
                raise FileNotFoundError("Asset not found in library.")
            delete_file(file_path)
            execute(db, "DELETE FROM media_assets WHERE file_path=?", (file_path,))
        return {"deleted": True, "file_path": file_path}
    root = Path(settings.upload_dir).resolve()
    path = Path(file_path).resolve()
    if not path.is_relative_to(root) or path == root:
        raise ValueError("Asset must be inside the upload directory.")
    if not path.is_file():
        raise FileNotFoundError("Asset not found.")
    with _connect() as db:
        execute(db, "DELETE FROM media_assets WHERE file_path=?", (str(path),))
    path.unlink()
    return {"deleted": True, "file_path": str(path)}


def list_assets():
    root = Path(settings.upload_dir).resolve()
    with _connect() as db:
        rows = execute(db, 
            "SELECT file_path,name,media_type,size_bytes,created_at "
            "FROM media_assets ORDER BY created_at DESC"
        ).fetchall()
    result = []
    for row in rows:
        identifier = row["file_path"]
        if is_remote(identifier):
            result.append(dict(row))
            continue
        path = Path(identifier).resolve()
        if path.is_relative_to(root) and path.is_file():
            result.append(dict(row))
    return result
