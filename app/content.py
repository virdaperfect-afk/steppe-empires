import sqlite3, uuid
from contextlib import contextmanager
from datetime import date, datetime, timezone
from pathlib import Path
from .config import settings

STATUSES = {"idea", "script", "ready", "archived"}


def validate_target_date(value):
    if not value:
        return
    try:
        parsed = date.fromisoformat(value)
    except (TypeError, ValueError):
        raise ValueError("target_date must be a real calendar date in YYYY-MM-DD format.")
    if parsed.isoformat() != value:
        raise ValueError("target_date must use YYYY-MM-DD.")


@contextmanager
def connect():
    path = Path(settings.database_file)
    path.parent.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(path, timeout=15)
    # WAL allows dashboard reads while another request writes. FULL keeps
    # committed transactions durable; busy_timeout makes brief write bursts wait.
    db.execute("PRAGMA busy_timeout=15000")
    db.execute("PRAGMA journal_mode=WAL")
    db.execute("PRAGMA synchronous=FULL")
    db.row_factory = sqlite3.Row
    db.execute("""CREATE TABLE IF NOT EXISTS content_items (
        id TEXT PRIMARY KEY, title TEXT NOT NULL, premise TEXT NOT NULL DEFAULT '',
        script TEXT NOT NULL DEFAULT '', status TEXT NOT NULL DEFAULT 'idea',
        target_date TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT NOT NULL)""")
    db.commit()
    try:
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def create_content_item(title, premise="", target_date=""):
    title = (title or "").strip()
    if not title or len(title) > 160:
        raise ValueError("Title must contain 1 to 160 characters.")
    if len(premise) > 5000:
        raise ValueError("Premise is too long (maximum 5000 characters).")
    validate_target_date(target_date)
    now, item_id = datetime.now(timezone.utc).isoformat(), uuid.uuid4().hex[:12]
    with connect() as db:
        db.execute("INSERT INTO content_items VALUES(?,?,?,?,?,?,?,?)",
                   (item_id, title, premise, "", "idea", target_date, now, now))
        return dict(db.execute("SELECT * FROM content_items WHERE id=?", (item_id,)).fetchone())


def list_content_items(status=None, limit=30):
    if status and status not in STATUSES:
        raise ValueError("Unknown status. Use idea, script, ready, or archived.")
    limit = max(1, min(int(limit), 100))
    with connect() as db:
        sql, args = (
            ("SELECT * FROM content_items WHERE status=? ORDER BY updated_at DESC LIMIT ?", (status, limit))
            if status else
            ("SELECT * FROM content_items ORDER BY updated_at DESC LIMIT ?", (limit,))
        )
        return [dict(row) for row in db.execute(sql, args).fetchall()]


def update_content_item(item_id, status=None, script=None, title=None, premise=None, target_date=None):
    if not item_id or len(item_id) > 32:
        raise ValueError("Invalid content item ID.")
    changes = {}
    if status is not None:
        if status not in STATUSES:
            raise ValueError("Unknown status. Use idea, script, ready, or archived.")
        changes["status"] = status
    if script is not None:
        if len(script) > 30000:
            raise ValueError("Script is too long (maximum 30000 characters).")
        changes["script"] = script
    if title is not None:
        title = title.strip()
        if not title or len(title) > 160:
            raise ValueError("Title must contain 1 to 160 characters.")
        changes["title"] = title
    if premise is not None:
        if len(premise) > 5000:
            raise ValueError("Premise is too long (maximum 5000 characters).")
        changes["premise"] = premise
    if target_date is not None:
        validate_target_date(target_date)
        changes["target_date"] = target_date
    if not changes:
        raise ValueError("At least one field must be provided.")
    changes["updated_at"] = datetime.now(timezone.utc).isoformat()
    with connect() as db:
        existing = db.execute("SELECT script FROM content_items WHERE id=?", (item_id,)).fetchone()
        if existing is None:
            return {"updated": False, "reason": "not_found", "id": item_id}
        effective_script = changes.get("script", existing["script"])
        if changes.get("status") == "ready" and not effective_script.strip():
            raise ValueError("A non-empty script is required before marking a plan ready for human review.")
        cur = db.execute(
            "UPDATE content_items SET " + ", ".join(k + "=?" for k in changes) + " WHERE id=?",
            list(changes.values()) + [item_id],
        )
        if not cur.rowcount:
            return {"updated": False, "reason": "not_found", "id": item_id}
        return {"updated": True, "item": dict(db.execute(
            "SELECT * FROM content_items WHERE id=?", (item_id,)
        ).fetchone())}
