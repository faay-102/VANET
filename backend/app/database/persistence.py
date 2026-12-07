"""
TRAFFIX Persistent SQLite Relational Storage Layer.

Provides zero-configuration ACID relational persistence (`backend/vanet_data.db`)
for users, vehicles, emergency units, trust scores, predictions, alerts, accidents,
V2V logs, attack broadcasts, police reports, routes, and device tokens.

Every mutation to `PersistentDict` / `PersistentList` collections writes through
immediately to SQLite so all state survives FastAPI / Uvicorn restarts.
"""

from __future__ import annotations

import json
import os
import sqlite3
import threading
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional

BACKEND_DIR = Path(__file__).resolve().parents[2]
DB_PATH = Path(os.environ.get("VANET_SQLITE_PATH", str(BACKEND_DIR / "vanet_data.db")))

_DB_LOCK = threading.RLock()
_CONN: Optional[sqlite3.Connection] = None


def _utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def get_connection() -> sqlite3.Connection:
    """Returns the shared thread-safe SQLite connection and initializes schema if needed."""
    global _CONN
    with _DB_LOCK:
        if _CONN is None:
            DB_PATH.parent.mkdir(parents=True, exist_ok=True)
            conn = sqlite3.connect(str(DB_PATH), check_same_thread=False)
            conn.row_factory = sqlite3.Row
            conn.execute("PRAGMA journal_mode=WAL;")
            conn.execute("PRAGMA synchronous=NORMAL;")
            _init_schema(conn)
            _CONN = conn
        return _CONN


def _init_schema(conn: sqlite3.Connection) -> None:
    conn.executescript(
        """
        CREATE TABLE IF NOT EXISTS users (
            username TEXT PRIMARY KEY,
            email TEXT UNIQUE NOT NULL,
            full_name TEXT NOT NULL DEFAULT '',
            password_hash TEXT NOT NULL,
            role TEXT NOT NULL DEFAULT 'DRIVER',
            created_at TEXT NOT NULL
        );

        CREATE TABLE IF NOT EXISTS kv_records (
            collection TEXT NOT NULL,
            item_key TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            PRIMARY KEY (collection, item_key)
        );

        CREATE TABLE IF NOT EXISTS list_records (
            collection TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL,
            updated_at TEXT NOT NULL
        );
        """
    )
    conn.commit()


def _json_default(obj: Any) -> Any:
    if isinstance(obj, datetime):
        return obj.isoformat()
    return str(obj)


def _dumps(value: Any) -> str:
    return json.dumps(value, default=_json_default)


class _TrackedRecordDict(dict):
    """Nested dict proxy that flushes its parent collection key to SQLite on mutation."""

    def __init__(self, parent: "PersistentDict", item_key: str, initial: Dict[str, Any]):
        super().__init__(initial)
        self._parent = parent
        self._item_key = item_key

    def __setitem__(self, k: Any, v: Any) -> None:
        super().__setitem__(k, v)
        self._parent._persist_key(self._item_key, dict(self))

    def __delitem__(self, k: Any) -> None:
        super().__delitem__(k)
        self._parent._persist_key(self._item_key, dict(self))

    def update(self, *args: Any, **kwargs: Any) -> None:
        super().update(*args, **kwargs)
        self._parent._persist_key(self._item_key, dict(self))

    def pop(self, *args: Any) -> Any:
        val = super().pop(*args)
        self._parent._persist_key(self._item_key, dict(self))
        return val

    def setdefault(self, key: Any, default: Any = None) -> Any:
        existed = key in self
        val = super().setdefault(key, default)
        if not existed:
            self._parent._persist_key(self._item_key, dict(self))
        return val


class PersistentDict(dict):
    """Write-through SQLite-backed dictionary for named backend collections."""

    def __init__(self, collection: str, seed_data: Optional[Dict[str, Any]] = None):
        super().__init__()
        self._collection = collection
        self._load_or_seed(seed_data or {})

    def _wrap(self, key: str, value: Any) -> Any:
        if isinstance(value, dict) and not isinstance(value, _TrackedRecordDict):
            return _TrackedRecordDict(self, str(key), value)
        return value

    def _load_or_seed(self, seed_data: Dict[str, Any]) -> None:
        conn = get_connection()
        with _DB_LOCK:
            rows = conn.execute(
                "SELECT item_key, payload_json FROM kv_records WHERE collection = ?",
                (self._collection,),
            ).fetchall()
            if rows:
                for r in rows:
                    k = str(r["item_key"])
                    val = json.loads(r["payload_json"])
                    super().__setitem__(k, self._wrap(k, val))
            elif seed_data:
                for k, v in seed_data.items():
                    sk = str(k)
                    super().__setitem__(sk, self._wrap(sk, v))
                    self._persist_key(sk, v)

    def _persist_key(self, key: str, value: Any) -> None:
        conn = get_connection()
        with _DB_LOCK:
            conn.execute(
                """
                INSERT INTO kv_records (collection, item_key, payload_json, updated_at)
                VALUES (?, ?, ?, ?)
                ON CONFLICT(collection, item_key)
                DO UPDATE SET payload_json = excluded.payload_json, updated_at = excluded.updated_at
                """,
                (self._collection, str(key), _dumps(value), _utc_now()),
            )
            conn.commit()

    def _delete_key(self, key: str) -> None:
        conn = get_connection()
        with _DB_LOCK:
            conn.execute(
                "DELETE FROM kv_records WHERE collection = ? AND item_key = ?",
                (self._collection, str(key)),
            )
            conn.commit()

    def __setitem__(self, key: Any, value: Any) -> None:
        sk = str(key)
        wrapped = self._wrap(sk, value)
        super().__setitem__(sk, wrapped)
        self._persist_key(sk, dict(wrapped) if isinstance(wrapped, dict) else wrapped)

    def __delitem__(self, key: Any) -> None:
        sk = str(key)
        super().__delitem__(sk)
        self._delete_key(sk)

    def pop(self, key: Any, *args: Any) -> Any:
        sk = str(key)
        existed = sk in self
        val = super().pop(sk, *args)
        if existed:
            self._delete_key(sk)
        return val

    def update(self, *args: Any, **kwargs: Any) -> None:
        other = dict(*args, **kwargs)
        for k, v in other.items():
            self[k] = v

    def setdefault(self, key: Any, default: Any = None) -> Any:
        sk = str(key)
        if sk not in self:
            self[sk] = default
        return self[sk]

    def clear(self) -> None:
        super().clear()
        conn = get_connection()
        with _DB_LOCK:
            conn.execute("DELETE FROM kv_records WHERE collection = ?", (self._collection,))
            conn.commit()


class PersistentList(list):
    """Write-through SQLite-backed list for event logs, alerts, routes & tokens."""

    def __init__(
        self,
        collection: str,
        seed_data: Optional[List[Any]] = None,
        max_items: int = 500,
    ):
        super().__init__()
        self._collection = collection
        self._max_items = max_items
        self._load_or_seed(seed_data or [])

    def _load_or_seed(self, seed_data: List[Any]) -> None:
        conn = get_connection()
        with _DB_LOCK:
            row = conn.execute(
                "SELECT payload_json FROM list_records WHERE collection = ?",
                (self._collection,),
            ).fetchone()
            if row is not None:
                loaded = json.loads(row["payload_json"])
                if isinstance(loaded, list):
                    super().extend(loaded)
            elif seed_data:
                super().extend(seed_data)
                self._flush()

    def _flush(self) -> None:
        if len(self) > self._max_items:
            super().__delitem__(slice(self._max_items, None))
        conn = get_connection()
        with _DB_LOCK:
            conn.execute(
                """
                INSERT INTO list_records (collection, payload_json, updated_at)
                VALUES (?, ?, ?)
                ON CONFLICT(collection)
                DO UPDATE SET payload_json = excluded.payload_json, updated_at = excluded.updated_at
                """,
                (self._collection, _dumps(list(self)), _utc_now()),
            )
            conn.commit()

    def append(self, item: Any) -> None:
        super().append(item)
        self._flush()

    def insert(self, index: int, item: Any) -> None:
        super().insert(index, item)
        self._flush()

    def extend(self, iterable: Iterable[Any]) -> None:
        super().extend(iterable)
        self._flush()

    def pop(self, index: int = -1) -> Any:
        val = super().pop(index)
        self._flush()
        return val

    def remove(self, value: Any) -> None:
        super().remove(value)
        self._flush()

    def clear(self) -> None:
        super().clear()
        self._flush()

    def __setitem__(self, index: Any, value: Any) -> None:
        super().__setitem__(index, value)
        self._flush()

    def __delitem__(self, index: Any) -> None:
        super().__delitem__(index)
        self._flush()


# -----------------------------------------------------------------------------
# Relational User Account Queries (used by Real JWT Auth & RBAC)
# -----------------------------------------------------------------------------

def get_user_by_identifier(identifier: str) -> Optional[Dict[str, Any]]:
    """Looks up a user by case-insensitive username OR email."""
    ident = identifier.strip().lower()
    if not ident:
        return None
    conn = get_connection()
    with _DB_LOCK:
        row = conn.execute(
            """
            SELECT username, email, full_name, password_hash, role, created_at
            FROM users
            WHERE lower(username) = ? OR lower(email) = ?
            LIMIT 1
            """,
            (ident, ident),
        ).fetchone()
        return dict(row) if row else None


def create_user(
    *,
    username: str,
    email: str,
    full_name: str,
    password_hash: str,
    role: str = "DRIVER",
) -> Dict[str, Any]:
    created_at = _utc_now()
    norm_role = "ADMIN" if role.strip().upper() == "ADMIN" else "DRIVER"
    conn = get_connection()
    with _DB_LOCK:
        conn.execute(
            """
            INSERT INTO users (username, email, full_name, password_hash, role, created_at)
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (username.strip(), email.strip().lower(), full_name.strip(), password_hash, norm_role, created_at),
        )
        conn.commit()
    return {
        "username": username.strip(),
        "email": email.strip().lower(),
        "full_name": full_name.strip(),
        "role": norm_role,
        "created_at": created_at,
    }


def check_db_health() -> Dict[str, Any]:
    """Verifies live SQLite read/write connectivity and reports persisted record counts."""
    conn = get_connection()
    with _DB_LOCK:
        conn.execute("SELECT 1").fetchone()
        user_count = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]
        kv_rows = conn.execute(
            "SELECT collection, COUNT(*) AS cnt FROM kv_records GROUP BY collection"
        ).fetchall()
        list_rows = conn.execute(
            "SELECT collection, payload_json FROM list_records"
        ).fetchall()

    counts: Dict[str, int] = {"users": int(user_count)}
    for r in kv_rows:
        counts[str(r["collection"])] = int(r["cnt"])
    for r in list_rows:
        try:
            parsed = json.loads(r["payload_json"])
            counts[str(r["collection"])] = len(parsed) if isinstance(parsed, list) else 0
        except Exception:
            counts[str(r["collection"])] = 0

    return {
        "status": "connected",
        "backend": "SQLite (Persistent Relational DB)",
        "database_file": str(DB_PATH),
        "persisted_counts": counts,
    }
