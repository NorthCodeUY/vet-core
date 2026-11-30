# api-backend/app/security.py
"""
=============================================================================
MÓDULO DE SEGURIDAD CRIPTOGRÁFICA (BCRYPT NATIVO + JWT + RBAC)
=============================================================================
Funciones utilitarias para hashing de credenciales, generación/validación JWT
y dependencias FastAPI de autenticación y autorización por rol.
"""

from datetime import datetime, timedelta, timezone
from typing import Any, Optional

import bcrypt
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jose import JWTError, jwt
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models.user_model import UserModel

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/auth/token")
ADMIN_ROLES = {"FUNCIONARIO", "ADMIN", "SUPERADMIN"}


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verifica si la contraseña en texto plano coincide con el hash almacenado."""
    try:
        password_bytes = plain_password.encode("utf-8")[:72]
        hash_bytes = hashed_password.encode("utf-8")
        return bcrypt.checkpw(password_bytes, hash_bytes)
    except (ValueError, TypeError):
        return False


def get_password_hash(password: str) -> str:
    """Genera el hash Bcrypt de forma nativa truncando a 72 bytes según Blowfish."""
    password_bytes = password.encode("utf-8")[:72]
    salt = bcrypt.gensalt()
    return bcrypt.hashpw(password_bytes, salt).decode("utf-8")


# Alias de compatibilidad hacia atrás
hash_password = get_password_hash


def create_access_token(
    data: dict[str, Any],
    expires_delta: Optional[timedelta] = None,
) -> str:
    """Genera y firma un token JWT con tiempo de expiración y claims de identidad."""
    to_encode = data.copy()
    now = datetime.now(timezone.utc)

    if expires_delta:
        expire = now + expires_delta
    else:
        expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)

    to_encode.update({"exp": expire, "iat": now})
    return jwt.encode(to_encode, settings.SECRET_KEY, algorithm=settings.ALGORITHM)


def decode_access_token(token: str) -> Optional[dict[str, Any]]:
    """Decodifica y valida firma y vigencia de un JWT. Retorna None si falla."""
    try:
        payload: dict[str, Any] = jwt.decode(
            token, settings.SECRET_KEY, algorithms=[settings.ALGORITHM]
        )
        return payload
    except JWTError:
        return None


def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: Session = Depends(get_db),
) -> UserModel:
    """Resuelve y valida el usuario autenticado activo desde el Bearer JWT."""
    credentials_exc = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Token inválido o expirado.",
        headers={"WWW-Authenticate": "Bearer"},
    )
    payload = decode_access_token(token)
    if not payload or not payload.get("sub"):
        raise credentials_exc

    try:
        user_id = int(payload["sub"])
    except (TypeError, ValueError) as exc:
        raise credentials_exc from exc

    usuario = db.get(UserModel, user_id)
    if not usuario:
        raise credentials_exc
    if not usuario.usu_activo:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Usuario suspendido o dado de baja.",
        )
    return usuario


def require_funcionario(
    current_user: UserModel = Depends(get_current_user),
) -> UserModel:
    """Restringe el endpoint exclusivamente a personal administrativo (RBAC)."""
    rol = (current_user.usu_rol or "").strip().upper()
    if rol not in ADMIN_ROLES:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Acceso denegado: se requiere rol administrativo.",
        )
    return current_user