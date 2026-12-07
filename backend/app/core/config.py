import json
import os
import secrets
from pathlib import Path
from typing import List
from pydantic_settings import BaseSettings, SettingsConfigDict

_BACKEND_DIR = Path(__file__).resolve().parents[2]
_LOCAL_SECRETS_FILE = _BACKEND_DIR / ".local_secrets.json"


def _load_or_create_local_secret(key_name: str) -> str:
    """
    Loads a secret from environment variables or a gitignored local runtime file
    (`backend/.local_secrets.json`). If not present, generates a cryptographically
    random 256-bit hex secret so NO hardcoded secret is ever committed to Git.
    """
    env_val = os.environ.get(key_name, "").strip()
    if env_val:
        return env_val

    data = {}
    if _LOCAL_SECRETS_FILE.exists():
        try:
            data = json.loads(_LOCAL_SECRETS_FILE.read_text(encoding="utf-8"))
        except Exception:
            data = {}

    if isinstance(data, dict) and isinstance(data.get(key_name), str) and len(data[key_name]) >= 32:
        return data[key_name]

    generated = secrets.token_hex(32)
    data[key_name] = generated
    try:
        _LOCAL_SECRETS_FILE.write_text(json.dumps(data, indent=2), encoding="utf-8")
    except Exception:
        pass
    return generated


class Settings(BaseSettings):
    PROJECT_NAME: str = "TRAFFIX VANET Misbehavior Detection & Trust Management System"
    API_V1_STR: str = "/api/v1"
    SECRET_KEY: str = ""
    EMERGENCY_HMAC_SECRET: str = ""
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 10080  # 7 Days in minutes

    # CORS Origins (JSON list or comma separated)
    BACKEND_CORS_ORIGINS: List[str] = ["*"]

    # Optional integration settings (all loaded from .env; never hardcoded secrets)
    DATABASE_URL: str = "postgresql+asyncpg://localhost:5432/vanet_db"
    REDIS_URL: str = ""
    FIREBASE_CREDENTIALS_JSON: str = ""
    GOOGLE_MAPS_API_KEY: str = ""

    model_config = SettingsConfigDict(
        case_sensitive=True,
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )


settings = Settings()
if not settings.SECRET_KEY:
    settings.SECRET_KEY = _load_or_create_local_secret("SECRET_KEY")
if not settings.EMERGENCY_HMAC_SECRET:
    settings.EMERGENCY_HMAC_SECRET = _load_or_create_local_secret("VANET_EMERGENCY_HMAC_SECRET")
