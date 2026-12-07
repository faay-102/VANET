"""
TRAFFIX Authentication & Role-Based Access Control (RBAC) Router.

Supports:
  - POST /api/v1/auth/login       (PBKDF2 password check -> Signed HS256 JWT)
  - POST /api/v1/auth/register    (PBKDF2 hashed persistent SQLite user creation -> Signed HS256 JWT)
  - GET  /api/v1/auth/me          (Verify Bearer JWT & return current user profile)
  - GET  /api/v1/auth/admin-check (RBAC check enforcing ADMIN role; 403 for DRIVER)
"""

from __future__ import annotations

from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, EmailStr, Field

from app.core.config import settings
from app.core.security import (
    create_access_token,
    get_current_user,
    hash_password,
    require_admin,
    verify_password,
)
from app.database.persistence import create_user, get_user_by_identifier

router = APIRouter()


def _ensure_default_users_seeded() -> None:
    """Seeds default Admin & Driver accounts with PBKDF2-SHA256 hashes if not yet in SQLite."""
    defaults = [
        ("admin", "admin@vanet.com", "Admin Operator", "securepassword123", "ADMIN"),
        ("driver", "driver@vanet.com", "Connected Vehicle Driver", "driverpass", "DRIVER"),
    ]
    for username, email, full_name, plain_pw, role in defaults:
        if get_user_by_identifier(username) is None and get_user_by_identifier(email) is None:
            create_user(
                username=username,
                email=email,
                full_name=full_name,
                password_hash=hash_password(plain_pw),
                role=role,
            )


# Seed default accounts once on module import
_ensure_default_users_seeded()


class UserLoginSchema(BaseModel):
    username: Optional[str] = None
    email: Optional[str] = None
    password: str = Field(..., min_length=1)


class UserRegisterSchema(BaseModel):
    username: Optional[str] = None
    email: EmailStr
    full_name: str = ""
    password: str = Field(..., min_length=6)
    role: str = "DRIVER"


@router.post("/login")
def login(payload: UserLoginSchema) -> Dict[str, Any]:
    identifier = (payload.username or payload.email or "").strip()
    if not identifier:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Username or email is required.",
        )

    user = get_user_by_identifier(identifier)
    if user is None or not verify_password(payload.password, user["password_hash"]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username/email or password.",
        )

    token = create_access_token(
        subject=user["username"],
        role=user["role"],
        email=user["email"],
        full_name=user.get("full_name", ""),
    )
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_in_minutes": settings.ACCESS_TOKEN_EXPIRE_MINUTES,
        "role": user["role"],
        "username": user["username"],
        "email": user["email"],
        "full_name": user.get("full_name", ""),
    }


@router.post("/register", status_code=status.HTTP_201_CREATED)
def register(payload: UserRegisterSchema) -> Dict[str, Any]:
    email_norm = str(payload.email).strip().lower()
    username = (payload.username or email_norm.split("@")[0]).strip()
    if not username:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Valid username or email is required.",
        )

    if get_user_by_identifier(email_norm) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )
    if get_user_by_identifier(username) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this username already exists.",
        )

    if payload.role.strip().upper() == "ADMIN":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Public self-registration as ADMIN is not permitted. Only DRIVER accounts may self-register.",
        )

    created = create_user(
        username=username,
        email=email_norm,
        full_name=payload.full_name or username,
        password_hash=hash_password(payload.password),
        role="DRIVER",
    )
    token = create_access_token(
        subject=created["username"],
        role=created["role"],
        email=created["email"],
        full_name=created["full_name"],
    )
    return {
        "message": "User account registered successfully.",
        "access_token": token,
        "token_type": "bearer",
        "role": created["role"],
        "user": created,
    }


@router.get("/me")
def get_me(current_user: Dict[str, Any] = Depends(get_current_user)) -> Dict[str, Any]:
    """Returns the authenticated user's verified JWT claims."""
    return {
        "authenticated": True,
        "username": current_user.get("sub"),
        "email": current_user.get("email"),
        "full_name": current_user.get("name"),
        "role": current_user.get("role"),
        "issuer": current_user.get("iss"),
    }


@router.get("/admin-check")
def admin_rbac_check(admin_user: Dict[str, Any] = Depends(require_admin)) -> Dict[str, Any]:
    """RBAC verification endpoint accessible strictly to ADMIN role tokens."""
    return {
        "authorized": True,
        "role": admin_user.get("role"),
        "username": admin_user.get("sub"),
    }
