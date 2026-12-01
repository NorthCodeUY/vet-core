

apps/web-client/src/pages/productodetalle/
├── 📄 ProductoDetallePage.tsx                # Orquestador principal de la vista
├── 📁 sessions/                              # Sub-secciones modulares del formulario
│   ├── 📄 DetalleHeaderSession.tsx           # Barra superior fija (Volver + Título + Compartir)
│   ├── 📄 DetalleGallerySession.tsx          # Galería principal interactiva + Miniaturas
│   ├── 📄 DetalleInfoSession.tsx             # Nombre, Precio, Stock Badge y Descripción
│   ├── 📄 DetalleSubcategoriasSession.tsx    # Chips de subcategorías e insignias de temporada
│   ├── 📄 DetalleVariantesSession.tsx        # Selector de talles/colores y stock por variante
│   └── 📄 DetalleBottomBarSession.tsx        # Barra flotante inferior fija (WhatsApp + Comprar/Agregar)