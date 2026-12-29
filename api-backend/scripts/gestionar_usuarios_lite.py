# api-backend/scripts/gestionar_usuarios_lite.py
"""
=============================================================================
CLI LITE PARA GESTIÓN DE USUARIOS (Utilizando app/security.py oficial)
=============================================================================
Administra los usuarios del tenant conectándose a la BD local y utilizando
las funciones oficiales de hashing de contraseñas de FastAPI (Bcrypt nativo).
"""

import argparse
import os
import sys
from pathlib import Path

# Configuramos el path para poder importar módulos de la app
API_DIR = Path(__file__).resolve().parent.parent
ROOT_DIR = API_DIR.parent
CLIENTS_DIR = ROOT_DIR / "clients"

if str(API_DIR) not in sys.path:
    sys.path.insert(0, str(API_DIR))

from sqlalchemy import create_engine, Column, Integer, String, Boolean, select
from sqlalchemy.orm import sessionmaker, declarative_base

# Importamos el hasher oficial de FastAPI (evita conflictos de Passlib/Bcrypt)
from app.security import get_password_hash

Base = declarative_base()

class UserModelLite(Base):
    __tablename__ = "usuarios"
    usu_id = Column(Integer, primary_key=True, index=True)
    usu_email = Column(String, unique=True, index=True, nullable=False)
    usu_password_hash = Column(String, nullable=False)
    usu_nombre = Column(String, nullable=False)
    usu_nombre_mostrar = Column(String, nullable=True)
    usu_rol = Column(String, default="USER")
    usu_activo = Column(Boolean, default=True)


def parse_args():
    parser = argparse.ArgumentParser(description="Gestor LITE oficial de usuarios por Tenant.")
    parser.add_argument("--tenant", default="deco-familia", help="Slug del tenant")
    return parser.parse_args()


def get_env_path(tenant: str) -> Path:
    env_path = CLIENTS_DIR / tenant / ".env"
    if env_path.is_file():
        return env_path
    legacy = API_DIR / f".env.{tenant}"
    if legacy.is_file():
        return legacy
    return API_DIR / ".env"


def load_env_vars(env_path: Path) -> dict:
    env_vars = {}
    with open(env_path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if "=" in line:
                if "#" in line:
                    line = line.split("#")[0].strip()
                k, v = line.split("=", 1)
                env_vars[k.strip()] = v.strip().strip('"').strip("'")
    return env_vars


def main():
    args = parse_args()
    env_path = get_env_path(args.tenant)

    if not env_path.is_file():
        print(f"❌ Error: No se encontró el archivo .env para el tenant '{args.tenant}' en {env_path}")
        return

    env_vars = load_env_vars(env_path)

    db_user = env_vars.get("DB_USER", "postgres")
    db_pass = env_vars.get("DB_PASSWORD", "")
    db_name = env_vars.get("DB_NAME", "postgres")
    db_host = env_vars.get("DB_HOST", "localhost")
    db_port = env_vars.get("DB_PORT", "5432")

    if not Path("/.dockerenv").exists():
        db_host = "localhost"

    db_url = f"postgresql://{db_user}:{db_pass}@{db_host}:{db_port}/{db_name}"

    print("\n" + "=" * 60)
    print(f"👥 [GESTIÓN OFICIAL] - TENANT: [{args.tenant.upper()}]")
    print(f"📄 Config : {env_path}")
    print(f"🌐 Conexión DB: postgresql://{db_user}:****@{db_host}:{db_port}/{db_name}")
    print("=" * 60)

    try:
        engine = create_engine(db_url)
        SessionLocal = sessionmaker(bind=engine)
        db = SessionLocal()
    except Exception as e:
        print(f"❌ Error al conectar a la base de datos: {e}")
        return

    try:
        print("1. 📋 Listar usuarios registrados")
        print("2. ➕ Crear nuevo usuario / administrador")
        print("3. ✏️  Modificar contraseña de un usuario")
        print("4. 🗑️  Eliminar usuario")
        
        opcion = input("\n👉 Selecciona una opción (1, 2, 3 o 4): ").strip()

        if opcion == "1":
            usuarios = db.scalars(select(UserModelLite)).all()
            if not usuarios:
                print("📭 No hay usuarios registrados.")
                return
            print("\n" + "=" * 90)
            for u in usuarios:
                estado = "🟢 Activo" if u.usu_activo else "🔴 Inactivo"
                print(f"ID: {u.usu_id} | Email: {u.usu_email} | Nombre: {u.usu_nombre} | Rol: {u.usu_rol} | {estado}")
            print("=" * 90)

        elif opcion == "2":
            print("\n--- ➕ Alta de Nuevo Usuario ---")
            email = input("📧 Email / Usuario: ").strip().lower()
            password = input("🔑 Contraseña (mín. 6 caracteres): ").strip()
            nombre = input("👤 Nombre completo [Admin]: ").strip() or "Administrador"
            rol = input("🛡️  Rol (ADMIN / USER) [ADMIN]: ").strip().upper() or "ADMIN"

            existe = db.scalars(select(UserModelLite).where(UserModelLite.usu_email == email)).first()
            if existe:
                print(f"⚠️ El usuario '{email}' ya existe.")
                return

            nuevo = UserModelLite(
                usu_email=email,
                usu_password_hash=get_password_hash(password),
                usu_nombre=nombre,
                usu_nombre_mostrar=nombre.split()[0],
                usu_rol=rol,
                usu_activo=True,
            )
            db.add(nuevo)
            db.commit()
            print(f"\n✅ Usuario '{email}' creado con éxito.")

        elif opcion == "3":
            print("\n--- ✏️ Modificar Contraseña ---")
            email = input("🔍 Email exacto del usuario: ").strip().lower()
            usuario = db.scalars(select(UserModelLite).where(UserModelLite.usu_email == email)).first()
            if not usuario:
                print(f"❌ No se encontró el usuario '{email}'.")
                return

            nueva_pass = input("🔑 Nueva contraseña (mín. 6 caracteres): ").strip()
            if len(nueva_pass) < 6:
                print("❌ Mínimo 6 caracteres.")
                return

            usuario.usu_password_hash = get_password_hash(nueva_pass)
            db.commit()
            print(f"\n✅ Contraseña actualizada y hasheada correctamente para '{email}'.")

        elif opcion == "4":
            print("\n--- 🗑️ Eliminar Usuario ---")
            email = input("🔍 Email exacto del usuario a eliminar: ").strip().lower()
            usuario = db.scalars(select(UserModelLite).where(UserModelLite.usu_email == email)).first()
            if not usuario:
                print(f"❌ No se encontró el usuario '{email}'.")
                return

            confirm = input(f"⚠️ ¿Eliminar a '{email}'? (s/N): ").strip().lower()
            if confirm == "s":
                db.delete(usuario)
                db.commit()
                print(f"🗑️ Usuario eliminado.")
            else:
                print("Operación cancelada.")
        else:
            print("❌ Opción no válida.")

    except Exception as e:
        db.rollback()
        print(f"❌ Error en la ejecución: {e}")
    finally:
        db.close()


if __name__ == "__main__":
    main()