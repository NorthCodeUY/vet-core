# api-backend/app/config.py
"""
=============================================================================
CONFIGURACIÓN CENTRALIZADA MULTI-TENANT (PYDANTIC SETTINGS V2)
=============================================================================
Orquesta la inyección de variables de entorno y derivación de contratos de infraestructura:
- Resuelve aislamiento multi-tenant por contenedor/base de datos.
- Sincroniza configuraciones de red, CORS y Object Storage (Cloudflare R2).
- Garantiza fallback resiliente de servicios externos (Google Gemini).
"""

import os
import socket
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


def obtener_ip_local() -> str:
    """Detecta la interfaz IP privada del host local para desarrollo en red."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except Exception:
        return "127.0.0.1"


# Archivo .env activo inyectado por runtime (Docker env_file o run_desarollo.py)
TARGET_ENV_FILE: str = os.getenv("ENV_FILE", ".env")


class Settings(BaseSettings):
    """Contrato fuertemente tipado para el aprovisionamiento del nodo tenant."""

    # -------------------------------------------------------------------------
    # IDENTIFICACIÓN Y ENTORNO
    # -------------------------------------------------------------------------
    PROJECT_NAME: str = Field(
        default="VetCore Engine API",
        description="Identificador visual para logs y documentación OpenAPI"
    )
    ENV_MODE: str = Field(
        default="development",
        description="Entorno de ejecución: development | production"
    )
    IS_DOCKER: bool = Field(
        default=False,
        description="Flag indicador de ejecución encapsulada en contenedor"
    )

    # Multi-Tenant Metadata & Feature Flags
    TENANT_ID: str = Field(
        default="default",
        description="Identificador único del tenant para aislamiento en Storage R2"
    )
    TENANT_TYPE: str = Field(
        default="VET",
        description="Vertical de negocio: VET | RETAIL | SERVICES"
    )
    ENABLE_AGENDA: bool = Field(
        default=False,
        description="Habilitación del subsistema de citas médicas y turnos"
    )

    # -------------------------------------------------------------------------
    # PERSISTENCIA (POSTGRESQL MULTI-DATABASE)
    # -------------------------------------------------------------------------
    DB_USER: str = Field(default="postgres")
    DB_PASSWORD: str = Field(default="")
    DB_HOST: str = Field(default="localhost")
    DB_PORT: int = Field(default=5432)
    DB_NAME: str = Field(default="vetcore_db")

    # -------------------------------------------------------------------------
    # SERVIDOR ASGI, RED Y CORS
    # -------------------------------------------------------------------------
    APP_PORT: int = Field(default=8000)
    BASE_URL: str = Field(default="")
    STOREFRONT_URL: str = Field(
        default="",
        description="URL canónica del frontend para ensamblado de enlaces QR"
    )
    FRONTEND_URL: str = Field(
        default="",
        description="Alias de retrocompatibilidad para STOREFRONT_URL"
    )
    ALLOWED_ORIGINS: str = Field(
        default="",
        description="Cadena CSV con orígenes HTTP autorizados"
    )

    # -------------------------------------------------------------------------
    # SEGURIDAD Y CONTROL DE ACCESO (JWT / RBAC)
    # -------------------------------------------------------------------------
    SECRET_KEY: str = Field(
        default="insecure_secret_key_change_me_in_production_32b",
        min_length=16
    )
    ALGORITHM: str = Field(default="HS256")
    ACCESS_TOKEN_EXPIRE_MINUTES: int = Field(default=480)

    # -------------------------------------------------------------------------
    # STORAGE DE OBJETOS: CLOUDFLARE R2 (S3 API COMPATIBLE)
    # -------------------------------------------------------------------------
    R2_ACCOUNT_ID: str | None = Field(default=None)
    R2_ACCESS_KEY_ID: str | None = Field(default=None)
    R2_SECRET_ACCESS_KEY: str | None = Field(default=None)
    R2_ENDPOINT_URL: str | None = Field(default=None)
    R2_BUCKET_NAME: str = Field(default="vetcore-media")
    R2_PUBLIC_URL: str | None = Field(default=None)

    # -------------------------------------------------------------------------
    # INTELIGENCIA ARTIFICIAL: GOOGLE GEMINI API
    # -------------------------------------------------------------------------
    AI_ASSISTANT_ENABLED: bool = Field(default=False)
    AI_PROVIDER: str = Field(default="gemini")
    AI_MODEL: str = Field(
        default="gemini-1.5-flash",
        description="Modelo productivo estable de baja latencia"
    )
    AI_API_KEY: str | None = Field(default=None)

    # -------------------------------------------------------------------------
    # CONFIGURACIÓN DEL PARSER PYDANTIC V2
    # -------------------------------------------------------------------------
    model_config = SettingsConfigDict(
        env_file=TARGET_ENV_FILE,
        env_file_encoding="utf-8",
        extra="ignore"
    )

    # -------------------------------------------------------------------------
    # PROPIEDADES DERIVADAS (ARQUITECTURA DE INFRAESTRUCTURA)
    # -------------------------------------------------------------------------
    @property
    def DATABASE_URL(self) -> str:
        """DSN formal compatible con el dialecto psycopg2 de SQLAlchemy 2.0."""
        return (
            f"postgresql+psycopg2://{self.DB_USER}:{self.DB_PASSWORD}"
            f"@{self.DB_HOST}:{self.DB_PORT}/{self.DB_NAME}"
        )

    @property
    def database_url(self) -> str:
        """Alias en minúsculas para compatibilidad entre módulos."""
        return self.DATABASE_URL

    @property
    def CORS_ORIGINS(self) -> list[str]:
        """Calcula orígenes autorizados evitando comodines inseguros con credenciales."""
        if self.ENV_MODE == "development" and not self.ALLOWED_ORIGINS.strip():
            return ["*"]
        if self.ALLOWED_ORIGINS.strip():
            return [
                origin.strip()
                for origin in self.ALLOWED_ORIGINS.split(",")
                if origin.strip()
            ]
        return []

    @property
    def cors_origins(self) -> list[str]:
        """Alias para middleware ASGI."""
        return self.CORS_ORIGINS

    @property
    def CORS_ALLOW_CREDENTIALS(self) -> bool:
        """Protege la política CORS según especificación W3C (disallow credentials if '*')."""
        return "*" not in self.CORS_ORIGINS

    @property
    def RESOLVED_BASE_URL(self) -> str:
        """Calcula el endpoint base del servidor según el contexto de red."""
        if self.BASE_URL.strip():
            return self.BASE_URL.strip().rstrip("/")
        host = "localhost" if self.IS_DOCKER else obtener_ip_local()
        return f"http://{host}:{self.APP_PORT}"

    @property
    def RESOLVED_TENANT_ID(self) -> str:
        """Resuelve el namespace de aislamiento para almacenamiento de archivos."""
        if self.TENANT_ID.strip() and self.TENANT_ID.strip() != "default":
            return self.TENANT_ID.strip().lower()
        if ".env." in TARGET_ENV_FILE:
            return TARGET_ENV_FILE.split(".env.")[-1].strip().lower()
        return "default"

    @property
    def RESOLVED_STOREFRONT_URL(self) -> str:
        """Determina la URL pública para la redirección de pagos y códigos QR."""
        explicit = (self.STOREFRONT_URL or self.FRONTEND_URL).strip().rstrip("/")
        if explicit:
            return explicit

        origins = [
            o.strip().rstrip("/")
            for o in self.ALLOWED_ORIGINS.split(",")
            if o.strip()
        ]
        if self.ENV_MODE == "production":
            https_origins = [o for o in origins if o.startswith("https://")]
            if https_origins:
                return https_origins[0]
        else:
            local_origins = [
                o for o in origins if "localhost" in o or "127.0.0.1" in o
            ]
            if local_origins:
                return local_origins[0]

        return origins[0] if origins else "http://localhost:5173"


# -------------------------------------------------------------------------
# INSTANCIA SINGLETON Y ALIASES GLOBALES DE COMPATIBILIDAD
# -------------------------------------------------------------------------
settings = Settings()

# Compatibilidad para app/main.py
origins_list: list[str] = settings.CORS_ORIGINS
allow_credentials: bool = settings.CORS_ALLOW_CREDENTIALS