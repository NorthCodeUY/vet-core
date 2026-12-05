# api-backend/app/repositories/user_repo.py
"""
=============================================================================
REPOSITORIO DE PERSISTENCIA: USUARIOS Y CREDENCIALES (SQLALCHEMY 2.0)
=============================================================================
Capa única de acceso a la tabla `usuarios` para búsqueda por identificador,
listado administrativo y actualización transaccional de credenciales.
"""

from typing import Optional

from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.user_model import UserModel
from app.security import get_password_hash


def get_user_by_id(db: Session, usu_id: int) -> Optional[UserModel]:
    """Obtiene un usuario por su clave primaria `usu_id`."""
    return db.get(UserModel, usu_id)


def find_users_by_identifier(db: Session, identificador: str) -> list[UserModel]:
    """
    Busca usuarios por email/whatsapp exacto o por `usu_nombre` (case-insensitive).
    Retorna lista para detectar ambigüedades si varias cuentas comparten nombre.
    """
    term = identificador.strip().lower()

    # 1. Prioridad: coincidencia única por login (email) o WhatsApp
    stmt_exacto = select(UserModel).where(
        or_(
            func.lower(UserModel.usu_email) == term,
            UserModel.usu_whatsapp == identificador.strip(),
        )
    )
    exacto = list(db.scalars(stmt_exacto).all())
    if exacto:
        return exacto

    # 2. Respaldo: coincidencia por nombre completo
    stmt_nombre = select(UserModel).where(func.lower(UserModel.usu_nombre) == term)
    return list(db.scalars(stmt_nombre).all())


def list_admin_users(db: Session) -> list[UserModel]:
    """Lista cuentas operativas y administrativas ordenadas por ID ascendente."""
    stmt = (
        select(UserModel)
        .where(func.upper(UserModel.usu_rol).in_(["ADMIN", "FUNCIONARIO", "SUPERADMIN"]))
        .order_by(UserModel.usu_id.asc())
    )
    return list(db.scalars(stmt).all())


def update_user_credentials(
    db: Session,
    usuario: UserModel,
    nuevo_email: Optional[str] = None,
    nueva_password: Optional[str] = None,
    nuevo_nombre: Optional[str] = None,
    nuevo_nombre_mostrar: Optional[str] = None,
    usu_activo: Optional[bool] = None,
) -> UserModel:
    """
    Actualiza selectivamente usuario/email, contraseña (Bcrypt), nombres o estado.
    Valida unicidad de `usu_email` excluyendo al propio `usuario.usu_id`.
    """
    if nuevo_email is not None:
        email_norm = nuevo_email.strip().lower()
        if " " in email_norm:
            raise ValueError("El usuario/email no puede contener espacios.")

        duplicado = db.scalar(
            select(UserModel.usu_id).where(
                func.lower(UserModel.usu_email) == email_norm,
                UserModel.usu_id != usuario.usu_id,
            )
        )
        if duplicado:
            raise PermissionError(
                f"El usuario/email '{email_norm}' ya está en uso por otra cuenta."
            )
        usuario.usu_email = email_norm

    if nueva_password is not None:
        # Hasheo Bcrypt con truncado seguro a 72 bytes en security.py
        usuario.usu_password_hash = get_password_hash(nueva_password)

    if nuevo_nombre is not None:
        usuario.usu_nombre = nuevo_nombre.strip()

    if nuevo_nombre_mostrar is not None:
        usuario.usu_nombre_mostrar = nuevo_nombre_mostrar.strip()

    if usu_activo is not None:
        usuario.usu_activo = usu_activo

    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise PermissionError("Conflicto de unicidad al actualizar credenciales.") from exc

    db.refresh(usuario)
    return usuario