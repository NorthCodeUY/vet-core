# api-backend/app/schemas/user_schema.py

"""
=============================================================================
ESQUEMAS PYDANTIC V2: DTOs DE USUARIOS, LOGIN Y REGISTRO
=============================================================================
"""

from typing import Optional
from pydantic import BaseModel, ConfigDict, EmailStr, Field


class LoginRequestSchema(BaseModel):
    """Payload para autenticación vía JSON."""
    email: str = Field(..., description="Correo electrónico o WhatsApp del usuario")
    password: str = Field(..., min_length=6, description="Contraseña en texto plano")







class UserAdminResponseSchema(BaseModel):
    """Representación segura de usuario para el Portal Administrativo."""

    model_config = ConfigDict(from_attributes=True)

    usu_id: int
    usu_email: str
    usu_nombre: str
    usu_nombre_mostrar: Optional[str] = None
    usu_rol: str
    usu_activo: bool
















class UserAdminResponseSchema(BaseModel):
    """Representación segura de usuario para el Portal Administrativo."""

    model_config = ConfigDict(from_attributes=True)

    usu_id: int
    usu_email: str
    usu_nombre: str
    usu_nombre_mostrar: Optional[str] = None
    usu_rol: str
    usu_activo: bool


class CambiarMisCredencialesSchema(BaseModel):
    """Payload para que el usuario autenticado cambie su propio login/contraseña."""

    password_actual: str = Field(..., min_length=1, description="Contraseña actual vigente")
    nuevo_email: Optional[str] = Field(
        default=None,
        min_length=3,
        max_length=100,
        description="Nuevo email/usuario de acceso",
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
    """Payload administrativo para resetear credenciales de un usuario por ID."""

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







class UserRegisterSchema(BaseModel):
    """Payload para registro de clientes."""
    email: EmailStr = Field(..., description="Correo electrónico válido")
    password: str = Field(..., min_length=6, description="Contraseña segura")
    nombre: str = Field(..., min_length=2, max_length=100)
    nombre_mostrar: Optional[str] = Field(default=None, max_length=100)
    whatsapp: Optional[str] = Field(default=None, max_length=20)
    direccion: Optional[str] = Field(default=None, max_length=255)
    ubicacion: Optional[str] = Field(default=None)


class TokenResponseSchema(BaseModel):
    """Respuesta emitida al generar un JWT exitoso."""
    access_token: str
    token_type: str = "bearer"
    usu_id: int
    usu_email: str
    usu_nombre: str
    usu_rol: str
    tenant_type: str

    model_config = ConfigDict(from_attributes=True)