// apps/admin-portal/lib/models/product/category_model.dart

/// Entidad que representa la categoría primaria de un producto.
///
/// Mapea la tabla `categoria` del backend FastAPI (`categoria_model.py`).
/// Incluye orden de visualización en storefront (`cat_orden`) y conteo opcional
/// de productos vinculados (`products_count`) para validar borrado seguro en UI.
class Category {
  /// Identificador único autoincremental (`cat_id`).
  final int id;

  /// Nombre visible de la categoría (`cat_nombre`).
  final String name;

  /// Posición de ordenamiento para vitrina y selectores (`cat_orden`).
  final int order;

  /// Cantidad de productos asignados a esta categoría (opcional desde API).
  final int? productsCount;

  const Category({
    required this.id,
    required this.name,
    this.order = 0,
    this.productsCount,
  });

  /// Crea una copia inmutable de [Category] modificando los campos indicados.
  Category copyWith({
    int? id,
    String? name,
    int? order,
    int? productsCount,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      order: order ?? this.order,
      productsCount: productsCount ?? this.productsCount,
    );
  }

  /// Deserializa la respuesta JSON devuelta por SQLAlchemy/Pydantic con fallbacks seguros.
  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['cat_id'] as int,
      name: json['cat_nombre'] as String? ?? 'General',
      order: (json['cat_orden'] as num?)?.toInt() ??
          (json['orden'] as num?)?.toInt() ??
          0,
      productsCount: (json['products_count'] as num?)?.toInt() ??
          (json['productos_count'] as num?)?.toInt(),
    );
  }

  /// Serializa la entidad a formato JSON para inserción o actualización.
  Map<String, dynamic> toJson() => {
        'cat_id': id,
        'cat_nombre': name,
        'cat_orden': order,
      };
}