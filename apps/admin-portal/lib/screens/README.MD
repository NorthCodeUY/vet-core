<!-- // apps/admin-portal/lib/screens/README.MD -->






// LISTA DE PRODUCTO 
// apps/admin-portal/lib/screens/catalog_screen.dart

Scaffold
 │
 ├── FloatingActionButton  --> Botón fijo "+ Nuevo Producto" (abajo a la derecha)
 │
 └── Body (ListView.builder lazy)
      │
      ├── index == 0: Cabecera fija (Column)
      │    ├── 1. MetricsHeader     --> Tarjetas superiores (Total, Vitrina, Críticos, Ocultos)
      │    ├── 2. SearchAndFilters  --> Buscador + Dropdown categorías + Chips de estado
      │    └── 3. LinearProgressBar --> Barrita azul si está buscando en background
      │
      └── index >= 1: Lista de Productos
           ├── Si la lista está vacía  --> _CatalogEmptyState (Caja gris "No se encontraron...")
           └── Si hay productos       --> ProductCardItem (Las tarjetas individuales de cada producto)