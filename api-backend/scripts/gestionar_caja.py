# api-backend/scripts/gestionar_caja.py
"""
=============================================================================
CLI LOGÍSTICO: GESTIÓN UNIFICADA DE CAJAS (ALTA, ASOCIACIÓN, VACIADO Y LISTADO)
=============================================================================
Herramienta de consola unificada para administrar todo el flujo logístico:
1. Crear una nueva caja y generar su código QR físico.
2. Listar cajas existentes con cálculo automático de rangos continuos (ej: 36 al 50).
3. Agregar productos por rangos de IDs a una caja específica (ej: 1 a 30).
4. Vaciar una caja por completo ante errores de carga.

Uso (desde vet-core/ o api-backend/):
    python api-backend/scripts/gestionar_caja.py --tenant ecopercha
    docker exec -it backend_ecopercha python scripts/gestionar_caja.py --tenant ecopercha
"""

import argparse
import os
import sys
import uuid
from pathlib import Path

import qrcode
from dotenv import load_dotenv

API_DIR = Path(__file__).resolve().parent.parent
ROOT_DIR = API_DIR.parent
CLIENTS_DIR = ROOT_DIR / "clients"

ALIASES: dict[str, str] = {
    "veterinaria": "veterinariabeltrameli",
    "valeria": "veterinariabeltrameli",
    "apjoyas": "apjoyas",
}

LEGACY_ENVS: dict[str, str] = {
    "veterinariabeltrameli": ".env.veterinaria",
    "flordeloto": ".env.flordeloto",
    "ecopercha": ".env.ecopercha",
    "apjoyas": ".env.apjoyas",
}

# Asegura imports 'app.*' aunque se ejecute desde vet-core/
os.chdir(API_DIR)
if str(API_DIR) not in sys.path:
    sys.path.insert(0, str(API_DIR))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Gestor unificado de cajas logísticas, creación de QR e ítems por lotes."
    )
    parser.add_argument(
        "--tenant",
        default="veterinaria",
        help="Slug del tenant (ej: ecopercha, apjoyas, veterinariabeltrameli)",
    )
    return parser.parse_args()


def resolve_tenant_paths(raw_tenant: str) -> tuple[str, Path, Path, bool]:
    key = raw_tenant.strip().lower()
    tenant_slug = ALIASES.get(key, key)
    in_docker = Path("/.dockerenv").exists()

    if in_docker:
        env_path = API_DIR / ".env"
        qr_dir = API_DIR / "static" / "qrs_cajas"
        return tenant_slug, env_path, qr_dir, True

    new_env = CLIENTS_DIR / tenant_slug / ".env"
    if new_env.is_file():
        qr_dir = CLIENTS_DIR / tenant_slug / "assets" / "qrs_cajas"
        return tenant_slug, new_env, qr_dir, False

    legacy_name = LEGACY_ENVS.get(tenant_slug, f".env.{tenant_slug}")
    legacy_env = API_DIR / legacy_name
    qr_dir = API_DIR / "static" / key / "qrs_cajas"
    return tenant_slug, legacy_env, qr_dir, False


def parsear_rango_ids(rango_str: str) -> list[int]:
    """
    Convierte un string de rangos (ej: '1 a 30, 56 a 60, 70') en una lista plana de IDs enteros.
    """
    ids: set[int] = set()
    partes = rango_str.split(",")
    for parte in partes:
        parte = parte.strip()
        if not parte:
            continue
        if " a " in parte or " al " in parte or "-" in parte:
            separador = " a " if " a " in parte else (" al " if " al " in parte else "-")
            sub = parte.split(separador)
            if len(sub) == 2 and sub[0].strip().isdigit() and sub[1].strip().isdigit():
                inicio = int(sub[0].strip())
                fin = int(sub[1].strip())
                for i in range(min(inicio, fin), max(inicio, fin) + 1):
                    ids.add(i)
        elif parte.isdigit():
            ids.add(int(parte))
    return sorted(list(ids))


def comprimir_en_rangos(ids: list[int]) -> str:
    """
    Toma una lista ordenada de IDs (ej: [36, 37, 38, ..., 50, 60, 61, 62]) 
    y los compacta en formato de rangos legibles (ej: '36 a 50, 60 a 62').
    """
    if not ids:
        return "Vacía"

    ids_unicos = sorted(list(set(ids)))
    rangos = []
    inicio = ids_unicos[0]
    fin = ids_unicos[0]

    for i in range(1, len(ids_unicos)):
        if ids_unicos[i] == fin + 1:
            fin = ids_unicos[i]
        else:
            if inicio == fin:
                rangos.append(str(inicio))
            else:
                rangos.append(f"{inicio} a {fin}")
            inicio = ids_unicos[i]
            fin = ids_unicos[i]

    if inicio == fin:
        rangos.append(str(inicio))
    else:
        rangos.append(f"{inicio} a {fin}")

    return ", ".join(rangos)


def main():
    args = parse_args()
    tenant_slug, env_path, qr_output_dir, in_docker = resolve_tenant_paths(args.tenant)

    if not env_path.is_file():
        print(f"❌ Error: No existe el archivo de configuración '{env_path}'.")
        sys.exit(1)

    os.environ["ENV_FILE"] = str(env_path)
    load_dotenv(dotenv_path=env_path, override=True)
    if not in_docker:
        os.environ["IS_DOCKER"] = "false"
        os.environ["DB_HOST"] = "localhost"

    from app.database import SessionLocal
    from app.models.caja_model import CajaModel
    from app.models.caja_item_model import CajaItemModel
    from app.models.producto_model import ProductoModel

    db = SessionLocal()

    try:
        print("\n" + "=" * 60)
        print(f"📦 [SISTEMA LOGÍSTICO] - GESTOR DE CAJAS [{tenant_slug.upper()}]")
        print(f"📄 Config : {env_path}")
        print(f"📁 QRs en : {qr_output_dir}")
        print("=" * 60)
        print("1. ➕ Crear nueva caja (Alta y QR)")
        print("2. 📋 Listar cajas existentes y contenido")
        print("3. ➕ Agregar productos por rango de ID a una caja")
        print("4. 🗑️  Vaciar caja (eliminar todos sus ítems)")

        opcion = input("\n👉 Selecciona una opción (1, 2, 3 o 4): ").strip()

        # =====================================================================
        # OP 1: CREAR NUEVA CAJA
        # =====================================================================
        if opcion == "1":
            print("\n--- ➕ Alta de Nueva Caja ---")
            direccion = input("📍 Dirección física del depósito/casa [OBLIGATORIO]: ").strip()
            while not direccion:
                print("❌ La dirección es obligatoria.")
                direccion = input("📍 Dirección física del depósito/casa: ").strip()

            google_maps_url = input("🗺️  Link de Google Maps / Coordenadas [Opcional]: ").strip() or None
            nombre_caja = input("🏷️  Nombre/Etiqueta (ej: Lote Ropa Verano) [Opcional]: ").strip() or "Caja General"
            referencia = input("🔍 Detalle interno/Referencia (ej: Estante 2) [Opcional]: ").strip() or None

            print("\n--- Datos del Responsable ---")
            contacto_nombre = input("👤 Nombre del responsable [Opcional]: ").strip() or None
            contacto_telefono = input("📞 Teléfono/WhatsApp [Opcional]: ").strip() or None

            codigo_aleatorio = f"CJ-{uuid.uuid4().hex[:6].upper()}"

            nueva_caja = CajaModel(
                caja_codigo=codigo_aleatorio,
                caja_nombre=nombre_caja,
                direccion=direccion,
                deposito_referencia=f"{referencia} | Maps: {google_maps_url}" if google_maps_url else referencia,
                contacto_nombre=contacto_nombre,
                contacto_telefono=contacto_telefono,
                estado="DISPONIBLE",
            )
            db.add(nueva_caja)
            db.commit()
            db.refresh(nueva_caja)

            print("\n" + "-" * 60)
            print("✅ ¡Caja creada exitosamente!")
            print(f"🔑 CÓDIGO DE CAJA   : {nueva_caja.caja_codigo}  <-- (Usa este código para operar)")
            print(f"📍 Dirección        : {direccion}")
            print("-" * 60)

            qr_output_dir.mkdir(parents=True, exist_ok=True)
            qr_file_path = qr_output_dir / f"{nueva_caja.caja_codigo}.png"
            payload_qr = f"CAJA:{nueva_caja.caja_codigo} | Lote:{nombre_caja} | Resp:{contacto_nombre or 'N/A'}"

            img = qrcode.make(payload_qr)
            img.save(str(qr_file_path))
            print(f"🖨️  Código QR guardado en: {qr_file_path.resolve()}\n")

        # =====================================================================
        # OP 2: LISTAR CAJAS (CON RANGOS DE IDs COMPACTOS)
        # =====================================================================
        elif opcion == "2":
            cajas = db.query(CajaModel).all()
            if not cajas:
                print("📭 No hay cajas registradas para este tenant.")
                return
            print("\n" + "=" * 90)
            for c in cajas:
                total_unidades = sum(item.cantidad for item in c.rel_items)
                # Extraer todos los prod_id de los ítems de esta caja y ordenarlos
                ids_en_caja = [item.prod_id for item in c.rel_items]
                rango_formateado = comprimir_en_rangos(ids_en_caja)

                print(f"🔑 Código: {c.caja_codigo} | Etiqueta: {c.caja_nombre} | Dirección: {c.direccion}")
                print(f"👤 Responsable: {c.contacto_nombre or 'N/A'} ({c.contacto_telefono or 'N/A'})")
                print(f"📦 Total unidades: {total_unidades} | 🔢 Rangos de IDs de Productos: [{rango_formateado}]")
                print("-" * 90)
            print("=" * 90)

        # =====================================================================
        # OP 3: AGREGAR PRODUCTOS POR RANGO
        # =====================================================================
        elif opcion == "3":
            codigo = input("\n🔑 Ingresa el código de la caja (ej: CJ-E92E17): ").strip().upper()
            caja = db.query(CajaModel).filter(CajaModel.caja_codigo == codigo).first()
            if not caja:
                print(f"❌ No se encontró ninguna caja con el código '{codigo}'.")
                return

            print(f"📦 Caja encontrada: '{caja.caja_nombre}' (ID: {caja.caja_id})")

            rango_input = input("🔢 Ingresa el rango de IDs de productos (ej: 1 a 30, 45, 50 a 60): ").strip()
            ids_productos = parsear_rango_ids(rango_input)

            if not ids_productos:
                print("❌ No se reconocieron IDs válidos en el rango ingresado.")
                return

            print(f"🔍 IDs analizados a vincular: {ids_productos}")

            agregados = 0
            for prod_id in ids_productos:
                producto = db.query(ProductoModel).filter(ProductoModel.prod_id == prod_id).first()
                if not producto:
                    print(f"⚠️  Advertencia: El producto con ID {prod_id} no existe en la BD. Omitiendo...")
                    continue

                item_existente = db.query(CajaItemModel).filter(
                    CajaItemModel.caja_id == caja.caja_id,
                    CajaItemModel.prod_id == prod_id,
                ).first()

                if item_existente:
                    item_existente.cantidad += 1
                else:
                    nuevo_item = CajaItemModel(
                        caja_id=caja.caja_id,
                        prod_id=prod_id,
                        var_id=None,
                        cantidad=1,
                    )
                    db.add(nuevo_item)
                agregados += 1

            db.commit()
            print(f"\n✅ ¡Operación exitosa! Se vincularon/actualizaron {agregados} productos en la caja {caja.caja_codigo}.")

        # =====================================================================
        # OP 4: VACIAR CAJA
        # =====================================================================
        elif opcion == "4":
            codigo = input("\n🔑 Ingresa el código de la caja a VACIAR (ej: CJ-E92E17): ").strip().upper()
            caja = db.query(CajaModel).filter(CajaModel.caja_codigo == codigo).first()
            if not caja:
                print(f"❌ No se encontró ninguna caja con el código '{codigo}'.")
                return

            confirmacion = input(f"⚠️  ¿Estás seguro de VACIAR todo el contenido de la caja '{caja.caja_codigo}'? (s/N): ").strip().lower()
            if confirmacion == "s":
                db.query(CajaItemModel).filter(CajaItemModel.caja_id == caja.caja_id).delete()
                db.commit()
                print(f"🗑️  Caja '{caja.caja_codigo}' vaciada correctamente. Todos los ítems fueron removidos.")
            else:
                print("Operación cancelada.")
        else:
            print("❌ Opción no válida.")

    except Exception as e:
        db.rollback()
        print(f"\n❌ Error ejecutando la gestión logística: {e}\n")
    finally:
        db.close()


if __name__ == "__main__":
    main()