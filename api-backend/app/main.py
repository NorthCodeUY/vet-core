# api-backend/app/main.py
"""
=============================================================================
ENTRYPOINT PRINCIPAL DE LA API (FASTAPI)
=============================================================================
Orquestador del ciclo de vida de la aplicación:
- Carga declarativa del grafo de modelos SQLAlchemy.
- Inicialización DDL y gestión del ciclo de vida (Lifespan).
- Configuración de seguridad perimetral y middleware CORS.
- Registro unificado de routers bajo el prefijo '/api'.
- Montaje de almacenamiento estático local con auto-creación de directorios.
- Endpoint de comprobación de salud (Health Check) para orquestadores.
"""

import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

# 1. Carga explícita del grafo completo de modelos antes de inicializar DDL
import app.models  # noqa: F401
from app.config import settings
from app.database import Base, engine
from app.router import (
    auth_router,
    categoria_route,
    ia_route,
    producto_router,
    subcategoria_route,
)

# 2. Configuración del Logging Centralizado con Identidad de Tenant
logging.basicConfig(
    level=logging.INFO,
    format=f"%(asctime)s - [{settings.PROJECT_NAME}] - %(levelname)s - %(message)s",
)
logger = logging.getLogger(__name__)


# 3. Gestión Estructurada del Ciclo de Vida (Startup / Shutdown)
@asynccontextmanager
async def lifespan(app: FastAPI):
    """Ejecuta la sincronización DDL segura al arrancar el contenedor."""
    logger.info("Iniciando verificación y sincronización DDL de PostgreSQL...")
    Base.metadata.create_all(bind=engine)
    logger.info("Esquema relacional verificado satisfactoriamente.")
    yield
    logger.info("Cerrando recursos del servidor ASGI...")


# 4. Instanciación Central de FastAPI
app = FastAPI(
    title=settings.PROJECT_NAME,
    description="Motor central SaaS para Catálogo, Pedidos e Inventario Multitenant",
    version="1.0.0",
    docs_url="/docs" if settings.ENV_MODE == "development" else None,
    redoc_url="/redoc" if settings.ENV_MODE == "development" else None,
    lifespan=lifespan,
)


# 5. Configuración del Middleware de Seguridad CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=settings.CORS_ALLOW_CREDENTIALS,
    allow_methods=["*"],
    allow_headers=["*"],
)


# 6. Registro Modular de Routers (Prefijo Global /api)
app.include_router(auth_router.router, prefix="/api")
app.include_router(producto_router.router, prefix="/api")
app.include_router(categoria_route.router, prefix="/api")
app.include_router(subcategoria_route.router, prefix="/api")
app.include_router(ia_route.router, prefix="/api")


# 7. Montaje de Almacenamiento Estático Local (Fallback Multimedia)
static_dir = Path("app/static")
static_dir.mkdir(parents=True, exist_ok=True)
app.mount("/static", StaticFiles(directory=str(static_dir)), name="static")


# 8. Endpoint de Sondeo de Salud (Health Check)
@app.get(
    "/",
    tags=["Health Check"],
    status_code=status.HTTP_200_OK,
    summary="Comprobación de operatividad del nodo",
)
def read_root() -> dict[str, str]:
    """Endpoint de sondeo para balanceadores de carga, Docker y monitoreo externo."""
    return {
        "status": "online",
        "service": settings.PROJECT_NAME,
        "mode": settings.ENV_MODE,
        "tenant_id": settings.RESOLVED_TENANT_ID,
    }