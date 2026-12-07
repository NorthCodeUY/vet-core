# api-backend/app/config.py
"""
=============================================================================
CONFIGURACIÓN CENTRALIZADA MULTI-TENANT (PYDANTIC SETTINGS V2)
=============================================================================
Orquesta la inyección de variables de entorno y derivación de infraestructura:
- Auto-resolución de host de PostgreSQL (Docker vs Host local).
- Sincronización CORS y Cloudflare R2.
- Resiliencia multi-modelo para Google Gemini.
"""

import os
import socket
from pathlib import Path
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


def obtener_ip_local() -> str:
    """Detecta la IP local del host."""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except Exception:
        return "127.0.0.1"


TARGET_ENV_FILE: str = os.getenv("ENV_FILE", ".env")


class Settings(BaseSettings):
    """Contrato tipado de configuración por Tenant."""

    # -------------------------------------------------------------------------
    # IDENTIFICACIÓN Y ENTORNO
    # -------------------------------------------------------------------------
    PROJECT_NAME: str = Field(default="VetCore Engine API")
    ENV_MODE: str = Field(default="development")
    IS_DOCKER: bool = Field(default=False)

    TENANT_ID: str = Field(default="default")
    TENANT_TYPE: str = Field(default="VET")
    ENABLE_AGENDA: bool = Field(default=False)

    # -------------------------------------------------------------------------
    # PERSISTENCIA (POSTGRESQL MULTI-DATABASE)
    # -------------------------------------------------------------------------
    DB_USER: str = Field(default="postgres")
    DB_PASSWORD: str = Field(default="")
    DB_HOST: str = Field(default="vet_db_bel")
    DB_PORT: int = Field(default=5432)
    DB_NAME: str = Field(default="vetcore_db")

    # -------------------------------------------------------------------------
    # SERVIDOR ASGI, RED Y CORS
    # -------------------------------------------------------------------------
    APP_PORT: int = Field(default=8001)
    BASE_URL: str = Field(default="")
    STOREFRONT_URL: str = Field(default="")
    FRONTEND_URL: str = Field(default="")
    ALLOWED_ORIGINS: str = Field(default="")

    # -------------------------------------------------------------------------
    # SEGURIDAD Y JWT
    # -------------------------------------------------------------------------
    SECRET_KEY: str = Field(default="insecure_secret_key_change_me_in_production_32b", min_length=16)
    ALGORITHM: str = Field(default="HS256")
    ACCESS_TOKEN_EXPIRE_MINUTES: int = Field(default=480)

    # -------------------------------------------------------------------------
    # STORAGE DE OBJETOS: CLOUDFLARE R2
    # -------------------------------------------------------------------------
    R2_ACCOUNT_ID: str | None = Field(default=None)
    R2_ACCESS_KEY_ID: str | None = Field(default=None)
    R2_SECRET_ACCESS_KEY: str | None = Field(default=None)
    R2_ENDPOINT_URL: str | None = Field(default=None)
    R2_BUCKET_NAME: str = Field(default="vetcore-media")
    R2_PUBLIC_URL: str | None = Field(default=None)

    # -------------------------------------------------------------------------
    # INTELIGENCIA ARTIFICIAL: GOOGLE GEMINI
    # -------------------------------------------------------------------------
    AI_ASSISTANT_ENABLED: bool = Field(default=False)
    AI_PROVIDER: str = Field(default="gemini")
    AI_MODEL: str = Field(default="gemini-3.5-flash-lite")
    AI_API_KEY: str | None = Field(default=None)

    model_config = SettingsConfigDict(
        env_file=TARGET_ENV_FILE,
        env_file_encoding="utf-8",
        extra="ignore"
    )

    # -------------------------------------------------------------------------
    # PROPIEDADES DERIVADAS CON RESOLUCIÓN DINÁMICA DE RED
    # -------------------------------------------------------------------------
    @property
    def RESOLVED_DB_HOST(self) -> str:
        """
        Garantiza que dentro de Docker conecte al contenedor 'vet_db_bel'
        y fuera de Docker conecte a 'localhost'.
        """
        dentro_de_docker = Path("/.dockerenv").exists() or self.IS_DOCKER
        if dentro_de_docker:
            # En red Docker: si viene localhost o 127.0.0.1, forzar al contenedor postgres
            return "vet_db_bel" if self.DB_HOST in ("localhost", "127.0.0.1") else self.DB_HOST
        else:
            # En máquina host local: si viene vet_db_bel, conmutar a localhost
            return "localhost" if self.DB_HOST == "vet_db_bel" else self.DB_HOST

    @property
    def DATABASE_URL(self) -> str:
        return (
            f"postgresql+psycopg2://{self.DB_USER}:{self.DB_PASSWORD}"
            f"@{self.RESOLVED_DB_HOST}:{self.DB_PORT}/{self.DB_NAME}"
        )

    @property
    def database_url(self) -> str:
        return self.DATABASE_URL

    @property
    def CORS_ORIGINS(self) -> list[str]:
        if self.ENV_MODE == "development" and not self.ALLOWED_ORIGINS.strip():
            return ["*"]
        if self.ALLOWED_ORIGINS.strip():
            return [origin.strip() for origin in self.ALLOWED_ORIGINS.split(",") if origin.strip()]
        return []

    @property
    def cors_origins(self) -> list[str]:
        return self.CORS_ORIGINS

    @property
    def CORS_ALLOW_CREDENTIALS(self) -> bool:
        return "*" not in self.CORS_ORIGINS

    @property
    def RESOLVED_BASE_URL(self) -> str:
        if self.BASE_URL.strip():
            return self.BASE_URL.strip().rstrip("/")
        host = "localhost" if self.IS_DOCKER else obtener_ip_local()
        return f"http://{host}:{self.APP_PORT}"

    @property
    def RESOLVED_TENANT_ID(self) -> str:
        if self.TENANT_ID.strip() and self.TENANT_ID.strip() != "default":
            return self.TENANT_ID.strip().lower()
        if ".env." in TARGET_ENV_FILE:
            return TARGET_ENV_FILE.split(".env.")[-1].strip().lower()
        return "default"


settings = Settings()

# Compatibilidad con app/main.py
origins_list: list[str] = settings.CORS_ORIGINS
allow_credentials: bool = settings.CORS_ALLOW_CREDENTIALS