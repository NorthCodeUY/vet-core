# api-backend/scripts/gestionar_usuarios.py
"""
=============================================================================
CLI ADMINISTRATIVO UNIFICADO: GESTIÓN DE USUARIOS POR TENANT
=============================================================================
Herramienta centralizada y con menú interactivo para administrar usuarios:
1. Listar todos los usuarios registrados.
2. Crear un nuevo usuario / administrador.
3. Modificar credenciales (email o contraseña) de un usuario existente.
4. Eliminar (o desactivar) un usuario.

Uso interactivo (dentro del contenedor o en local):
    python scripts/gestionar_usuarios.py --tenant ecopercha
    docker exec -it backend_ecopercha python scripts/gestionar_usuarios.py --tenant ecopercha
"""

import argparse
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

LEGACY_ENVS: dict[str, str] = {
    "veterinariabeltrameli": ".env.veterinaria",
    "flordeloto": ".env.flordeloto",
    "ecopercha": ".env.ecopercha",
    "apjoyas": ".env.apjoyas",
}

os.chdir(API_DIR)
if str(API_DIR) not in sys.path:
    sys.path.insert(0, str(API_DIR))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Gestor unificado de usuarios (Listar, Crear, Modificar, Eliminar)."
    )
    parser.add_argument(
        "--tenant",
        default="veterinaria",
        help="Slug del tenant (ej: ecopercha, apjoyas, veterinaria)",
    )
    return parser.parse_args()


def resolve_tenant_env(raw_tenant: str) -> tuple[str, Path]:
    key = raw_tenant.strip().lower()
    tenant_slug = ALIASES.get(key, key)
    in_docker = Path("/.dockerenv").exists() or os.environ.get("IS_DOCKER") == "true"
    env_file_env = os.environ.get("ENV_FILE")

    if in_docker:
        if env_file_env and Path(env_file_env).is_file():
            return tenant_slug, Path(env_file_env)
        elif (API_DIR / ".env").is_file():
            return tenant_slug, API_DIR / ".env"
        return tenant_slug, API_DIR / f".env.{tenant_slug}"

    new_env = CLIENTS_DIR / tenant_slug / ".env"
    if new_env.is_file():
        return tenant_slug, new_env
    
    legacy_name = LEGACY_ENVS.get(tenant_slug, f".env.{tenant_slug}")
    return tenant_slug, API_DIR / legacy_name


def main():
    args = parse_args()
    tenant_slug, env_path = resolve_tenant_env(args.tenant)

    if not env_path.is_file():
        print(f"❌ Error: Archivo de configuración '{env_path}' no existe.")
        sys.exit(1)

    os.environ["ENV_FILE"] = str(env_path)
    load_dotenv(dotenv_path=env_path, override=True)
    if not Path("/.dockerenv").exists() and os.environ.get("IS_DOCKER") != "true":
        os.environ["IS_DOCKER"] = "false"
        os.environ["DB_HOST"] = "localhost"

    from sqlalchemy import select
    from sqlalchemy.orm import sessionmaker
    from app.database import Base, engine
    import app.models  # noqa: F401
    from app.models.user_model import UserModel
    from app.security import get_password_hash
    from app.repositories.user_repo import find_users_by_identifier, update_user_credentials

    Base.metadata.create_all(bind=engine)
    SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    db = SessionLocal()

    try:
        print("\n" + "=" * 60)
        print(f"👥 [GESTIÓN DE USUARIOS] - TENANT: [{tenant_slug.upper()}]")
        print(f"📄 Config : {env_path}")
        print("=" * 60)
        print("1. 📋 Listar usuarios registrados")
        print("2. ➕ Crear nuevo usuario / administrador")
        print("3. ✏️  Modificar credenciales (Email / Contraseña / Nombre)")
        print("4. 🗑️  Eliminar usuario")
        
        opcion = input("\n👉 Selecciona una opción (1, 2, 3 o 4): ").strip()

        # =====================================================================
        # 1. LISTAR USUARIOS
        # =====================================================================
        if opcion == "1":
            usuarios = db.scalars(select(UserModel)).all()
            if not usuarios:
                print("📭 No hay usuarios registrados en este tenant.")
                return
            print("\n" + "=" * 90)
            for u in usuarios:
                estado = "🟢 Activo" if u.usu_activo else "🔴 Inactivo"
                print(f"ID: {u.usu_id} | Email: {u.usu_email} | Nombre: {u.usu_nombre} | Rol: {u.usu_rol} | {estado}")
            print("=" * 90)

        # =====================================================================
        # 2. CREAR USUARIO
        # =====================================================================
        elif opcion == "2":
            print("\n--- ➕ Alta de Nuevo Usuario ---")
            email = input("📧 Email / Usuario de login: ").strip().lower()
            if not email:
                print("❌ El email es obligatorio.")
                return

            password = input("🔑 Contraseña (mín. 6 caracteres): ").strip()
            if len(password) < 6:
                print("❌ La contraseña debe tener al menos 6 caracteres.")
                return

            nombre = input("👤 Nombre completo [Administrador General]: ").strip() or "Administrador General"
            rol = input("🛡️  Rol (ADMIN / USER) [ADMIN]: ").strip().upper() or "ADMIN"

            usuario_existente = db.scalars(select(UserModel).where(UserModel.usu_email == email)).first()
            if usuario_existente:
                print(f"⚠️  El usuario '{email}' ya existe.")
                return

            nuevo_usuario = UserModel(
                usu_email=email,
                usu_password_hash=get_password_hash(password),
                usu_nombre=nombre,
                usu_nombre_mostrar=nombre.split()[0],
                usu_rol=rol,
                usu_activo=True,
            )
            db.add(nuevo_usuario)
            db.commit()
            print(f"\n✅ Usuario '{email}' creado exitosamente con rol {rol}.")

        # =====================================================================
        # 3. MODIFICAR CREDENCIALES
        # =====================================================================
        elif opcion == "3":
            print("\n--- ✏️ Modificar Credenciales ---")
            identificador = input("🔍 Email o nombre actual del usuario a modificar: ").strip()
            coincidencias = find_users_by_identifier(db, identificador)

            if not coincidencias:
                print(f"❌ No se encontró ningún usuario con '{identificador}'.")
                return

            if len(coincidencias) > 1:
                print("⚠️ Múltiples usuarios coinciden. Usa el email exacto:")
                for u in coincidencias:
                    print(f"   - ID={u.usu_id} | email={u.usu_email} | nombre={u.usu_nombre}")
                return

            usuario = coincidencias[0]
            print(f"👤 Encontrado: ID={usuario.usu_id} | {usuario.usu_email} ({usuario.usu_nombre})")

            nuevo_email = input("📧 Nuevo email (deja vacío o '-' para mantener): ").strip().lower()
            nuevo_email = None if not nuevo_email or nuevo_email == "-" else nuevo_email

            nueva_password = input("🔑 Nueva contraseña (deja vacío o '-' para mantener): ").strip()
            nueva_password = None if not nueva_password or nueva_password == "-" else nueva_password
            if nueva_password and len(nueva_password) < 6:
                print("❌ La contraseña debe tener al menos 6 caracteres.")
                return

            nuevo_nombre = input("👤 Nuevo nombre (deja vacío o '-' para mantener): ").strip()
            nuevo_nombre = None if not nuevo_nombre or nuevo_nombre == "-" else nuevo_nombre

            if not any([nuevo_email, nueva_password, nuevo_nombre]):
                print("ℹ️ No se especificó ningún cambio.")
                return

            update_user_credentials(
                db=db,
                usuario=usuario,
                nuevo_email=nuevo_email,
                nueva_password=nueva_password,
                nuevo_nombre=nuevo_nombre,
            )
            print(f"\n✅ Credenciales actualizadas correctamente para el ID={usuario.usu_id}.")

        # =====================================================================
        # 4. ELIMINAR USUARIO
        # =====================================================================
        elif opcion == "4":
            print("\n--- 🗑️ Eliminar Usuario ---")
            identificador = input("🔍 Email o ID exacto del usuario a eliminar: ").strip()
            coincidencias = find_users_by_identifier(db, identificador)

            if not coincidencias:
                print(f"❌ No se encontró ningún usuario con '{identificador}'.")
                return

            usuario = coincidencias[0]
            confirmacion = input(f"⚠️ ¿Estás seguro de eliminar al usuario '{usuario.usu_email}'? (s/N): ").strip().lower()
            if confirmacion == "s":
                db.delete(usuario)
                db.commit()
                print(f"🗑️ Usuario '{usuario.usu_email}' eliminado correctamente de la base de datos.")
            else:
                print("Operación cancelada.")
        else:
            print("❌ Opción no válida.")

    except Exception as exc:
        db.rollback()
        print(f"\n❌ Error en la gestión de usuarios: {exc}\n")
    finally:
        db.close()


if __name__ == "__main__":
    main()