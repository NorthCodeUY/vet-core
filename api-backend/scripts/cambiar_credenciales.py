# api-backend/scripts/cambiar_credenciales.py
"""
=============================================================================
CLI ADMINISTRATIVO: CAMBIO DE USUARIO Y CONTRASEÑA POR TENANT
=============================================================================
Uso:
    python scripts/cambiar_credenciales.py <tenant> <usuario_actual> <nuevo_email> <nueva_password> [--nombre "Nuevo Nombre"] [--docker]

Ejemplos:
    python scripts/cambiar_credenciales.py ecopercha admin@ecopercha.com dueno@ecopercha.com NuevaClave2026
    python scripts/cambiar_credenciales.py veterinaria "Administrador General" - NuevaClave2026
"""

import argparse
import os
import sys
from dotenv import load_dotenv


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Cambia el usuario (email) y/o contraseña en la BD de un tenant."
    )
    parser.add_argument("tenant", help="Slug del tenant (ej: veterinaria, ecopercha)")
    parser.add_argument("usuario_actual", help="Email o nombre actual del usuario a modificar")
    parser.add_argument("nuevo_email", help="Nuevo email/usuario de login (usa '-' para mantener)")
    parser.add_argument("nueva_password", help="Nueva contraseña min. 6 chars (usa '-' para mantener)")
    parser.add_argument("--nombre", default=None, help="Nuevo nombre visible/completo opcional")
    parser.add_argument(
        "--docker",
        action="store_true",
        help="Mantener DB_HOST del .env (usar cuando se ejecuta con docker exec)",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    tenant_key = args.tenant.strip().lower()
    env_path = f".env.{tenant_key}"

    if not os.path.exists(env_path):
        print(f"❌ Error: No existe '{env_path}'.")
        sys.exit(1)

    root_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
    sys.path.append(root_dir)

    os.environ["ENV_FILE"] = env_path
    load_dotenv(dotenv_path=env_path, override=True)
    if not args.docker:
        os.environ["IS_DOCKER"] = "false"
        os.environ["DB_HOST"] = "localhost"

    nuevo_email = None if args.nuevo_email.strip() == "-" else args.nuevo_email.strip().lower()
    nueva_password = None if args.nueva_password.strip() == "-" else args.nueva_password.strip()

    if nueva_password is not None and len(nueva_password) < 6:
        print("❌ Error: La contraseña debe tener al menos 6 caracteres.")
        sys.exit(1)

    if not any([nuevo_email, nueva_password, args.nombre]):
        print("❌ Error: No se indicó ningún cambio (email, contraseña ni --nombre).")
        sys.exit(1)

    from sqlalchemy.orm import sessionmaker
    import app.models  # noqa: F401
    from app.database import engine
    from app.repositories   .user_repo import find_users_by_identifier, update_user_credentials

    SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    db = SessionLocal()

    try:
        coincidencias = find_users_by_identifier(db, args.usuario_actual)
        if not coincidencias:
            print(f"❌ No se encontró ningún usuario con '{args.usuario_actual}' en [{tenant_key}].")
            sys.exit(1)

        if len(coincidencias) > 1:
            print("⚠️ Múltiples usuarios coinciden con ese nombre. Usa el email exacto:")
            for u in coincidencias:
                print(f"   - ID={u.usu_id} | email={u.usu_email} | nombre={u.usu_nombre} | rol={u.usu_rol}")
            sys.exit(1)

        usuario = coincidencias[0]
        actualizado = update_user_credentials(
            db=db,
            usuario=usuario,
            nuevo_email=nuevo_email,
            nueva_password=nueva_password,
            nuevo_nombre=args.nombre,
        )
        print(
            f"✅ Credenciales actualizadas en [{tenant_key.upper()}]: "
            f"ID={actualizado.usu_id} | login={actualizado.usu_email} | nombre={actualizado.usu_nombre}"
        )
    except (ValueError, PermissionError) as exc:
        print(f"❌ {exc}")
        sys.exit(1)
    except Exception as exc:
        db.rollback()
        print(f"❌ Error inesperado: {exc}")
        sys.exit(1)
    finally:
        db.close()


if __name__ == "__main__":
    main()
    