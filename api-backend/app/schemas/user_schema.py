# api-backend/app/schemas/user_schema.py
"""
=============================================================================
ESQUEMAS PYDANTIC V2: USUARIOS, LOGIN, TOKENS Y CAMBIO DE CREDENCIALES
=============================================================================
Contratos DTO para autenticación, registro de clientes y actualización
segura de usuario/contraseña desde el Portal Administrativo.
"""

from typing import Optional

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator


def _empty_to_none(value: Optional[str]) -> Optional[str]:
    """Convierte strings vacíos o solo espacios en None antes de validar longitud."""
    if isinstance(value, str):
        stripped = value.strip()
        return stripped if stripped else None
    return value


# =============================================================================
# 1. AUTENTICACIÓN Y REGISTRO PÚBLICO
# =============================================================================

class LoginRequestSchema(BaseModel):
    """Payload para autenticación vía JSON."""

    email: str = Field(..., description="Correo electrónico, usuario o WhatsApp")
    password: str = Field(..., min_length=6, description="Contraseña en texto plano")


class UserRegisterSchema(BaseModel):
    """Payload para registro público de compradores en tienda web."""

    email: EmailStr = Field(..., description="Correo electrónico válido")
    password: str = Field(..., min_length=6, description="Contraseña segura")
    nombre: str = Field(..., min_length=2, max_length=100)
    nombre_mostrar: Optional[str] = Field(default=None, max_length=100)
    whatsapp: Optional[str] = Field(default=None, max_length=20)
    direccion: Optional[str] = Field(default=None, max_length=255)
    ubicacion: Optional[str] = Field(default=None)


class TokenResponseSchema(BaseModel):
    """Respuesta emitida al autenticar o renovar credenciales con JWT."""

    model_config = ConfigDict(from_attributes=True)

    access_token: str
    token_type: str = "bearer"
    usu_id: int
    usu_email: str
    usu_nombre: str
    usu_rol: str
    tenant_type: str


# =============================================================================
# 2. GESTIÓN DE PERFIL Y CREDENCIALES EN PORTAL ADMINISTRATIVO
# =============================================================================

class UserAdminResponseSchema(BaseModel):
    """Representación segura de usuario (nunca expone usu_password_hash)."""

    model_config = ConfigDict(from_attributes=True)

    usu_id: int
    usu_email: str
    usu_nombre: str
    usu_nombre_mostrar: Optional[str] = None
    usu_rol: str
    usu_activo: bool


class CambiarMisCredencialesSchema(BaseModel):
    """Payload para que el usuario autenticado cambie su propio acceso/clave."""

    password_actual: str = Field(
        ...,
        min_length=1,
        description="Contraseña vigente requerida para autorizar el cambio",
    )
    nuevo_email: Optional[str] = Field(
        default=None,
        min_length=3,
        max_length=100,
        description="Nuevo email o identificador de login",
    )
    nuevo_nombre: Optional[str] = Field(default=None, min_length=2, max_length=100)
    nuevo_nombre_mostrar: Optional[str] = Field(default=None, min_length=1, max_length=100)
    nueva_password: Optional[str] = Field(default=None, min_length=6, max_length=128)

    @field_validator(
        "nuevo_email",
        "nuevo_nombre",
        "nuevo_nombre_mostrar",
        "nueva_password",
        mode="before",
    )
    @classmethod
    def normalizar_vacios(cls, v: Optional[str]) -> Optional[str]:
        return _empty_to_none(v)


class AdminActualizarCredencialesSchema(BaseModel):
    """Payload para que un ADMIN actualice credenciales de otro usuario por ID."""

    nuevo_email: Optional[str] = Field(default=None, min_length=3, max_length=100)
    nuevo_nombre: Optional[str] = Field(default=None, min_length=2, max_length=100)
    nuevo_nombre_mostrar: Optional[str] = Field(default=None, min_length=1, max_length=100)
    nueva_password: Optional[str] = Field(default=None, min_length=6, max_length=128)
    usu_activo: Optional[bool] = None

    @field_validator(
        "nuevo_email",
        "nuevo_nombre",
        "nuevo_nombre_mostrar",
        "nueva_password",
        mode="before",
    )
    @classmethod
    def normalizar_vacios(cls, v: Optional[str]) -> Optional[str]:
        return _empty_to_none(v)