# api-backend/app/repositories/categoria_repo.py
"""
=============================================================================
REPOSITORIO DE PERSISTENCIA: CATEGORÍAS (SQLALCHEMY 2.0)
=============================================================================
Operaciones CRUD, conteo agregado sin N+1, reordenamiento transaccional
y control de integridad referencial / unicidad.
"""

from typing import Any, Optional

from sqlalchemy import func, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.models.categoria_model import CategoriaModel
from app.models.producto_model import ProductoModel


def _serializar_categoria_con_conteo(
    categoria: CategoriaModel,
    products_count: int,
) -> dict[str, Any]:
    return {
        "cat_id": categoria.cat_id,
        "cat_nombre": categoria.cat_nombre,
        "cat_descripcion": categoria.cat_descripcion,
        "cat_orden": categoria.cat_orden,
        "products_count": int(products_count or 0),
    }


def get_all_categorias(db: Session) -> list[dict[str, Any]]:
    """
    Retorna todas las categorías ordenadas por cat_orden ASC y cat_nombre ASC,
    incluyendo el conteo de productos vinculados en una única consulta (sin N+1).
    """
    stmt = (
        select(
            CategoriaModel,
            func.count(ProductoModel.prod_id).label("products_count"),
        )
        .outerjoin(ProductoModel, ProductoModel.cat_id == CategoriaModel.cat_id)
        .group_by(CategoriaModel.cat_id)
        .order_by(CategoriaModel.cat_orden.asc(), CategoriaModel.cat_nombre.asc())
    )
    rows = db.execute(stmt).all()
    return [_serializar_categoria_con_conteo(cat, count) for cat, count in rows]


def get_categoria_by_id(db: Session, cat_id: int) -> Optional[CategoriaModel]:
    """Obtiene una instancia ORM de categoría por su ID primario."""
    stmt = select(CategoriaModel).where(CategoriaModel.cat_id == cat_id)
    return db.scalar(stmt)


def get_categoria_con_conteo(db: Session, cat_id: int) -> Optional[dict[str, Any]]:
    """Obtiene una categoría con su conteo de productos en una sola consulta."""
    stmt = (
        select(
            CategoriaModel,
            func.count(ProductoModel.prod_id).label("products_count"),
        )
        .outerjoin(ProductoModel, ProductoModel.cat_id == CategoriaModel.cat_id)
        .where(CategoriaModel.cat_id == cat_id)
        .group_by(CategoriaModel.cat_id)
    )
    row = db.execute(stmt).first()
    if not row:
        return None
    cat, count = row
    return _serializar_categoria_con_conteo(cat, count)


def create_categoria(db: Session, datos: dict[str, Any]) -> dict[str, Any]:
    """Inserta una nueva categoría validando unicidad de nombre."""
    if isinstance(datos.get("cat_nombre"), str):
        datos["cat_nombre"] = datos["cat_nombre"].strip()

    columnas_db = {col.name for col in CategoriaModel.__table__.columns}
    datos_limpios = {k: v for k, v in datos.items() if k in columnas_db}

    nueva_categoria = CategoriaModel(**datos_limpios)
    db.add(nueva_categoria)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise ValueError(
            f"Ya existe una categoría con el nombre '{datos_limpios.get('cat_nombre', '')}'."
        ) from exc

    db.refresh(nueva_categoria)
    return _serializar_categoria_con_conteo(nueva_categoria, 0)


def update_categoria(
    db: Session,
    cat_id: int,
    datos: dict[str, Any],
) -> Optional[dict[str, Any]]:
    """Actualiza parcialmente una categoría validando duplicados de nombre."""
    categoria = get_categoria_by_id(db, cat_id)
    if not categoria:
        return None

    if isinstance(datos.get("cat_nombre"), str):
        datos["cat_nombre"] = datos["cat_nombre"].strip()

    columnas_db = {col.name for col in CategoriaModel.__table__.columns}
    for clave, valor in datos.items():
        if clave in columnas_db and valor is not None:
            setattr(categoria, clave, valor)

    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise ValueError(
            f"Ya existe otra categoría con el nombre '{datos.get('cat_nombre', '')}'."
        ) from exc

    return get_categoria_con_conteo(db, cat_id)


def reordenar_categorias(
    db: Session,
    ordenes: list[dict[str, int]],
) -> list[dict[str, Any]]:
    """Actualiza cat_orden de múltiples categorías en una única transacción."""
    if ordenes:
        for item in ordenes:
            db.execute(
                update(CategoriaModel)
                .where(CategoriaModel.cat_id == item["cat_id"])
                .values(cat_orden=item["cat_orden"])
            )
        db.commit()

    return get_all_categorias(db)


def delete_categoria(db: Session, cat_id: int) -> tuple[bool, str]:
    """
    Elimina una categoría validando que no tenga productos asociados.
    Retorna (True, "") si tuvo éxito, o (False, motivo) si fue rechazada.
    """
    categoria = get_categoria_by_id(db, cat_id)
    if not categoria:
        return False, "La categoría no existe."

    stmt_prod = select(ProductoModel.prod_id).where(ProductoModel.cat_id == cat_id).limit(1)
    producto_vinculado = db.scalar(stmt_prod)
    if producto_vinculado:
        return False, "No se puede eliminar la categoría porque contiene productos asociados."

    db.delete(categoria)
    db.commit()
    return True, ""