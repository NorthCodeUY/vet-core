# api-backend/scripts/gestionar_caja.py
"""
=============================================================================
CLI LOGÍSTICO: GESTIÓN UNIFICADA DE CAJAS (ALTA, ASOCIACIÓN, VACIADO Y LISTADO)
=============================================================================
Herramienta de consola unificada para administrar todo el flujo logístico:
1. Crear una nueva caja y generar su código QR físico.
2. Listar cajas existentes y el total de ítems contenidos.
3. Agregar productos por rangos de IDs a una caja específica (ej: 1 a 30).
4. Vaciar una caja por completo ante errores de carga.

Uso:
    python scripts/gestionar_caja.py --tenant ecopercha
    python scripts/gestionar_caja.py --tenant apjoyas
"""

import argparse
import os
import sys
import uuid
import qrcode
from pathlib import Path
from dotenv import load_dotenv

# Agregar la raíz del backend al PYTHONPATH
root_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
sys.path.append(root_dir)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Gestor unificado de cajas logísticas, creación de QR e ítems por lotes."
    )
    parser.add_argument(
        "--tenant",
        default="veterinaria",
        help="Slug del tenant (ej: ecopercha, apjoyas, veterinaria)",
    )
    return parser.parse_args()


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


def main():
    args = parse_args()
    tenant_key = args.tenant.strip().lower()
    env_path = f".env.{tenant_key}"

    if not os.path.exists(env_path):
        print(f"❌ Error: No existe el archivo de configuración '{env_path}'.")
        sys.exit(1)

    os.environ["ENV_FILE"] = env_path
    load_dotenv(dotenv_path=env_path, override=True)
    os.environ["IS_DOCKER"] = "false"
    os.environ["DB_HOST"] = "localhost"

    from app.database import SessionLocal
    from app.models.caja_model import CajaModel
    from app.models.caja_item_model import CajaItemModel
    from app.models.producto_model import ProductoModel

    db = SessionLocal()

    try:
        print("\n" + "=" * 60)
        print(f"📦 [SISTEMA LOGÍSTICO] - GESTOR UNIFICADO DE CAJAS [{tenant_key.upper()}]")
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
                estado="DISPONIBLE"
            )
            db.add(nueva_caja)
            db.commit()
            db.refresh(nueva_caja)

            print(f"\n" + "-" * 60)
            print(f"✅ ¡Caja creada exitosamente!")
            print(f"🔑 CÓDIGO DE CAJA   : {nueva_caja.caja_codigo}  <-- (Usa este código para operar)")
            print(f"📍 Dirección        : {direccion}")
            print("-" * 60)

            # Generar QR
            output_dir = Path(f"static/{tenant_key}/qrs_cajas")
            output_dir.mkdir(parents=True, exist_ok=True)
            qr_file_path = output_dir / f"{nueva_caja.caja_codigo}.png"
            payload_qr = f"CAJA:{nueva_caja.caja_codigo} | Lote:{nombre_caja} | Resp:{contacto_nombre or 'N/A'}"
            
            img = qrcode.make(payload_qr)
            img.save(str(qr_file_path))
            print(f"🖨️  Código QR guardado en: {qr_file_path.resolve()}\n")

        # =====================================================================
        # OP 2: LISTAR CAJAS
        # =====================================================================
        elif opcion == "2":
            cajas = db.query(CajaModel).all()
            if not cajas:
                print("📭 No hay cajas registradas para este tenant.")
                return
            print("\n" + "=" * 80)
            for c in cajas:
                total_unidades = sum(item.cantidad for item in c.rel_items)
                print(f"🔑 Código: {c.caja_codigo} | Etiqueta: {c.caja_nombre} | Dirección: {c.direccion}")
                print(f"👤 Responsable: {c.contacto_nombre or 'N/A'} ({c.contacto_telefono or 'N/A'})")
                print(f"📦 Total de unidades en caja: {total_unidades} (Tipos de ítems distintos: {len(c.rel_items)})")
                print("-" * 80)
            print("=" * 80)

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
                    CajaItemModel.prod_id == prod_id
                ).first()

                if item_existente:
                    item_existente.cantidad += 1
                else:
                    nuevo_item = CajaItemModel(
                        caja_id=caja.caja_id,
                        prod_id=prod_id,
                        var_id=None,
                        cantidad=1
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
            if confirmacion == 's':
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