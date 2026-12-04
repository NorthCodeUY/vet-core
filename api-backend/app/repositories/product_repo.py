# api-backend/app/repositories/product_repo.py
"""
=============================================================================
REPOSITORIO DE PERSISTENCIA: CATÁLOGO DE PRODUCTOS (SQLALCHEMY 2.0)
=============================================================================
Capa de persistencia desacoplada para:
- Consultas optimizadas sin N+1 (vitrina pública, buscadores y admin).
- Indicador de elegibilidad para borrado físico (`puede_eliminarse`).
- Mutaciones transaccionales (alta, actualización, galería, baja lógica y
  eliminación física con bloqueo de fila `FOR UPDATE`).
"""

from typing import Any, Optional

from sqlalchemy import String, and_, cast, delete, func, or_, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, joinedload, selectinload

from app.models.caja_item_model import CajaItemModel
from app.models.categoria_model import CategoriaModel
from app.models.color_model import ColorModel
from app.models.imagen_url_model import ImagenUrlModel
from app.models.pedido_detalle_model import PedidoDetalleModel
from app.models.producto_model import ProductoModel
from app.models.producto_subcategoria_model import ProductoSubCategoriaModel
from app.models.producto_variante_model import ProductoVarianteModel
from app.models.subcategoria_model import SubcategoriaModel


# =============================================================================
# 1. HELPERS INTERNOS DE CARGA, VISIBILIDAD Y FILTRADO
# =============================================================================

def _opciones_carga_completa():
    """Estrategia de eager loading para evitar consultas N+1 al serializar DTOs."""
    return (
        joinedload(ProductoModel.rel_imagenes),
        selectinload(ProductoModel.rel_variantes).joinedload(
            ProductoVarianteModel.rel_color
        ),
        selectinload(ProductoModel.rel_subcategoria).joinedload(
            ProductoSubCategoriaModel.rel_subcategoria
        ),
    )


def _criterios_visibilidad_publica():
    """Reglas de publicación en tienda web (activo, visible y con stock o encargo)."""
    return and_(
        ProductoModel.prod_activo.is_(True),
        ProductoModel.prod_visible.is_(True),
        or_(
            ProductoModel.prod_stock > 0,
            ProductoModel.prod_per_sin_stock.is_(True),
            ProductoModel.rel_variantes.any(
                and_(
                    ProductoVarianteModel.var_activo.is_(True),
                    ProductoVarianteModel.var_disponible.is_(True),
                    or_(
                        ProductoVarianteModel.var_stock > 0,
                        ProductoVarianteModel.var_permitir_sin_stock.is_(True),
                    ),
                )
            ),
        ),
    )


def _aplicar_filtros_busqueda(
    stmt,
    search: Optional[str] = None,
    cat_id: Optional[int] = None,
    incluir_id: bool = False,
):
    """
    Aplica filtro por categoría y búsqueda tokenizada multi-campo:
    nombre, descripción, código de barras, categoría, subcategoría,
    variantes (nombre, tipo, SKU, código de barras) y color.
    """
    if cat_id is not None:
        stmt = stmt.where(ProductoModel.cat_id == cat_id)

    if search and search.strip():
        tokens = [t for t in search.strip().split() if t]
        filtros_tokens = []
        for token in tokens:
            termino = f"%{token}%"
            condiciones = [
                ProductoModel.prod_nombre.ilike(termino),
                ProductoModel.prod_descripcion.ilike(termino),
                ProductoModel.prod_codigo_barra.ilike(termino),
                CategoriaModel.cat_nombre.ilike(termino),
                ProductoModel.rel_subcategoria.any(
                    ProductoSubCategoriaModel.rel_subcategoria.has(
                        SubcategoriaModel.subc_nombre.ilike(termino)
                    )
                ),
                ProductoModel.rel_variantes.any(
                    or_(
                        ProductoVarianteModel.var_nombre.ilike(termino),
                        ProductoVarianteModel.var_tipo.ilike(termino),
                        ProductoVarianteModel.val_sku.ilike(termino),
                        ProductoVarianteModel.var_codigo_barra.ilike(termino),
                        ProductoVarianteModel.rel_color.has(
                            ColorModel.col_nombre.ilike(termino)
                        ),
                    )
                ),
            ]
            # En admin permite buscar por prod_id usando cast a texto (seguro ante códigos largos)
            if incluir_id:
                condiciones.append(cast(ProductoModel.prod_id, String).ilike(termino))
            filtros_tokens.append(or_(*condiciones))

        stmt = stmt.where(and_(*filtros_tokens))

    return stmt


def _adjuntar_estado_eliminacion(
    db: Session,
    productos: list[ProductoModel],
) -> list[ProductoModel]:
    """
    Calcula `puede_eliminarse` y `motivo_no_eliminable` en 1 sola consulta agregada
    sobre `pedido_detalle` (sin N+1). Asignación en caja (`caja_item`) no bloquea borrado.
    """
    if not productos:
        return productos

    prod_ids = [p.prod_id for p in productos]
    stmt_pedidos = (
        select(
            PedidoDetalleModel.prod_id,
            func.count(func.distinct(PedidoDetalleModel.ped_id)).label("total_pedidos"),
        )
        .where(PedidoDetalleModel.prod_id.in_(prod_ids))
        .group_by(PedidoDetalleModel.prod_id)
    )
    conteo_pedidos: dict[int, int] = {
        int(pid): int(cnt) for pid, cnt in db.execute(stmt_pedidos).all()
    }

    for prod in productos:
        total = conteo_pedidos.get(prod.prod_id, 0)
        prod.puede_eliminarse = total == 0  # type: ignore[attr-defined]
        prod.motivo_no_eliminable = (  # type: ignore[attr-defined]
            f"El producto posee {total} pedido(s) o venta(s) asociada(s)."
            if total > 0
            else None
        )

    return productos


def _sincronizar_imagenes_y_variantes(
    db: Session,
    prod_id: int,
    imagenes: Optional[list[str]],
    variantes: Optional[list[dict[str, Any]]],
    reemplazar: bool,
) -> None:
    """Sincroniza galería multimedia y variantes físicas dentro de la transacción activa."""
    if imagenes is not None:
        if reemplazar:
            db.execute(delete(ImagenUrlModel).where(ImagenUrlModel.prod_id == prod_id))
            db.flush()

        for idx, url in enumerate(imagenes):
            url_limpia = url.strip()
            if not url_limpia:
                continue
            db.add(
                ImagenUrlModel(
                    prod_id=prod_id,
                    img_url=url_limpia,
                    img_principal=(idx == 0),
                    img_tipo="PRODUCTO",
                )
            )

    if variantes is not None:
        if reemplazar:
            db.execute(
                delete(ProductoVarianteModel).where(
                    ProductoVarianteModel.prod_id == prod_id
                )
            )
            # Libera índices UNIQUE en PostgreSQL antes de reinsertar variantes
            db.flush()

        for var_data in variantes:
            sku = var_data.get("val_sku") or var_data.get("var_sku")
            barcode = var_data.get("var_codigo_barra")
            db.add(
                ProductoVarianteModel(
                    prod_id=prod_id,
                    col_id=var_data.get("col_id"),
                    var_tipo=var_data.get("var_tipo", "Presentación"),
                    var_nombre=var_data["var_nombre"],
                    val_sku=sku.strip() if isinstance(sku, str) and sku.strip() else None,
                    var_codigo_barra=(
                        barcode.strip()
                        if isinstance(barcode, str) and barcode.strip()
                        else None
                    ),
                    var_precio_venta=var_data.get("var_precio_venta", 0.0),
                    var_precio_costo=var_data.get("var_precio_costo"),
                    var_stock=var_data.get("var_stock", 0),
                    var_stock_minimo=var_data.get("var_stock_minimo"),
                    var_activo=var_data.get("var_activo", True),
                    var_visible=var_data.get("var_visible", True),
                    var_disponible=var_data.get("var_disponible", True),
                    var_permitir_sin_stock=var_data.get("var_permitir_sin_stock", False),
                )
            )


# =============================================================================
# 2. CONSULTAS DE LECTURA (STOREFRONT PÚBLICO Y PORTAL ADMIN)
# =============================================================================

def get_product_by_id(db: Session, prod_id: int) -> Optional[ProductoModel]:
    """Obtiene el grafo completo de un producto por ID."""
    stmt = (
        select(ProductoModel)
        .where(ProductoModel.prod_id == prod_id)
        .options(*_opciones_carga_completa())
    )
    return db.scalars(stmt).unique().first()


def get_productos_agrupados(
    db: Session,
    limit_por_categoria: int = 8,
) -> list[dict[str, Any]]:
    """Retorna categorías ordenadas (`cat_orden ASC, cat_nombre ASC`) con productos visibles."""
    stmt_cat = select(CategoriaModel).order_by(
        CategoriaModel.cat_orden.asc(),
        CategoriaModel.cat_nombre.asc(),
    )
    categorias = db.scalars(stmt_cat).all()

    resultado: list[dict[str, Any]] = []
    for cat in categorias:
        stmt_prod = (
            select(ProductoModel)
            .where(
                and_(
                    ProductoModel.cat_id == cat.cat_id,
                    _criterios_visibilidad_publica(),
                )
            )
            .options(*_opciones_carga_completa())
            .limit(limit_por_categoria)
        )
        productos = list(db.scalars(stmt_prod).unique().all())
        if productos:
            resultado.append(
                {
                    "cat_id": cat.cat_id,
                    "cat_nombre": cat.cat_nombre,
                    "productos": productos,
                }
            )
    return resultado


def get_productos_filtrados(
    db: Session,
    search: Optional[str] = None,
    cat_id: Optional[int] = None,
) -> list[ProductoModel]:
    """Buscador público (restringido a productos activos, visibles y disponibles)."""
    stmt = (
        select(ProductoModel)
        .outerjoin(ProductoModel.rel_categoria)
        .where(_criterios_visibilidad_publica())
        .options(*_opciones_carga_completa())
    )
    stmt = _aplicar_filtros_busqueda(stmt, search=search, cat_id=cat_id, incluir_id=False)
    return list(db.scalars(stmt).unique().all())


def get_productos_admin_filtrados(
    db: Session,
    search: Optional[str] = None,
    cat_id: Optional[int] = None,
) -> list[ProductoModel]:
    """Buscador administrativo irrestricto con indicador `puede_eliminarse`."""
    stmt = (
        select(ProductoModel)
        .outerjoin(ProductoModel.rel_categoria)
        .options(*_opciones_carga_completa())
        .order_by(ProductoModel.prod_id.desc())
    )
    stmt = _aplicar_filtros_busqueda(stmt, search=search, cat_id=cat_id, incluir_id=True)
    productos = list(db.scalars(stmt).unique().all())
    return _adjuntar_estado_eliminacion(db, productos)


def get_all_products_admin(
    db: Session,
    search: Optional[str] = None,
    cat_id: Optional[int] = None,
) -> list[ProductoModel]:
    """Listado administrativo con soporte opcional de búsqueda y categoría."""
    return get_productos_admin_filtrados(db, search=search, cat_id=cat_id)


# =============================================================================
# 3. MUTACIONES TRANSACCIONALES (ALTA, EDICIÓN, IMÁGENES Y BAJA / BORRADO)
# =============================================================================

def create_producto(
    db: Session,
    datos: dict[str, Any],
    subcategoria_ids: Optional[list[int]] = None,
) -> ProductoModel:
    """Persiste un nuevo producto junto con sus subcategorías, variantes e imágenes."""
    imagenes = datos.pop("imagenes", None)
    variantes = datos.pop("variantes", None)

    columnas_db = {col.name for col in ProductoModel.__table__.columns}
    datos_producto = {k: v for k, v in datos.items() if k in columnas_db}

    nuevo_producto = ProductoModel(**datos_producto)
    db.add(nuevo_producto)
    db.flush()

    _sincronizar_imagenes_y_variantes(
        db=db,
        prod_id=nuevo_producto.prod_id,
        imagenes=imagenes,
        variantes=variantes,
        reemplazar=False,
    )

    if subcategoria_ids:
        for sub_id in set(subcategoria_ids):
            db.add(
                ProductoSubCategoriaModel(
                    prod_id=nuevo_producto.prod_id,
                    subc_id=sub_id,
                )
            )

    db.commit()
    return get_product_by_id(db, nuevo_producto.prod_id)  # type: ignore[return-value]


def update_producto(
    db: Session,
    prod_id: int,
    datos: dict[str, Any],
    subcategoria_ids: Optional[list[int]] = None,
) -> Optional[ProductoModel]:
    """Actualiza atributos de un producto y re-sincroniza subcategorías, variantes e imágenes."""
    stmt = select(ProductoModel).where(ProductoModel.prod_id == prod_id)
    producto = db.scalar(stmt)
    if not producto:
        return None

    imagenes = datos.pop("imagenes", None)
    variantes = datos.pop("variantes", None)

    columnas_db = {col.name for col in ProductoModel.__table__.columns}
    for clave, valor in datos.items():
        if clave in columnas_db:
            setattr(producto, clave, valor)

    _sincronizar_imagenes_y_variantes(
        db=db,
        prod_id=prod_id,
        imagenes=imagenes,
        variantes=variantes,
        reemplazar=True,
    )

    if subcategoria_ids is not None:
        db.execute(
            delete(ProductoSubCategoriaModel).where(
                ProductoSubCategoriaModel.prod_id == prod_id
            )
        )
        for sub_id in set(subcategoria_ids):
            db.add(
                ProductoSubCategoriaModel(
                    prod_id=prod_id,
                    subc_id=sub_id,
                )
            )

    db.commit()
    return get_product_by_id(db, prod_id)


def add_imagen_producto(
    db: Session,
    prod_id: int,
    img_url: str,
    img_principal: bool = False,
) -> Optional[ImagenUrlModel]:
    """Asocia una nueva imagen a un producto existente y gestiona su portada principal."""
    producto = db.scalar(select(ProductoModel).where(ProductoModel.prod_id == prod_id))
    if not producto:
        return None

    tiene_imagenes = db.scalar(
        select(ImagenUrlModel.img_id).where(ImagenUrlModel.prod_id == prod_id).limit(1)
    )
    es_principal = img_principal or (tiene_imagenes is None)

    if es_principal and tiene_imagenes is not None:
        db.execute(
            update(ImagenUrlModel)
            .where(ImagenUrlModel.prod_id == prod_id)
            .values(img_principal=False)
        )

    nueva_img = ImagenUrlModel(
        prod_id=prod_id,
        img_url=img_url,
        img_principal=es_principal,
        img_tipo="PRODUCTO",
    )
    db.add(nueva_img)
    db.commit()
    db.refresh(nueva_img)
    return nueva_img


def delete_producto(
    db: Session,
    prod_id: int,
    permanente: bool = False,
) -> tuple[bool, int, str]:
    """
    Ejecuta baja lógica (`permanente=False`) o eliminación física transaccional (`permanente=True`).
    Bloquea la fila con `FOR UPDATE` contra concurrencia multiusuario:
      - 404 si el producto no existe.
      - 409 si tiene pedidos registrados en `pedido_detalle`.
      - 200 si se ejecutó correctamente (limpiando `caja_item`, variantes, subcategorías e imágenes).
    """
    stmt_lock = (
        select(ProductoModel)
        .where(ProductoModel.prod_id == prod_id)
        .with_for_update()
    )
    producto = db.scalar(stmt_lock)
    if not producto:
        db.rollback()
        return False, 404, f"El producto con ID {prod_id} no fue encontrado."

    if not permanente:
        producto.prod_activo = False
        producto.prod_visible = False
        producto.prod_disponible = False
        db.commit()
        return True, 200, f"Producto {prod_id} dado de baja lógica."

    stmt_pedidos = select(
        func.count(func.distinct(PedidoDetalleModel.ped_id))
    ).where(PedidoDetalleModel.prod_id == prod_id)
    pedidos_count = int(db.scalar(stmt_pedidos) or 0)

    if pedidos_count > 0:
        db.rollback()
        return (
            False,
            409,
            f"No se puede eliminar físicamente el producto #{prod_id} porque está registrado en "
            f"{pedidos_count} pedido(s). Se recomienda dar de baja lógica (desactivar).",
        )

    try:
        var_ids = list(
            db.scalars(
                select(ProductoVarianteModel.var_id).where(
                    ProductoVarianteModel.prod_id == prod_id
                )
            ).all()
        )

        # Limpieza explícita de caja_item (no bloquea borrado y carece de ON DELETE CASCADE)
        if var_ids:
            db.execute(
                delete(CajaItemModel).where(
                    or_(
                        CajaItemModel.prod_id == prod_id,
                        CajaItemModel.var_id.in_(var_ids),
                    )
                )
            )
        else:
            db.execute(delete(CajaItemModel).where(CajaItemModel.prod_id == prod_id))

        db.execute(
            delete(ProductoVarianteModel).where(ProductoVarianteModel.prod_id == prod_id)
        )
        db.execute(
            delete(ProductoSubCategoriaModel).where(
                ProductoSubCategoriaModel.prod_id == prod_id
            )
        )
        db.execute(delete(ImagenUrlModel).where(ImagenUrlModel.prod_id == prod_id))
        db.delete(producto)
        db.commit()
        return True, 200, f"Producto {prod_id} eliminado definitivamente de la base de datos."
    except IntegrityError:
        db.rollback()
        return (
            False,
            409,
            f"No se puede eliminar físicamente el producto #{prod_id} por referencias activas en otras tablas.",
        )


def soft_delete_producto(db: Session, prod_id: int) -> bool:
    """Wrapper de compatibilidad hacia atrás para baja lógica."""
    exito, _, _ = delete_producto(db, prod_id=prod_id, permanente=False)
    return exito


def toggle_vitrina_producto(db: Session, prod_id: int, is_visible: bool) -> bool:
    """Conmuta la visibilidad pública de un producto en vitrina."""
    stmt = select(ProductoModel).where(ProductoModel.prod_id == prod_id)
    producto = db.scalar(stmt)
    if not producto:
        return False
    producto.prod_visible = is_visible
    db.commit()
    db.refresh(producto)
    return True