"""Authentication routes -- register, login, current user."""

import logging
import os
import threading
import time
from collections import defaultdict
from fastapi import APIRouter, Request, Depends, HTTPException, Body, Security
from fastapi.responses import FileResponse, RedirectResponse
from fastapi.security import HTTPAuthorizationCredentials
from .. import models as db
from ..audit import log_security_event
from ..auth import (
    hash_password,
    verify_password,
    create_token,
    decode_token,
    token_matches_user,
    login_required,
    admin_required,
    bearer_scheme,
)
from ..services.uploads import UPLOAD_URL_PREFIX, upload_filename, upload_path
from ..services import object_store
from ..schemas import (
    RegisterRequest,
    LoginRequest,
    CreateUserRequest,
    UpdateUserRequest,
    UpdateUserActiveRequest,
    ChangePasswordRequest,
)

router = APIRouter()
logger = logging.getLogger("cscholar.auth")

# In-memory brute-force throttle. It resets on restart and is per process;
# that is enough for a single-instance deployment and is documented as such.
_MAX_LOGIN_FAILURES = 5
_LOGIN_WINDOW_SECONDS = 15 * 60
_login_failures = defaultdict(list)
_login_lock = threading.Lock()


def _throttle_key(request, email):
    client = request.client.host if request.client else "unknown"
    return (client, email.strip().lower())


def _login_blocked(key):
    now = time.monotonic()
    with _login_lock:
        recent = [stamp for stamp in _login_failures.get(key, []) if now - stamp < _LOGIN_WINDOW_SECONDS]
        _login_failures[key] = recent
        return len(recent) >= _MAX_LOGIN_FAILURES


def _record_login_failure(key):
    now = time.monotonic()
    with _login_lock:
        recent = [stamp for stamp in _login_failures.get(key, []) if now - stamp < _LOGIN_WINDOW_SECONDS]
        recent.append(now)
        _login_failures[key] = recent


def _clear_login_failures(key):
    with _login_lock:
        _login_failures.pop(key, None)


def verify_step_up_password(
    request,
    user,
    password,
    *,
    action,
    entity_type=None,
    entity_id=None,
):
    """Re-check the signed-in user's password before a high-risk action.

    A bearer token proves the session, not the person. On a shared admin
    workstation a borrowed session stays valid for the token's full lifetime,
    so a destructive route has to ask for the password itself. This shares the
    login throttle, so a stolen session cannot be used as a password oracle:
    five wrong attempts lock the pair for 15 minutes.

    Raises 403 for a wrong password and 429 while throttled. Callers validate
    their own fields first, so a rejected reason never burns an attempt.
    """
    key = _throttle_key(request, user.get("email") or user.get("username") or "")
    if _login_blocked(key):
        log_security_event(
            f"{action}_blocked",
            actor=user,
            request=request,
            entity_type=entity_type,
            entity_id=entity_id,
            summary=f"Re-authentication throttled for {user.get('username')}",
        )
        raise HTTPException(
            status_code=429,
            detail="Too many failed attempts. Try again in 15 minutes.",
            headers={"Retry-After": "900"},
        )

    stored = user.get("password_hash") or ""
    if not password or not stored or not verify_password(password, stored):
        _record_login_failure(key)
        log_security_event(
            f"{action}_failed",
            actor=user,
            request=request,
            entity_type=entity_type,
            entity_id=entity_id,
            summary=f"Re-authentication failed for {user.get('username')}",
        )
        # 403, never 401. The session is still valid -- only the confirmation
        # failed -- and the client ends the session centrally on any 401
        # (`ApiService._checkError`), so a mistyped password would sign the
        # admin out of the app instead of re-prompting inside the dialog.
        raise HTTPException(
            status_code=403,
            detail="That password is not correct. Nothing was changed.",
        )
    _clear_login_failures(key)


@router.post("/api/auth/register", status_code=201, tags=["Auth"])
def register(request: Request, data: RegisterRequest = Body(default=None)):
    data = data.model_dump(exclude_unset=True) if data is not None else None
    if not data:
        raise HTTPException(status_code=400, detail="Missing request body")
    username = str(data.get("username", "")).strip()
    email = str(data.get("email", "")).strip()
    password = data.get("password", "")
    role = "student"

    if not username or not email or not password:
        raise HTTPException(status_code=400, detail="Username, email, and password are required")
    if len(password) < 6:
        raise HTTPException(status_code=400, detail="Password must be at least 6 characters")
    existing = db.user_exists(username, email)
    if existing:
        raise HTTPException(status_code=409, detail="An account with that username or email already exists")

    user = db.create_user(username, email, hash_password(password), role)
    token = create_token(user)
    log_security_event(
        "user_registered",
        actor=user,
        request=request,
        entity_type="user",
        entity_id=user["id"],
        summary=f"{username} registered as {role}",
        details={"role": role},
    )
    return {
        "token": token,
        "user": {
            "id": user["id"],
            "username": user["username"],
            "email": user["email"],
            "role": user["role"],
        },
    }


@router.post("/api/auth/login", tags=["Auth"])
def login(request: Request, data: LoginRequest = Body(default=None)):
    data = data.model_dump(exclude_unset=True) if data is not None else None
    if not data:
        raise HTTPException(status_code=400, detail="Missing request body")
    email = str(data.get("email", "")).strip()
    password = data.get("password", "")
    if not email or not password:
        raise HTTPException(status_code=400, detail="Email and password are required")
    throttle_key = _throttle_key(request, email)
    if _login_blocked(throttle_key):
        log_security_event(
            "login_throttled",
            request=request,
            actor_username=email,
            summary="Sign-in throttled after repeated failures",
        )
        raise HTTPException(
            status_code=429,
            detail="Too many failed attempts. Try again in 15 minutes.",
            headers={"Retry-After": "900"},
        )
    user = db.get_user_by_email(email)
    if not user or not verify_password(password, user["password_hash"]):
        _record_login_failure(throttle_key)
        logger.warning(
            "Failed sign-in for %s from %s",
            email,
            request.client.host if request.client else "unknown",
        )
        log_security_event(
            "login_failed",
            request=request,
            actor_username=email,
            summary="Failed sign-in",
            details={"reason": "invalid_credentials"},
        )
        raise HTTPException(status_code=401, detail="Invalid credentials")
    # Do not confirm that an account exists just because it was deactivated:
    # the same generic response as a wrong password (TRU-3). An admin can tell
    # the difference in the user table.
    if not user["is_active"]:
        _record_login_failure(throttle_key)
        logger.warning(
            "Rejected inactive account sign-in for %s from %s",
            email,
            request.client.host if request.client else "unknown",
        )
        log_security_event(
            "login_failed",
            request=request,
            actor_username=email,
            summary="Failed sign-in",
            details={"reason": "inactive_account"},
        )
        raise HTTPException(status_code=401, detail="Invalid credentials")
    token = create_token(user)
    _clear_login_failures(throttle_key)
    log_security_event(
        "login_success",
        actor=user,
        request=request,
        entity_type="user",
        entity_id=user["id"],
        summary=f"{user['username']} signed in",
    )
    return {
        "token": token,
        "user": {
            "id": user["id"],
            "username": user["username"],
            "email": user["email"],
            "role": user["role"],
        },
    }


@router.put("/api/auth/password", dependencies=[Depends(login_required)], tags=["Auth"])
def change_password(data: ChangePasswordRequest = Body(default=None), request: Request = None):
    """Change the signed-in user's password (any role).

    The current password is required so a borrowed session cannot silently
    take over the account. Existing JWTs stay valid until they expire.
    """
    data = data.model_dump(exclude_unset=True) if data is not None else None
    if not data:
        raise HTTPException(status_code=400, detail="Missing request body")
    current_password = data.get("current_password", "")
    new_password = data.get("new_password", "")
    if not current_password or not new_password:
        raise HTTPException(
            status_code=400,
            detail="Current and new password are required",
        )
    if len(new_password) < 6:
        raise HTTPException(
            status_code=400,
            detail="Password must be at least 6 characters",
        )
    user = request.state.current_user
    if not verify_password(current_password, user["password_hash"]):
        raise HTTPException(status_code=401, detail="Current password is incorrect")
    if verify_password(new_password, user["password_hash"]):
        raise HTTPException(
            status_code=400,
            detail="New password must be different from the current password",
        )
    db.set_user_password(user["id"], hash_password(new_password))
    log_security_event(
        "password_changed",
        actor=user,
        request=request,
        entity_type="user",
        entity_id=user["id"],
        summary=f"{user['username']} changed their password",
    )
    # Rotating the hash revokes every older token. Mint a fresh one for this
    # device so the person who just changed the password stays signed in.
    updated = db.get_user_by_id(user["id"])
    return {"message": "Password updated", "token": create_token(updated)}


@router.get("/api/users", dependencies=[Depends(admin_required)], tags=["Users"])
def get_users():
    users = db.get_all_users()
    return {"users": users, "total": len(users)}


@router.post("/api/users", status_code=201, dependencies=[Depends(admin_required)], tags=["Users"])
def admin_create_user(request: Request, data: CreateUserRequest = Body(default=None)):
    data = data.model_dump(exclude_unset=True) if data is not None else None
    if not data:
        raise HTTPException(status_code=400, detail="Missing request body")
    username = str(data.get("username", "")).strip()
    email = str(data.get("email", "")).strip()
    password = str(data.get("password", ""))
    role = str(data.get("role", "student")).strip().lower()
    if not username or not email or not password:
        raise HTTPException(status_code=400, detail="Username, email, and password are required")
    if len(password) < 6:
        raise HTTPException(status_code=400, detail="Password must be at least 6 characters")
    if role not in ("student", "faculty", "admin"):
        raise HTTPException(status_code=400, detail="Invalid role")
    existing = db.user_exists(username, email)
    if existing:
        for row in existing:
            if row[0] == username:
                raise HTTPException(status_code=409, detail="Username already taken")
            if row[1] == email.lower():
                raise HTTPException(status_code=409, detail="Email already registered")
    user = db.create_user(username, email, hash_password(password), role)
    log_security_event(
        "user_created",
        actor=request.state.current_user,
        request=request,
        entity_type="user",
        entity_id=user["id"],
        summary=f"Created {role} account {username}",
        details={"username": username, "role": role},
    )
    return {
        "message": "User created",
        "user": {
            "id": user["id"],
            "username": user["username"],
            "email": user["email"],
            "role": user["role"],
        },
    }


@router.put("/api/users/{user_id}", dependencies=[Depends(admin_required)], tags=["Users"])
def update_user(user_id: int, data: UpdateUserRequest = Body(default=None), request: Request = None):
    data = data.model_dump(exclude_unset=True) if data is not None else None
    user = db.get_user_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if not data:
        raise HTTPException(status_code=400, detail="Missing request body")
    username = data.get("username", None)
    email = data.get("email", None)
    new_role = data.get("role", None)
    if username is None and email is None and new_role is None:
        raise HTTPException(status_code=400, detail="Nothing editable in request body")
    if username is not None:
        username = username.strip()
        if not username:
            raise HTTPException(status_code=400, detail="Username cannot be empty")
        clash = db.get_user_by_username(username)
        if clash and clash["id"] != user_id:
            raise HTTPException(status_code=409, detail="Username is already taken")
    if email is not None:
        email = email.strip()
        if not email or "@" not in email:
            raise HTTPException(status_code=400, detail="Valid email is required")
        clash = db.get_user_by_email(email)
        if clash and clash["id"] != user_id:
            raise HTTPException(status_code=409, detail="Email is already taken")
    if new_role is not None:
        if new_role not in ("student", "faculty", "admin"):
            raise HTTPException(status_code=400, detail="Invalid role")
        current_user = getattr(request.state, "current_user", None) if request else None
        if current_user and user["id"] == current_user["id"] and new_role != "admin":
            raise HTTPException(status_code=400, detail="You cannot remove your own admin role")
    updated = db.update_user(user_id, username=username, email=email, role=new_role)
    changed = [
        name
        for name in ("username", "email", "role")
        if {"username": username, "email": email, "role": new_role}[name] is not None
    ]
    log_security_event(
        "user_updated",
        actor=request.state.current_user if request else None,
        request=request,
        entity_type="user",
        entity_id=user_id,
        summary=f"Updated account {updated['username']}",
        details={
            "fields": changed,
            "role_from": user["role"],
            "role_to": updated["role"],
        },
    )
    return {
        "message": "User updated",
        "user": {
            "id": updated["id"],
            "username": updated["username"],
            "email": updated["email"],
            "role": updated["role"],
            "is_active": updated["is_active"],
        },
    }


@router.put("/api/users/{user_id}/active", dependencies=[Depends(admin_required)], tags=["Users"])
def update_user_active(user_id: int, data: UpdateUserActiveRequest = Body(default=None), request: Request = None):
    data = data.model_dump(exclude_unset=True) if data is not None else None
    if not data or "is_active" not in data:
        raise HTTPException(status_code=400, detail="is_active is required")
    is_active = data["is_active"]
    if isinstance(is_active, str):
        is_active = is_active.lower() in ("true", "1", "yes")
    else:
        is_active = bool(is_active)
    user = db.get_user_by_id(user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    current_user = getattr(request.state, "current_user", None) if request else None
    if current_user and user["id"] == current_user["id"]:
        raise HTTPException(status_code=400, detail="You cannot deactivate your own account")
    db.set_user_active(user_id, is_active)
    log_security_event(
        "user_reactivated" if is_active else "user_deactivated",
        actor=current_user,
        request=request,
        entity_type="user",
        entity_id=user_id,
        summary=(
            f"Reactivated {user['username']}"
            if is_active
            else f"Deactivated {user['username']}"
        ),
    )
    return {"message": "User status updated", "user_id": user_id, "is_active": is_active}


@router.get("/api/auth/me", dependencies=[Depends(login_required)], tags=["Auth"])
def me(request: Request):
    user = request.state.current_user
    payload = {
        "id": user["id"],
        "username": user["username"],
        "email": user["email"],
        "role": user["role"],
        "is_active": user["is_active"],
        "created_at": user["created_at"].isoformat() if user["created_at"] else None,
        "updated_at": user["updated_at"].isoformat() if user["updated_at"] else None,
    }
    # A faculty submission is always advised by the signed-in account, so the
    # form shows that adviser read-only. Read-only lookup: submitting is what
    # provisions the row.
    if user["role"] == "faculty":
        adviser = db.find_adviser_by_email(user["email"])
        if adviser:
            name = " ".join(
                part for part in (
                    adviser["first_name"], adviser["middle_name"], adviser["last_name"]
                ) if part
            ).strip()
            payload["adviser"] = {"id": adviser["id"], "name": name}
    return payload


@router.get("/api/theses/{thesis_id}/pdf", tags=["Theses"])
def get_thesis_pdf(
    thesis_id: int,
    request: Request,
    credentials: HTTPAuthorizationCredentials | None = Security(bearer_scheme),
):
    user = None
    auth = request.headers.get("Authorization", "")
    raw_token = None
    if auth.startswith("Bearer "):
        raw_token = auth.split(" ", 1)[1]
    else:
        raw_token = request.query_params.get("token")
    if not raw_token:
        raise HTTPException(status_code=401, detail="Missing Bearer token")
    try:
        payload = decode_token(raw_token)
        user = db.get_user_by_id(int(payload.get("sub")))
    except Exception:
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    if not user or not user.get("is_active"):
        raise HTTPException(status_code=401, detail="User not found or inactive")
    if not token_matches_user(payload, user):
        raise HTTPException(
            status_code=401,
            detail="Session expired; please sign in again",
        )

    thesis = db.get_thesis_by_id(thesis_id)
    if not thesis:
        raise HTTPException(status_code=404, detail="Thesis not found")
    if thesis.get("status") != "published" and not db.user_can_view_unpublished(thesis, user):
        raise HTTPException(status_code=404, detail="Thesis not found")

    pdf_url = thesis.get("pdf_url")
    if not pdf_url:
        raise HTTPException(status_code=404, detail="No PDF attached to this thesis")
    if not pdf_url.startswith(UPLOAD_URL_PREFIX):
        raise HTTPException(status_code=500, detail="Invalid pdf_url format")
    if upload_filename(pdf_url) is None:
        raise HTTPException(status_code=400, detail="Invalid filename")
    file_path = upload_path(pdf_url)
    if file_path and os.path.exists(file_path):
        return FileResponse(file_path, media_type="application/pdf")

    # Free hosts have no persistent disk: the file may live in object storage
    # while this instance has never seen it. The auth check above is unchanged;
    # the redirect target is a short-lived presigned URL for this one object.
    stored_name = upload_filename(pdf_url)
    if stored_name and object_store.enabled():
        signed = object_store.presigned_get(stored_name)
        if signed:
            return RedirectResponse(signed, status_code=307)

    raise HTTPException(status_code=404, detail="PDF file not found on server")