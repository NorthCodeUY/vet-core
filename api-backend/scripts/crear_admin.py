"""
=============================================================================
CLI ADMINISTRATIVO: CREACIÓN DE SUPERUSUARIOS / ADMINISTRADORES
=============================================================================
Uso:
    docker exec -it backend_<slug> python scripts/crear_admin.py <slug> admin@<slug>.com ClaveSegura
    python api-backend/scripts/crear_admin.py <slug> admin@<slug>.com ClaveSegura
"""

import os
import sys
from pathlib import Path
from dotenv import load_dotenv

API_DIR = Path(__file__).resolve().parent.parent
ROOT_DIR = API_DIR.parent
CLIENTS_DIR = ROOT_DIR / "clients"

ALIASES: dict[str, str] = {
    "veterinaria": "veterinariabeltrameli",
    "valeria": "veterinariabeltrameli",
    "apjoya": "apjoyas",
}

# 1. Validación de parámetros de línea de comandos
if len(sys.argv) < 4:
    print("\n❌ Parámetros insuficientes.")
    print("👉 Uso correcto: python scripts/crear_admin.py [tenant] [email] [password]\n")
    sys.exit(1)

raw_tenant = sys.argv[1].strip().lower()
tenant_slug = ALIASES.get(raw_tenant, raw_tenant)
email = sys.argv[2].strip().lower()
password = sys.argv[3].strip()






# 2. Resolución inteligente del archivo .env (Compatible con Docker Inmutable y Desarrollo Local)
os.chdir(API_DIR)
if str(API_DIR) not in sys.path:
    sys.path.insert(0, str(API_DIR))

# Detección moderna de Docker: verifica variable ENV_FILE inyectada por docker-compose o /.dockerenv
env_file_env = os.environ.get("ENV_FILE")
in_docker = (
    Path("/.dockerenv").exists() 
    or os.environ.get("IS_DOCKER") == "true" 
    or env_file_env == "/app/.env"
)

if in_docker:
    # 1. Si Docker Compose inyectó ENV_FILE=/app/.env y el archivo está montado (:ro)
    if env_file_env and Path(env_file_env).is_file():
        env_path = Path(env_file_env)
    # 2. Fallback a /app/.env
    elif (API_DIR / ".env").is_file():
        env_path = API_DIR / ".env"
    else:
        env_path = None

    if env_path:
        load_dotenv(dotenv_path=env_path, override=True)
        print(f"[*] Entorno Docker: configuración cargada desde {env_path}")
    else:
        print(f"[*] Entorno Docker: variables leídas directamente desde memoria (os.environ).")
else:
    # Fuera de Docker (desarrollo local en PC): busca en clients/<tenant>/.env
    new_env = CLIENTS_DIR / tenant_slug / ".env"
    if new_env.is_file():
        env_path = new_env
    else:
        legacy_name = LEGACY_ENVS.get(tenant_slug, f".env.{tenant_slug}")
        env_path = API_DIR / legacy_name

    if not env_path.is_file():
        print(f"❌ Error: Archivo de configuración '{env_path}' no existe.")
        sys.exit(1)

    os.environ["ENV_FILE"] = str(env_path)
    load_dotenv(dotenv_path=env_path, override=True)
    os.environ["IS_DOCKER"] = "false"
    os.environ["DB_HOST"] = "localhost"










# 3. Imports diferidos: se ejecutan después de que las variables están en os.environ
from sqlalchemy import select
from sqlalchemy.orm import sessionmaker
from app.database import Base, engine
import app.models  # noqa: F401 - Registra modelos en Base.metadata
from app.models.user_model import UserModel
from app.security import get_password_hash


def main() -> None:
    print(f"[*] Verificando esquema relacional en base de datos de [{tenant_slug.upper()}]...")
    Base.metadata.create_all(bind=engine)

    Session = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    db = Session()

    try:
        stmt = select(UserModel).where(UserModel.usu_email == email)
        usuario_existente = db.scalars(stmt).first()

        password_hasheada = get_password_hash(password)

        if usuario_existente:
            print(f"[*] El usuario '{email}' ya existe. Actualizando contraseña y elevando a ADMIN...")
            usuario_existente.usu_password_hash = password_hasheada
            usuario_existente.usu_rol = "ADMIN"
            usuario_existente.usu_activo = True
        else:
            print(f"[*] Creando nuevo Superusuario ADMIN para [{tenant_slug.upper()}]...")
            nuevo_admin = UserModel(
                usu_email=email,
                usu_password_hash=password_hasheada,
                usu_nombre="Administrador General",
                usu_nombre_mostrar="Admin",
                usu_rol="ADMIN",
                usu_activo=True,
            )
            db.add(nuevo_admin)

        db.commit()
        print(f"✅ Administrador '{email}' configurado exitosamente en [{tenant_slug.upper()}].\n")

    except Exception as e:
        db.rollback()
        print(f"❌ Error al crear el administrador: {e}")
        sys.exit(1)
    finally:
        db.close()


if __name__ == "__main__":
    main()