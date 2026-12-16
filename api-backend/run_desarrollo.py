"""
=============================================================================
ORQUESTADOR DE ENTORNO DE DESARROLLO MULTI-TENANT (run_desarrollo.py)
=============================================================================
Script CLI para desarrollo local con auto-aprovisionamiento de infraestructura:
1. Resuelve automáticamente clients/<tenant>/.env (con fallback a .env.<tenant>).
2. Verifica y crea la base de datos física si no existe.
3. Crea tablas nuevas definidas en los modelos.
4. Auto-sincroniza columnas faltantes (Auto-Migración no destructiva).
5. Lanza Uvicorn con recarga en vivo (Hot-Reload).
"""

import os
import sys
from pathlib import Path
import uvicorn
import psycopg2
from psycopg2.extensions import ISOLATION_LEVEL_AUTOCOMMIT
from dotenv import load_dotenv

API_DIR = Path(__file__).resolve().parent
ROOT_DIR = API_DIR.parent
CLIENTS_DIR = ROOT_DIR / "clients"

# Alias opcionales para slugs cortos o nombres históricos
ALIASES: dict[str, str] = {
    "veterinaria": "veterinariabeltrameli",
    "valeria": "veterinariabeltrameli",
}

LEGACY_ENVS: dict[str, str] = {
    "veterinariabeltrameli": ".env.veterinaria",
    "flordeloto": ".env.flordeloto",
    "ecopercha": ".env.ecopercha", # <!> esto porque haora sigue aca si yho lo cambie no me uqeda claro 
    "apjoyas": ".env.apjoyas",
}


def resolve_env_path(raw_tenant: str) -> tuple[str, Path]:
    """Resuelve primero clients/<tenant>/.env y hace fallback a .env.<tenant>."""
    key = raw_tenant.strip().lower()
    tenant_slug = ALIASES.get(key, key)

    new_env = CLIENTS_DIR / tenant_slug / ".env"
    if new_env.is_file():
        return tenant_slug, new_env

    legacy_name = LEGACY_ENVS.get(tenant_slug, f".env.{tenant_slug}")
    legacy_env = API_DIR / legacy_name
    if legacy_env.is_file():
        return tenant_slug, legacy_env

    return tenant_slug, new_env


def list_available_tenants() -> list[str]:
    tenants: set[str] = set()
    if CLIENTS_DIR.is_dir():
        for item in CLIENTS_DIR.iterdir():
            if item.is_dir() and not item.name.startswith("_") and (item / ".env").is_file():
                tenants.add(item.name)
    for slug, legacy_file in LEGACY_ENVS.items():
        if (API_DIR / legacy_file).is_file():
            tenants.add(slug)
    return sorted(tenants)


def prompt_create_database() -> None:
    """Verifica si la base de datos existe; si no, la crea de forma interactiva."""
    db_name: str | None = os.getenv("DB_NAME")
    db_user: str = os.getenv("DB_USER", "postgres")
    db_password: str = os.getenv("DB_PASSWORD", "")
    db_host: str = os.getenv("DB_HOST", "localhost")
    db_port: str = os.getenv("DB_PORT", "5432")

    if not db_name:
        print("\n❌ Error: La variable 'DB_NAME' no está definida en el archivo de entorno.\n")
        sys.exit(1)

    try:
        conn = psycopg2.connect(
            dbname="postgres",
            user=db_user,
            password=db_password,
            host=db_host,
            port=db_port,
        )
        conn.set_isolation_level(ISOLATION_LEVEL_AUTOCOMMIT)
        cursor = conn.cursor()

        cursor.execute("SELECT 1 FROM pg_database WHERE datname = %s;", (db_name,))
        exists = cursor.fetchone()

        if not exists:
            print("\n" + "!" * 70)
            print(f"⚠️  Base de datos objetivo no encontrada: '{db_name}'")
            print("!" * 70)
            opcion = input(f"¿Desea crear la base de datos '{db_name}' ahora? (s/n): ").strip().lower()

            if opcion in ["s", "si", "y", "yes"]:
                cursor.execute(f'CREATE DATABASE "{db_name}";')
                print(f"✅ Base de datos '{db_name}' creada exitosamente.")
            else:
                print("\n⛔ Inicio abortado.\n")
                sys.exit(0)

        cursor.close()
        conn.close()

    except psycopg2.OperationalError as err:
        print(f"\n❌ Error de conexión a PostgreSQL: {err}")
        sys.exit(1)


def auto_sync_schema() -> None:
    """
    Inspecciona la base de datos conectada y compara contra los modelos de SQLAlchemy.
    Si agregaste columnas nuevas a tus modelos, ejecuta automáticamente ALTER TABLE
    sin borrar ni alterar los registros existentes.
    """
    from sqlalchemy import inspect, text
    import app.models  # noqa: F401 - Carga todo el registro de entidades ORM
    from app.database import engine, Base

    Base.metadata.create_all(bind=engine)

    inspector = inspect(engine)
    tablas_existentes = inspector.get_table_names()

    with engine.connect() as conn:
        for nombre_tabla, tabla in Base.metadata.tables.items():
            if nombre_tabla in tablas_existentes:
                columnas_en_db = {col["name"] for col in inspector.get_columns(nombre_tabla)}

                for columna in tabla.columns:
                    if columna.name not in columnas_en_db:
                        tipo_sql = columna.type.compile(engine.dialect)
                        sql_alter = f'ALTER TABLE "{nombre_tabla}" ADD COLUMN IF NOT EXISTS "{columna.name}" {tipo_sql};'

                        print(f"[*] Sincronización automática: Agregando columna '{columna.name}' a la tabla '{nombre_tabla}'...")
                        conn.execute(text(sql_alter))
                        conn.commit()
                        print(f"✅ Columna '{columna.name}' añadida con éxito.")


def main() -> None:
    # Asegura que los imports 'app.*' y uvicorn funcionen aunque se ejecute desde vet-core/
    os.chdir(API_DIR)
    if str(API_DIR) not in sys.path:
        sys.path.insert(0, str(API_DIR))

    if len(sys.argv) < 2:
        disponibles = " | ".join(list_available_tenants()) or "<slug_cliente>"
        print("\n❌ Falta especificar el tenant.")
        print(f"👉 Uso: python api-backend/run_desarrollo.py [{disponibles}]\n")
        sys.exit(1)

    tenant_slug, env_path = resolve_env_path(sys.argv[1])

    if not env_path.is_file():
        disponibles = " | ".join(list_available_tenants())
        print(f"\n❌ Error: No se encontró entorno para '{tenant_slug}' en '{env_path}'.")
        if disponibles:
            print(f"👉 Disponibles: {disponibles}\n")
        sys.exit(1)

    load_dotenv(dotenv_path=env_path, override=True)
    os.environ["IS_DOCKER"] = "false"
    os.environ["DB_HOST"] = "localhost"
    os.environ["ENV_MODE"] = "development"

    prompt_create_database()
    auto_sync_schema()

    port: int = int(os.getenv("APP_PORT", 8000))

    print("=" * 70)
    print("🚀 [NORTHCODE SAAS] - BACKEND AGNOSTICO EN DESARROLLO")
    print(f"🏢 Tenant Activo  : {tenant_slug.upper()}")
    print(f"📄 Archivo Config : {env_path}")
    print(f"🌐 URL Local      : http://localhost:{port}")
    print(f"📚 Documentación  : http://localhost:{port}/docs")
    print("=" * 70)

    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=port,
        reload=True,
        log_level="info",
    )


if __name__ == "__main__":
    main()