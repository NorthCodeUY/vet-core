<!-- api-backend/README.md -->

# ⚙️ VetCore / NorthCode — Backend Core API

> **Motor Central Agnóstico:** Catálogo de Productos con Variantes (SKU/Colores/Talles), Categorías y Subcategorías, Almacenamiento Multimedia en Cloudflare R2, Generación de Códigos QR, Asistente de Catálogo con IA (Gemini) y Seguridad JWT/RBAC.

El backend de **VetCore** está implementado con **[FastAPI](https://fastapi.tiangolo.com/)**, **[SQLAlchemy 2.0](https://docs.sqlalchemy.org/en/20/)** y **[Pydantic v2](https://docs.pydantic.dev/latest/)** sobre **Python 3.12**, organizado en capas desacopladas (*Routers ➔ Schemas ➔ Repositories / Services ➔ Models ➔ PostgreSQL*). Un único artefacto de código atiende a múltiples comercios aislando configuración, base de datos y prefijos de almacenamiento por tenant.

---



<!-- <!>



Acceso directo a la documetacion que tengo 


te voy a pasar el contenido que agas un pequieio resumen y si no va a esa docuemtacion tambien que se repligue para que sea facil de leeer 


<!-- api-backend/docs/architecture/diagrama_base_de_datos.md -->

# 🗄️ Diagrama de Base de Datos — VetCore / NorthCode

Diagrama Entidad-Relación que refleja el esquema real de PostgreSQL generado por SQLAlchemy, basado en los modelos actuales del proyecto.

```mermaid
erDiagram

    %% ============================================================
    %% IDENTIDAD Y ACCESO
    %% ============================================================
    usuarios {
        int     usu_id          PK
        string  usu_email       "UNIQUE NOT NULL"
        string  usu_password_hash "NOT NULL (Bcrypt)"
        string  usu_nombre      "NOT NULL"
        string  usu_nombre_mostrar
        string  usu_whatsapp    "UNIQUE"
        string  usu_rol         "ADMIN | FUNCIONARIO | CLIENTE"
        bool    usu_activo      "Baja logica"
        string  usu_imagen_url
        string  usu_direccion
        string  usu_ubicacion   "GPS: lat, lon"
    }

    clientes {
        int     cli_id          PK "FK -> usuarios.usu_id"
        float   cli_deuda       "default 0.0"
    }

    funcionarios {
        int     fun_id          PK "FK -> usuarios.usu_id (CASCADE)"
        string  fun_cargo       "Veterinario | Cajero | Peluquero"
        string  fun_matricula   "Matricula profesional (opcional)"
    }

    %% ============================================================
    %% CATALOGO DE PRODUCTOS
    %% ============================================================
    categoria {
        int     cat_id          PK
        string  cat_nombre      "UNIQUE NOT NULL"
    }

    subcategoria {
        int     subc_id         PK
        string  subc_nombre     "UNIQUE NOT NULL"
        string  subc_icono      "Nombre icono Lucide/FontAwesome"
        string  subc_imagen_url "URL CDN/R2 (opcional)"
    }

    producto {
        int     prod_id         PK
        string  prod_nombre     "NOT NULL max 150"
        string  prod_descripcion
        float   prod_precio     "NOT NULL default 0.0"
        int     prod_stock      "Stock global (fallback sin variantes)"
        string  codigo_barra    "UNIQUE EAN/UPC (opcional)"
        bool    prod_activo     "Baja logica"
        bool    prod_disponible "Disponible para venta"
        bool    prod_visible    "Visible en vitrina publica"
        bool    permitir_sin_stock "Habilita backorders"
        int     cat_id          "FK -> categoria.cat_id"
    }

    producto_subcategoria {
        int     prod_id         PK "FK -> producto.prod_id"
        int     subc_id         PK "FK -> subcategoria.subc_id"
    }

    color {
        int     col_id          PK
        string  col_nombre      "UNIQUE NOT NULL"
        string  col_hex         "Codigo HEX: #RRGGBB"
    }

    producto_variante {
        int     var_id          PK
        int     prod_id         "FK -> producto.prod_id (CASCADE)"
        int     col_id          "FK -> color.col_id (opcional)"
        string  var_tipo        "Talle | Volumen | Peso | Medida"
        string  var_nombre      "S | XL | 250ml | 5Kg"
        string  sku             "UNIQUE (opcional)"
        float   var_precio_adicional "Diferencial sobre precio base"
        int     var_stock       "Stock exclusivo de esta variante"
    }

    imagen_url {
        int     img_id          PK
        int     prod_id         "FK -> producto.prod_id (CASCADE)"
        string  img_url         "Ruta local /static/... o URL CDN"
        bool    img_principal   "Imagen destacada en tarjeta"
        string  img_tipo        "producto | banner | usuario"
    }

    %% ============================================================
    %% PEDIDOS Y PAGOS
    %% ============================================================
    pedido {
        int      ped_id         PK
        int      cli_id         "FK -> clientes.cli_id"
        datetime ped_fecha_emision
        string   ped_codigo_qr
        string   ped_direccion
        string   ped_estado     "PENDIENTE | CONFIRMADO | ENTREGADO"
        float    ped_total
        bool     ped_pagado
    }

    pedido_detalle {
        int     det_id          PK
        int     ped_id          "FK -> pedido.ped_id (CASCADE)"
        int     prod_id         "FK -> producto.prod_id"
        int     var_id          "FK -> producto_variante.var_id (SET NULL, opcional)"
        int     pd_cantidad     "default 1"
        float   pd_precio       "Snapshot precio al momento del checkout"
    }

    pago {
        int      pago_id        PK
        int      ped_id         "FK -> pedido.ped_id NOT NULL"
        float    pago_monto     "NOT NULL"
        datetime pago_fecha     "NOT NULL"
        string   pago_metodo    "Efectivo | Transferencia | MP"
        string   pago_referencia
    }

    %% ============================================================
    %% LOGISTICA: CAJAS DE DEPOSITO
    %% ============================================================
    caja {
        int      caja_id        PK
        string   caja_codigo    "UNIQUE - genera QR"
        string   caja_nombre    "Etiqueta descriptiva"
        string   direccion      "Ubicacion fisica"
        string   deposito_referencia
        string   contacto_nombre
        string   contacto_telefono
        string   estado         "DISPONIBLE | EN_TRANSITO | LLENA"
        datetime created_at
    }

    caja_item {
        int     item_id         PK
        int     caja_id         "FK -> caja.caja_id (CASCADE)"
        int     prod_id         "FK -> producto.prod_id"
        int     var_id          "FK -> producto_variante.var_id (opcional)"
        int     cantidad        "default 1"
    }

    %% ============================================================
    %% RELACIONES
    %% ============================================================

    %% Identidad
    usuarios    ||--o| clientes       : "extiende 1:1"
    usuarios    ||--o| funcionarios   : "extiende 1:1"

    %% Catalogo
    categoria   ||--o{ producto       : "clasifica"
    producto    ||--o{ producto_subcategoria : "categoriza"
    subcategoria||--o{ producto_subcategoria : "agrupa"
    producto    ||--o{ producto_variante    : "tiene variantes"
    color       ||--o{ producto_variante    : "colorea"
    producto    ||--o{ imagen_url           : "tiene imagenes"

    %% Pedidos
    clientes    ||--o{ pedido         : "realiza"
    pedido      ||--o{ pedido_detalle : "contiene lineas"
    producto    ||--o{ pedido_detalle : "incluido en"
    producto_variante ||--o{ pedido_detalle : "variante vendida"
    pedido      ||--o{ pago           : "tiene pagos"

    %% Logistica
    caja        ||--o{ caja_item      : "almacena items"
    producto    ||--o{ caja_item      : "guardado en"
    producto_variante ||--o{ caja_item : "variante guardada"
```

---

## 📋 Resumen de Tablas

| Tabla | Descripcion | Filas clave |
|---|---|---|
| `usuarios` | Identidad y autenticacion RBAC | `usu_id`, `usu_rol`, `usu_activo` |
| `clientes` | Extension 1:1 de usuario comprador | `cli_id → usu_id`, `cli_deuda` |
| `funcionarios` | Extension 1:1 de usuario empleado | `fun_id → usu_id`, `fun_cargo` |
| `categoria` | Clasificacion principal del catalogo | `cat_id`, `cat_nombre` |
| `subcategoria` | Clasificacion secundaria con iconos | `subc_id`, `subc_icono` |
| `producto_subcategoria` | Tabla pivote M:N producto↔subcategoria | `prod_id + subc_id` PK compuesta |
| `producto` | Entidad maestra del catalogo | `prod_id`, `prod_precio`, `prod_stock` |
| `color` | Paleta de colores normalizada | `col_id`, `col_hex` |
| `producto_variante` | SKU fisico vendible (talle/volumen/color) | `var_id`, `var_stock`, `var_precio_adicional` |
| `imagen_url` | Galeria multimedia por producto | `img_id`, `img_principal` |
| `pedido` | Cabecera transaccional de compra | `ped_id`, `ped_estado`, `ped_total` |
| `pedido_detalle` | Linea de pedido con snapshot de precio | `det_id`, `pd_precio` (congelado) |
| `pago` | Registro de transacciones de cobro | `pago_id`, `pago_metodo` |
| `caja` | Contenedor fisico de deposito | `caja_id`, `caja_codigo` (QR) |
| `caja_item` | Producto/variante asignado a una caja | `item_id`, `cantidad` |

<!> Este si hay que actualizarlo ase rato no lo toco y se que he modificado amenots minimamente la estructura de la base de datos 
























 <!-- api-backend/docs/architecture/diagram_modalidadFutura_Auto.md -->





### 1. El Diagnóstico Conceptual: Retail vs. Automotor

En una tienda de ropa o veterinaria vendes **artículos fungibles** (cualquier remera talle M roja es idéntica a otra remera talle M roja). 

En una automotora vendes **bienes identificables únicos (Unidades Serializadas)**:
- Dos autos pueden ser el mismo modelo exacto (*Toyota Hilux 2024 Blanca 4x4*).
- Pero **NO son el mismo producto físico**: cada uno tiene un **VIN / Número de Chasis único**, un **Padrón / Matrícula**, un **Kilometraje**, un estado mecánico particular y está estacionado en una **Sucursal física** específica (ej: Sucursal Centro vs. Sucursal Este).

---

### 2. El Patrón Arquitectural: "Core Product + Vertical Extension"

No necesitas reescribir el backend ni crear una base de datos nueva. La arquitectura limpia de VetCore resuelve esto con el patrón de **Extensión Polimórfica (Tabla de Dominio 1 a 1)**:

1. **`ProductoModel` (Padre Core):** Sigue existiendo. Guarda lo común a cualquier tienda: Marca/Modelo (`prod_nombre`), Fotos generales (`rel_imagenes`), Categoría (`cat_id = "Camionetas"`), Precio base y flags de visibilidad.
2. **`VehiculoDetalleModel` (Extensión Vertical):** Una tabla que se conecta 1 a 1 con el producto si el `TENANT_TYPE == "AUTOMOTIVE"`. Aquí viven los datos puros de un auto: Chasis (VIN), Motor, Año, Kilometraje, Combustible, Transmisión y Sucursal.
3. **¿Y las Sucursales?** ¡Ya tienes la base! Lo que hoy llamamos **`CajaModel` (Depósito)**, en el dominio de autos es conceptualmente una **`Sucursal / Salón de Ventas`** (Nombre, Dirección, Contacto, Localidad).

---

### 3. Diagrama de Arquitectura Conceptual (Mermaid)


```mermaid
classDiagram
    %% CLASE PRINCIPAL DEL CATÁLOGO
    class ProductoModel {
        +int prod_id
        +string prod_nombre "Toyota Hilux SRX"
        +float prod_precio "55000.00"
        +string prod_descripcion
        +bool prod_visible
        +bool prod_activo
        +int cat_id "Pickups"
    }

    %% EXTENSIÓN ESPECÍFICA PARA AUTOMOTORA (1 a 1)
    class VehiculoDetalleModel {
        +int veh_id
        +int prod_id FK
        +string vin_chasis "8AJHA42G..." (ÚNICO)
        +string matricula "ABC-1234"
        +int anio "2024"
        +int kilometraje "0 km"
        +string combustible "Diesel"
        +string transmision "Automática"
        +string traccion "4x4"
        +string estado "Nuevo | Usado | Consignación"
        +int sucursal_id FK
    }

    %% ENTIDAD DE UBICACIÓN FÍSICA (Reutiliza el concepto de Caja/Depósito)
    class SucursalModel {
        +int sucursal_id
        +string nombre "Sucursal Central Pocitos"
        +string direccion "Av. Brasil 2450"
        +string telefono_contacto "+598 99 123 456"
        +string responsable "Carlos Méndez"
        +string qr_ubicacion "QR-SUC-01"
    }

    %% VARIANTES VISUALES O EXTRAS DEL VEHÍCULO
    class ProductoVarianteModel {
        +int var_id
        +int prod_id FK
        +string var_tipo "Color de Carrocería | Equipamiento"
        +string var_nombre "Blanco Perlado | Tapizado Cuero"
        +float var_precio_adicional "800.00"
        +int var_stock "1"
        +int col_id FK
    }

    class ColorModel {
        +int col_id
        +string col_nombre "Blanco Perlado"
        +string col_hex "#F8F9FA"
    }

    %% RELACIONES
    ProductoModel "1" -- "0..1" VehiculoDetalleModel : Extensión por Tenant (1:1)
    SucursalModel "1" -- "0..*" VehiculoDetalleModel : Ubicación Física (1:N)
    ProductoModel "1" -- "0..*" ProductoVarianteModel : Opciones y Colores (1:N)
    ColorModel "1" -- "0..*" ProductoVarianteModel : Mapeo Visual
```

---

### 4. Cómo Resuelve los Escenarios del Negocio

#### Escenario A: "Tengo 2 autos del mismo modelo, pero son dos unidades distintas (mismo color, distinto chasis/sucursal)"
- Tienes dos filas en `ProductoModel` (ej: *Toyota Yaris 1.5 XS - Unidad #1* y *Unidad #2*).
- Cada fila tiene su propio `VehiculoDetalleModel`:
  - **Auto A:** VIN `...1234`, Kilometraje `0 km`, Ubicación: `Sucursal Centro`.
  - **Auto B:** VIN `...5678`, Kilometraje `0 km`, Ubicación: `Sucursal Car One`.
- Al vender el Auto A, se marca `prod_activo = False`. El Auto B sigue publicado en la web.

#### Escenario B: "Tengo una tarjeta de un auto 0KM y el cliente elige el color en la web"
- Creas **un único producto padre**: `prod_nombre: "Peugeot 208 0km"`.
- Creas variantes en `ProductoVarianteModel`:
  - Opción 1: Color `Gris Artense` (Stock: 2).
  - Opción 2: Color `Rojo Elixir` (Precio adicional: +USD 300, Stock: 1).
- El usuario en la web ve **una sola tarjeta**, cambia de color con tus círculos `#HEX` ya implementados y ve el precio actualizado.

---

### 5. Cómo se Activa en tu Código con Cero Acoplamiento

En el archivo de configuración del nuevo cliente (`.env.automotora`):
```env
TENANT_TYPE=AUTOMOTIVE
ENABLE_VEHICLE_MODULE=true
```

En `app/main.py`:
```python
# Carga condicional del módulo automotor (Feature Flag)
if settings.ENABLE_VEHICLE_MODULE:
    from app.router import vehiculo_router
    app.include_router(vehiculo_router.router, prefix="/api/vehiculos", tags=["Automotora"])
```

### Conclusión Arquitectural:
Tu diseño actual es sólido y flexible. Pasar de vender ropa o medicamentos a vender autos **no requiere reescribir nada**. Solo implicará:
1. Crear una tabla satélite `VehiculoDetalleModel` con clave foránea a `prod_id`.
2. Reutilizar la lógica de depósitos/cajas bajo el concepto de "Sucursales de exhibición".
3. Tu buscador, filtros por categoría, subcategorías con íconos vectoriales y el carrito seguirán funcionando exactamente igual.















<!-- api-backend/docs/architecture/diagrama_arquitectura_backend.md -->

# 🏛️ Topología de Infraestructura del Sistema (VetCore / NorthCode)

> 📌 **Nota de Organización:** Este diagrama de topología global y orquestación de contenedores Docker ha sido trasladado al directorio de infraestructura del proyecto:
> 👉 **[infrastructure/README.md](file:///home/ary/Documentos/proyect/app/vet-core/infrastructure/README.md)** | **[infrastructure/diagrama_arquitectura.md](file:///home/ary/Documentos/proyect/app/vet-core/infrastructure/diagrama_arquitectura.md)**

Para la documentación de la arquitectura interna de código del backend (FastAPI, Routers, Schemas, Repositories, Models y ciclo de peticiones), consulta el archivo principal:
👉 **[api-backend/README.md](file:///home/ary/Documentos/proyect/app/vet-core/api-backend/README.md)**

---

```mermaid
graph TD
    %% ==========================================
    %% CAPA: CLIENTES Y FRONTENDS
    %% ==========================================
    subgraph layer_clients ["🌐 Capa de Clientes / Frontends Web (Vite + Nginx)"]
        F1["Frontend: Veterinaria Beltramelli<br/><code>veterinaria-beltramelli.com</code>"]
        F2["Frontend: Vestimenta Flor de Loto<br/><code>flordeloto-moda.northcode-uy.com</code>"]
        FN["Frontend: Tenant N - Escalabilidad<br/><code>cliente-n.com</code>"]
    end

    %% ==========================================
    %% CAPA: DOCKER NETWORK (AISLAMIENTO PRIVADO)
    %% ==========================================
    subgraph docker_network ["🐳 Red Privada Docker: northcode-net"]

        %% Contenedores Backend Independientes
        subgraph backend_containers ["🚀 Contenedores Backend - FastAPI / Mismo Artefacto Docker"]
            BV["Container: backend_vet_beltramelli<br/><b>Puerto Host: 8001</b><br/>TENANT_TYPE=VET | AGENDA=true"]
            BF["Container: backend_vestimenta_flordeloto<br/><b>Puerto Host: 8002</b><br/>TENANT_TYPE=RETAIL | AGENDA=false"]
            BN["Container: backend_tenant_n<br/><b>Puerto Host: 800X</b><br/>Configuracion Dinamica"]
        end

        %% Contenedor Unico de Base de Datos
        subgraph db_container ["🐘 Cluster PostgreSQL 15 - vet_db_bel:5432"]
            PG_ENGINE[("Motor PostgreSQL Server")]

            subgraph isolated_databases ["Bases de Datos Logicas Aisladas"]
                DB1[("vet_beltramelli_db<br/>Dueno: usr_veterinaria")]
                DB2[("flor_de_loto_db<br/>Dueno: usr_flordeloto")]
                DBN[("tenant_n_db<br/>Dueno: usr_tenant_n")]
            end

            PG_ENGINE --- DB1
            PG_ENGINE --- DB2
            PG_ENGINE --- DBN
        end
    end

    %% ==========================================
    %% CAPA: ALMACENAMIENTO DE OBJETOS EXTERNO
    %% ==========================================
    subgraph cloudflare_r2 ["☁️ Almacenamiento de Objetos: Cloudflare R2 - Stateless"]
        R2_1[("Bucket: vetcore-media<br/>media.veterinaria-beltramelli.com")]
        R2_2[("Bucket: flordeloto-media<br/>media.flordeloto.com")]
        R2_N[("Bucket: tenant-n-media<br/>media.tenant-n.com")]
    end

    %% ==========================================
    %% FLUJO DE CONEXIONES Y DEPENDENCIAS
    %% ==========================================
    F1 -->|HTTP Proxy / REST| BV
    F2 -->|HTTP Proxy / REST| BF
    FN -->|HTTP Proxy / REST| BN

    BV -->|Conexion Aislada| DB1
    BF -->|Conexion Aislada| DB2
    BN -->|Conexion Aislada| DBN

    BV -.->|S3 API Boto3| R2_1
    BF -.->|S3 API Boto3| R2_2
    BN -.->|S3 API Boto3| R2_N

    %% ==========================================
    %% ESTILOS VISUALES
    %% ==========================================
    classDef clientStyle fill:#0f172a,stroke:#38bdf8,stroke-width:2px,color:#fff;
    classDef backendStyle fill:#1e293b,stroke:#3b82f6,stroke-width:2px,color:#fff;
    classDef dbStyle fill:#064e3b,stroke:#10b981,stroke-width:2px,color:#fff;
    classDef r2Style fill:#431407,stroke:#f97316,stroke-width:2px,color:#fff;

    class F1,F2,FN clientStyle;
    class BV,BF,BN backendStyle;
    class PG_ENGINE,DB1,DB2,DBN dbStyle;
    class R2_1,R2_2,R2_N r2Style;
```




este esta bin parami no hay qu alterarlo 




--!>




## 🧭 Navegación Rápida

- 📦 [Estructura del Proyecto y Accesos Directos](#-estructura-del-proyecto-y-accesos-directos)
- 🏛️ [Arquitectura en Capas del Backend](#-arquitectura-en-capas-del-backend)
- 🔄 [Diagrama de Secuencia: Ciclo de una Petición](#-diagrama-de-secuencia-ciclo-de-una-petición)
- 🧩 [Explicación Detallada de Módulos Core](#-explicación-detallada-de-los-componentes-core)
- 🛣️ [Mapa Completo de Endpoints REST (`/api`)](#-mapa-completo-de-endpoints-rest-api)
- 🌐 [Infraestructura y Orquestación Multi-Tenant](#-infraestructura-y-orquestación-multi-tenant)
- 🧪 [Auditoría y Pruebas Rápidas con `curl`](#-auditoría-y-pruebas-rápidas-con-curl)
- 💻 [Entorno de Desarrollo Local](#-entorno-de-desarrollo-local)
- 🛠️ [Scripts Utilitarios y Mantenimiento](#-scripts-utilitarios-y-mantenimiento)

---

## 📦 Estructura del Proyecto y Accesos Directos

Árbol actualizado al estado real del repositorio (omitidos `__pycache__/`, `venv/`, copias de respaldo y archivos excluidos por [`.dockerignore`](./.dockerignore)):

```text
api-backend/
├── Dockerfile                     # Imagen Python 3.12-slim con Uvicorn dinámico (${APP_PORT})
├── docker-compose.yml             # PostgreSQL 15 + 4 silos FastAPI en red northcode-net
├── .dockerignore                  # Excluye *descarte*, .env*, docs/, /static/
├── requirements.txt               # Dependencias Python fijadas (FastAPI, SQLAlchemy 2, Boto3, QR)
├── run_desarrollo.py              # CLI dev: resuelve clients/<tenant>/.env, crea DB, auto-migra columnas y lanza Uvicorn
├── README.md                      # Documentación técnica del backend
├── .env.example                   # Plantilla maestra de variables de entorno
├── .env.veterinaria               # Config tenant: Veterinaria Beltramelli
├── .env.flordeloto                # Config tenant: Flor de Loto
├── .env.ecopercha                 # Config tenant: EcoPercha
├── .env.apjoyas                   # Config tenant: AP Joyas
├── script-sql/
│   └── agregar.sql                # Scripts SQL manuales y migraciones puntuales
├── scripts/
│   ├── crear_admin.py             # Alta de superusuario con hash Bcrypt
│   ├── crear_caja.py              # Alta de cajas de depósito y QR
│   ├── importar_catalogo_csv.py   # Ingesta masiva CSV con deduplicación
│   └── seed_subcategorias.py      # Seed inicial de subcategorías e íconos
├── docs/
│   └── architecture/
│       ├── diagrama_arquitectura_backend.md # Topología de red y silos Docker
│       ├── diagrama_base_de_datos.md        # Diagrama ER completo PostgreSQL
│       └── diagram_modalidadFutura_Auto.md  # Extensión polimórfica automotriz
└── app/
    ├── __init__.py                # Inicializador del paquete app
    ├── main.py                    # Entrypoint FastAPI, lifespan DDL, CORS, /static y routers
    ├── config.py                  # Settings Pydantic v2 (DB, CORS, R2, Storefront, IA, Tenant)
    ├── database.py                # Motor SQLAlchemy 2.0, Pool LIFO y get_db()
    ├── security.py                # Hashing Bcrypt nativo, JWT (PyJOSE) y RBAC require_funcionario
    ├── router/                    # Controladores HTTP (Endpoints REST bajo /api)
    │   ├── __init__.py
    │   ├── auth_router.py         # Login OAuth2/JSON, registro de cliente y avatar
    │   ├── producto_router.py     # Catálogo público/admin, CRUD, upload R2 y QR
    │   ├── categoria_route.py     # CRUD y reordenamiento masivo de categorías
    │   ├── subcategoria_route.py  # CRUD de subcategorías e iconografía
    │   ├── ia_route.py            # Asistente IA (Gemini) protegido por RBAC
    │   ├── caja_router.py         # Endpoints de cajas QR (pendiente de montar en main.py)
    │   └── pedido_route.py        # Módulo reservado en router/ (aún no montado en main.py)
    ├── schemas/                   # DTOs Pydantic v2 (Validación / Serialización)
    │   ├── __init__.py
    │   ├── producto_schema.py     # Catálogo, variantes, admin, upload R2 y QR
    │   ├── categoria_schema.py    # DTOs de categorías y reordenamiento
    │   ├── subcategoria_schema.py # DTOs de subcategorías e iconografía
    │   ├── ia_schema.py           # ProductSuggestRequest y ProductSuggestResponse
    │   ├── user_schema.py         # LoginRequestSchema, UserRegisterSchema y TokenResponseSchema
    │   └── caja_schema.py         # Contenedores físicos e ítems en depósito
    ├── repositories/              # Persistencia SQLAlchemy 2.0
    │   ├── __init__.py
    │   ├── product_repo.py        # Queries sin N+1, búsqueda multi-campo, CRUD y borrado seguro
    │   ├── categoria_repo.py      # CRUD con conteo products_count y reordenamiento batch
    │   └── subcategoria_repo.py   # CRUD de subcategorías y limpieza N:M
    ├── models/                    # Entidades ORM declarativas PostgreSQL (15 tablas)
    │   ├── __init__.py            # Índice maestro en orden de dependencias FK
    │   ├── user_model.py          # Tabla 'usuarios': cuentas y roles RBAC
    │   ├── cliente_model.py       # Tabla 'clientes': perfil y deuda corriente
    │   ├── funcionario_model.py   # Tabla 'funcionarios': cargo y matrícula
    │   ├── categoria_model.py     # Tabla 'categoria': agrupador principal + orden
    │   ├── subcategoria_model.py  # Tabla 'subcategoria': subclasificación + ícono/URL
    │   ├── color_model.py         # Tabla 'color': paleta comercial HEX
    │   ├── producto_model.py      # Tabla 'producto': entidad central del catálogo
    │   ├── producto_variante_model.py # Tabla 'producto_variante': SKU, talle, stock
    │   ├── producto_subcategoria_model.py # Pivote N:M producto <-> subcategoría
    │   ├── imagen_url_model.py    # Tabla 'imagen_url': URLs R2 / fallback local
    │   ├── caja_model.py          # Tabla 'cajas': depósitos físicos con QR
    │   ├── caja_item_model.py     # Tabla 'caja_items': stock de SKUs por caja
    │   ├── pedido_model.py        # Tabla 'pedido': cabecera y estado comercial
    │   ├── pedido_detalle_model.py# Tabla 'pedido_detalle': snapshot de precio
    │   └── pago_model.py          # Tabla 'pagos': comprobantes y liquidación
    ├── services/                  # Lógica de dominio e integraciones externas
    │   ├── ia_service.py          # Cliente REST hacia Google Gemini (generateContent)
    │   ├── storage_service.py     # Cliente Boto3/S3 Cloudflare R2 + fallback /static
    │   ├── qr_generator.py        # Payloads carrito React / interno y PNG QR en memoria
    │   ├── product_service.py     # Utilidades de catálogo / importación
    │   └── whatsapp_service.py    # Utilidades de mensajería WhatsApp
    └── static/                    # Fallback estático local e ingesta
        ├── productos.csv          # Planilla origen para importación masiva
        └── productos/             # Imágenes locales y script imagen.py
```

### 📂 Accesos Directos por Capa (Desplegables)

<details>
<summary><b>⚙️ Raíz, Configuración, Scripts y Arquitectura</b></summary>

* **Raíz:**
  [Dockerfile](./Dockerfile) ·
  [docker-compose.yml](./docker-compose.yml) ·
  [.dockerignore](./.dockerignore) ·
  [requirements.txt](./requirements.txt) ·
  [run_desarrollo.py](./run_desarrollo.py) ·
  [README.md](./README.md)
* **Entornos:**
  [.env.example](./.env.example) ·
  [.env.veterinaria](./.env.veterinaria) ·
  [.env.flordeloto](./.env.flordeloto) ·
  [.env.ecopercha](./.env.ecopercha) ·
  [.env.apjoyas](./.env.apjoyas)
* **Scripts y SQL:**
  [script-sql/agregar.sql](./script-sql/agregar.sql) ·
  [crear_admin.py](./scripts/crear_admin.py) ·
  [crear_caja.py](./scripts/crear_caja.py) ·
  [importar_catalogo_csv.py](./scripts/importar_catalogo_csv.py) ·
  [seed_subcategorias.py](./scripts/seed_subcategorias.py)
* **Arquitectura:**
  [diagrama_arquitectura_backend.md](./docs/architecture/diagrama_arquitectura_backend.md) ·
  [diagrama_base_de_datos.md](./docs/architecture/diagrama_base_de_datos.md) ·
  [diagram_modalidadFutura_Auto.md](./docs/architecture/diagram_modalidadFutura_Auto.md)

</details>

<details>
<summary><b>🚀 Core, Routers, Schemas, Repositories y Services</b></summary>

* **Core (`app/`):**
  [main.py](./app/main.py) ·
  [config.py](./app/config.py) ·
  [database.py](./app/database.py) ·
  [security.py](./app/security.py)
* **Routers (`app/router/`):**
  [auth_router.py](./app/router/auth_router.py) ·
  [producto_router.py](./app/router/producto_router.py) ·
  [categoria_route.py](./app/router/categoria_route.py) ·
  [subcategoria_route.py](./app/router/subcategoria_route.py) ·
  [ia_route.py](./app/router/ia_route.py) ·
  [caja_router.py](./app/router/caja_router.py)
* **Schemas (`app/schemas/`):**
  [producto_schema.py](./app/schemas/producto_schema.py) ·
  [categoria_schema.py](./app/schemas/categoria_schema.py) ·
  [subcategoria_schema.py](./app/schemas/subcategoria_schema.py) ·
  [ia_schema.py](./app/schemas/ia_schema.py) ·
  [user_schema.py](./app/schemas/user_schema.py) ·
  [caja_schema.py](./app/schemas/caja_schema.py)
* **Repositories (`app/repositories/`):**
  [product_repo.py](./app/repositories/product_repo.py) ·
  [categoria_repo.py](./app/repositories/categoria_repo.py) ·
  [subcategoria_repo.py](./app/repositories/subcategoria_repo.py)
* **Services (`app/services/`):**
  [ia_service.py](./app/services/ia_service.py) ·
  [storage_service.py](./app/services/storage_service.py) ·
  [qr_generator.py](./app/services/qr_generator.py) ·
  [product_service.py](./app/services/product_service.py) ·
  [whatsapp_service.py](./app/services/whatsapp_service.py)

</details>

<details>
<summary><b>🗄️ Modelos ORM (15 tablas) y Estáticos</b></summary>

* **Índice Maestro:** [app/models/__init__.py](./app/models/__init__.py)
* **Catálogo:**
  [producto_model.py](./app/models/producto_model.py) ·
  [producto_variante_model.py](./app/models/producto_variante_model.py) ·
  [categoria_model.py](./app/models/categoria_model.py) ·
  [subcategoria_model.py](./app/models/subcategoria_model.py) ·
  [producto_subcategoria_model.py](./app/models/producto_subcategoria_model.py) ·
  [color_model.py](./app/models/color_model.py) ·
  [imagen_url_model.py](./app/models/imagen_url_model.py)
* **Usuarios / Roles:**
  [user_model.py](./app/models/user_model.py) ·
  [cliente_model.py](./app/models/cliente_model.py) ·
  [funcionario_model.py](./app/models/funcionario_model.py)
* **Depósito / Pedidos / Pagos:**
  [caja_model.py](./app/models/caja_model.py) ·
  [caja_item_model.py](./app/models/caja_item_model.py) ·
  [pedido_model.py](./app/models/pedido_model.py) ·
  [pedido_detalle_model.py](./app/models/pedido_detalle_model.py) ·
  [pago_model.py](./app/models/pago_model.py)
* **Estáticos (`app/static/`):**
  [productos.csv](./app/static/productos.csv) ·
  [imagen.py](./app/static/productos/imagen.py)

</details>

---

## 🏛️ Arquitectura en Capas del Backend

Ningún router consulta la base de datos directamente sin pasar por validación Pydantic v2 y repositorios o utilidades de seguridad/servicios:

```mermaid
flowchart TD
    subgraph Clients ["🌐 Clientes Externos"]
        WC["Web Client (React 19)"]
        AP["Admin Portal (Flutter)"]
        SW["Swagger UI / OpenAPI (/docs)"]
    end

    subgraph Entry ["🚀 Punto de Entrada y Configuración"]
        MAIN["📄 main.py<br/>FastAPI + lifespan + CORS + /static"]
        CONF["📄 config.py<br/>Pydantic Settings + .env Loader"]
    end

    subgraph Routers ["🛣️ Routers Activos (/api)"]
        R_PROD["📄 producto_router.py (/api/productos)"]
        R_CAT["📄 categoria_route.py (/api/categorias)"]
        R_SUB["📄 subcategoria_route.py (/api/subcategorias)"]
        R_AUTH["📄 auth_router.py (/api/auth)"]
        R_IA["📄 ia_route.py (/api/ia)"]
    end

    subgraph Schemas ["🛡️ Validación y DTOs (Pydantic v2)"]
        S_PROD["producto_schema.py"]
        S_CAT["categoria_schema.py / subcategoria_schema.py"]
        S_USER["user_schema.py"]
        S_IA["ia_schema.py"]
    end

    subgraph Logic ["⚙️ Repositorios, Seguridad y Servicios"]
        REPO_PROD["product_repo.py"]
        REPO_CAT["categoria_repo.py / subcategoria_repo.py"]
        SEC["security.py (Bcrypt + JWT + RBAC)"]
        SERV_ST["storage_service.py (Cloudflare R2)"]
        SERV_QR["qr_generator.py (QR Vitrina/Interno)"]
        SERV_IA["ia_service.py (Gemini API)"]
    end

    subgraph ORM ["🗄️ Modelos ORM y Pool BD"]
        MODELS["app/models/* (15 tablas)"]
        DB["database.py (Pool LIFO + get_db)"]
    end

    subgraph Infrastructure ["☁️ Persistencia e Integraciones"]
        PG[("🐘 PostgreSQL 15")]
        R2[("☁️ Cloudflare R2")]
        GEMINI[("✨ Google Gemini API")]
    end

    Clients -->|HTTP REST / JSON| MAIN
    MAIN --- CONF
    MAIN --> R_PROD
    MAIN --> R_CAT
    MAIN --> R_SUB
    MAIN --> R_AUTH
    MAIN --> R_IA

    R_PROD --> S_PROD
    R_CAT --> S_CAT
    R_SUB --> S_CAT
    R_AUTH --> S_USER
    R_IA --> S_IA

    R_PROD --> REPO_PROD
    R_PROD -.-> SERV_ST
    R_PROD -.-> SERV_QR
    R_CAT --> REPO_CAT
    R_SUB --> REPO_CAT
    R_AUTH --> SEC
    R_IA --> SEC
    R_IA --> SERV_IA

    REPO_PROD --> MODELS
    REPO_CAT --> MODELS
    REPO_PROD --> DB
    REPO_CAT --> DB
    SEC -.-> DB

    DB -->|SQLAlchemy 2.0| PG
    SERV_ST -->|Boto3 S3| R2
    SERV_IA -->|HTTPS JSON| GEMINI

    click MAIN "./app/main.py" "Abrir main.py"
    click CONF "./app/config.py" "Abrir config.py"
    click DB "./app/database.py" "Abrir database.py"
    click SEC "./app/security.py" "Abrir security.py"
    click R_PROD "./app/router/producto_router.py" "Abrir producto_router.py"
    click R_AUTH "./app/router/auth_router.py" "Abrir auth_router.py"
    click R_IA "./app/router/ia_route.py" "Abrir ia_route.py"
    click REPO_PROD "./app/repositories/product_repo.py" "Abrir product_repo.py"
```

---

## 🔄 Diagrama de Secuencia: Ciclo de Vida de una Petición

Flujo completo de `GET /api/productos/agrupados` desde el storefront React hasta PostgreSQL:

```mermaid
sequenceDiagram
    autonumber
    actor Cliente as 🌐 Cliente Web (React)
    participant Main as 🚀 main.py (FastAPI)
    participant CORS as 🛡️ CORSMiddleware
    participant Router as 🛣️ producto_router.py
    participant DBDep as 💉 database.py (get_db)
    participant Repo as 📦 product_repo.py
    participant PG as 🐘 PostgreSQL 15
    participant Schema as 📋 producto_schema.py

    Cliente->>Main: GET /api/productos/agrupados
    Main->>CORS: Valida Origin (origins_list) y Allowed Methods
    CORS-->>Main: Origen permitido
    Main->>Router: Enruta a listar_agrupados()

    Router->>DBDep: Inyecta Session = Depends(get_db)
    DBDep->>DBDep: Toma conexión del pool LIFO (SessionLocal)
    DBDep-->>Router: Sesión transaccional activa (db)

    Router->>Repo: get_productos_agrupados(db)
    Note over Repo: Eager loading con joinedload(rel_imagenes)<br/>y selectinload(rel_variantes / rel_subcategoria)
    Repo->>PG: Ejecuta SELECT filtrado por _criterios_visibilidad_publica()
    PG-->>Repo: Categorías ordenadas por cat_orden y productos activos

    Repo-->>Router: Colección agrupada por categoría
    Router->>Schema: Serializa a list[ProdCatAgrupadaSchema]
    Schema-->>Router: DTO JSON validado

    Router-->>DBDep: Finaliza petición
    DBDep->>DBDep: finally: db.close() (devuelve conexión al pool)
    Router-->>Cliente: HTTP 200 OK + JSON
```

---

## 🧩 Explicación Detallada de los Componentes Core

### 1. [`app/main.py`](./app/main.py) — Entrypoint FastAPI
* Gestiona el arranque mediante el gestor [`lifespan()`](./app/main.py#L25-L28), ejecutando `Base.metadata.create_all(bind=engine)` tras importar [`app.models`](./app/models/__init__.py).
* Configura `CORSMiddleware` con `origins_list` y `allow_credentials` calculados en [`app/config.py`](./app/config.py#L221-L222).
* Registra bajo el prefijo `/api` los 5 routers activos: [`auth_router`](./app/router/auth_router.py), [`producto_router`](./app/router/producto_router.py), [`categoria_route`](./app/router/categoria_route.py), [`subcategoria_route`](./app/router/subcategoria_route.py) e [`ia_route`](./app/router/ia_route.py).
* Monta `/static` sobre `app/static/` para servir recursos locales cuando no se utiliza Cloudflare R2 y expone `GET /` ([`read_root()`](./app/main.py#L81-L87)) como *Health Check*.

### 2. [`app/config.py`](./app/config.py) — Configuración Multi-Tenant (`pydantic-settings`)
* Carga variables desde el entorno del contenedor (Docker `env_file`) o desde `ENV_FILE` (por defecto `.env`).
* Propiedades derivadas clave en [`Settings`](./app/config.py#L37-L216):
  * `DATABASE_URL`: URI PostgreSQL construida con `DB_USER`, `DB_PASSWORD`, `DB_HOST`, `DB_PORT`, `DB_NAME`.
  * `CORS_ORIGINS` / `CORS_ALLOW_CREDENTIALS`: en `development` habilita `["*"]` con credenciales en `False`; en `production` parsea `ALLOWED_ORIGINS` con credenciales en `True`.
  * `RESOLVED_TENANT_ID`: resuelve el prefijo del tenant (`tenants/<tenant>/productos/...`) en Cloudflare R2 desde `TENANT_ID` o el sufijo de `ENV_FILE`.
  * `RESOLVED_STOREFRONT_URL`: determina la URL pública de la tienda React (`STOREFRONT_URL` → `FRONTEND_URL` → `ALLOWED_ORIGINS` → fallback `http://localhost:5173`) para construir los enlaces QR de vitrina.
  * `RESOLVED_BASE_URL`: usa `BASE_URL` o detecta la IP local vía [`obtener_ip_local()`](./app/config.py#L21-L30).
  * Bloque **IA**: `AI_ASSISTANT_ENABLED`, `AI_PROVIDER`, `AI_MODEL` (default `gemini-3.5-flash-lite`) y `AI_API_KEY`.

### 3. [`app/database.py`](./app/database.py) — Conexión y Pool LIFO
* Define [`Base`](./app/database.py#L19-L21) (`DeclarativeBase` de SQLAlchemy 2.0) y [`engine`](./app/database.py#L37-L44) con `pool_pre_ping=True`, `pool_size=10`, `max_overflow=20` y `pool_use_lifo=True`.
* [`get_db()`](./app/database.py#L60-L70) provee sesiones transaccionales por request garantizando `db.close()` en `finally`.

### 4. [`app/security.py`](./app/security.py) — Criptografía, JWT y RBAC
* [`get_password_hash()`](./app/security.py#L37-L41) y [`verify_password()`](./app/security.py#L27-L34) utilizan `bcrypt` nativo truncando a 72 bytes.
* [`create_access_token()`](./app/security.py#L48-L62) y [`decode_access_token()`](./app/security.py#L65-L73) firman y verifican JWT (`HS256` vía `python-jose`).
* [`get_current_user()`](./app/security.py#L76-L103) y [`require_funcionario()`](./app/security.py#L106-L116) validan que el usuario esté activo (`usu_activo`) y pertenezca a `ADMIN_ROLES = {"FUNCIONARIO", "ADMIN", "SUPERADMIN"}`.

### 5. Capa de Servicios (`app/services/`)
* [`R2StorageService`](./app/services/storage_service.py#L27-L124) ([`storage_service.py`](./app/services/storage_service.py)): Valida MIME (`image/jpeg`, `image/png`, `image/webp`) y límite de **5 MB**, sube vía `boto3` (S3v4) a Cloudflare R2 bajo `tenants/<tenant_id>/productos/<uuid>.<ext>` o guarda en `app/static/productos/` como fallback local.
* [`qr_generator.py`](./app/services/qr_generator.py): [`construir_metadata_qr_producto()`](./app/services/qr_generator.py#L34-L99) genera payloads de carrito (`${RESOLVED_STOREFRONT_URL}/revision?cart=...`) o códigos internos (`<TENANT>-<prod_id>` / código de barras); [`generar_qr_producto_png()`](./app/services/qr_generator.py#L102-L166) renderiza el PNG en memoria (con etiqueta opcional si `Pillow` está disponible).
* [`sugerir_producto_gemini()`](./app/services/ia_service.py#L21-L129) ([`ia_service.py`](./app/services/ia_service.py)): Consume la API REST de Google Gemini (`generateContent` con `responseSchema`) para sugerir 3 nombres comerciales y 1 descripción refinada.

### 6. Capa de Repositorios (`app/repositories/`)
* [`product_repo.py`](./app/repositories/product_repo.py): Evita consultas N+1 mediante [`_opciones_carga_completa()`](./app/repositories/product_repo.py#L34-L44), implementa búsqueda multi-campo tokenizada ([`_aplicar_filtros_busqueda()`](./app/repositories/product_repo.py#L69-L117)), calcula elegibilidad de eliminación física (`puede_eliminarse` y `motivo_no_eliminable` en [`_adjuntar_estado_eliminacion()`](./app/repositories/product_repo.py#L120-L153)) y bloquea con `FOR UPDATE` en [`delete_producto()`](./app/repositories/product_repo.py#L433-L516) para devolver `409 Conflict` si el producto tiene pedidos o cajas asociadas.
* [`categoria_repo.py`](./app/repositories/categoria_repo.py): Incluye conteo agregado `products_count` en una sola query ([`get_all_categorias()`](./app/repositories/categoria_repo.py#L33-L48)) y reordenamiento transaccional ([`reordenar_categorias()`](./app/repositories/categoria_repo.py#L126-L140)).
* [`subcategoria_repo.py`](./app/repositories/subcategoria_repo.py): CRUD de subcategorías y limpieza de vínculos en `producto_subcategoria`.

---

## 🛣️ Mapa Completo de Endpoints REST (`/api`)

### 1. Autenticación ([`auth_router.py`](./app/router/auth_router.py) — `/api/auth`)
* `POST /api/auth/token`: Login OAuth2 `form-data` (`username` acepta email o WhatsApp) → [`TokenResponseSchema`](./app/schemas/user_schema.py#L29-L39).
* `POST /api/auth/login`: Login JSON ([`LoginRequestSchema`](./app/schemas/user_schema.py#L12-L15)) → [`TokenResponseSchema`](./app/schemas/user_schema.py#L29-L39).
* `POST /api/auth/register/cliente`: Registro público de comprador ([`UserRegisterSchema`](./app/schemas/user_schema.py#L18-L26)) con creación en `usuarios` y `clientes`.
* `POST /api/auth/upload-avatar/{user_id}`: Subida de avatar local en `app/static/clientes/`.

### 2. Productos, Storage y QR ([`producto_router.py`](./app/router/producto_router.py) — `/api/productos`)
* `GET /api/productos/agrupados`: Catálogo público agrupado por categorías ordenadas (`ProdCatAgrupadaSchema`).
* `GET /api/productos/filtrados?cat_id=&search=`: Buscador y filtrado público por categoría y texto libre.
* `GET /api/productos/admin/listado?skip=&limit=&cat_id=&search=`: Listado administrativo paginado con `puede_eliminarse` y `motivo_no_eliminable`.
* `GET /api/productos/admin/filtrados?cat_id=&search=`: Buscador administrativo irrestricto (incluye inactivos, ocultos y sin stock).
* `POST /api/productos/upload-imagen`: Subida binaria `multipart/form-data` a Cloudflare R2 / fallback `/static`.
* `GET /api/productos/{prod_id}/qr?var_id=&tipo=vitrina|interno`: Metadatos QR para carrito React o góndola.
* `GET /api/productos/{prod_id}/qr/imagen?var_id=&tipo=&size=&con_etiqueta=`: Imagen PNG imprimible (`image/png`).
* `GET /api/productos/{prod_id}`: Ficha individual de producto.
* `POST /api/productos/{prod_id}/imagenes?principal=`: Sube imagen y la vincula al producto.
* `POST /api/productos`: Alta integral de producto con imágenes, subcategorías y variantes.
* `PUT /api/productos/{prod_id}`: Actualización integral de producto, galería y variantes.
* `DELETE /api/productos/{prod_id}?permanente=false|true`: Baja lógica o eliminación física definitiva.
* `PATCH /api/productos/{prod_id}/vitrina`: Conmuta `prod_visible`.

### 3. Categorías ([`categoria_route.py`](./app/router/categoria_route.py) — `/api/categorias`)
* `GET /api/categorias` · `GET /api/categorias/{cat_id}` · `POST /api/categorias` · `PUT /api/categorias/{cat_id}` · `PATCH /api/categorias/reordenar` · `DELETE /api/categorias/{cat_id}`.

### 4. Subcategorías ([`subcategoria_route.py`](./app/router/subcategoria_route.py) — `/api/subcategorias`)
* `GET /api/subcategorias` · `GET /api/subcategorias/{subc_id}` · `POST /api/subcategorias` · `PUT /api/subcategorias/{subc_id}` · `DELETE /api/subcategorias/{subc_id}`.

### 5. Asistente IA ([`ia_route.py`](./app/router/ia_route.py) — `/api/ia`)
* `POST /api/ia/sugerir-producto`: Requiere JWT con rol administrativo (`require_funcionario`). Recibe [`ProductSuggestRequest`](./app/schemas/ia_schema.py#L13-L24) y retorna [`ProductSuggestResponse`](./app/schemas/ia_schema.py#L27-L29).

### 6. Módulos en `router/` aún no montados en [`app/main.py`](./app/main.py)
* [`caja_router.py`](./app/router/caja_router.py): Expone `GET /cajas/{codigo}` y `GET /cajas/{codigo}/qr` (listo para incluirse en `main.py` cuando se active el módulo de cajas).
* [`pedido_route.py`](./app/router/pedido_route.py): Archivo reservado en el árbol de routers (actualmente no montado).

---

## 🌐 Infraestructura y Orquestación Multi-Tenant

> 💡 **Documentación extendida de infraestructura:**
> 👉 **[infrastructure/README.md](../infrastructure/README.md)** · **[infrastructure/diagrama_arquitectura.md](../infrastructure/diagrama_arquitectura.md)** · **[diagrama_base_de_datos.md](./docs/architecture/diagrama_base_de_datos.md)**

### Orquestación en [`docker-compose.yml`](./docker-compose.yml) (Red externa `northcode-net`)

| Servicio Compose | Contenedor | Archivo `.env` | Volumen Estático |
| :--- | :--- | :--- | :--- |
| `db-vet_bel` | `vet_db_bel` (`postgres:15`) | `.env` raíz | `api-backend_postgres_data_vet_bel` |
| `backend-veterinaria` | `backend_vet_beltramelli` | `.env.veterinaria` | `./static/veterinaria:/app/static` |
| `backend-flordeloto` | `backend_vestimenta_flordeloto` | `.env.flordeloto` | `./static/flordeloto:/app/static` |
| `backend-ecopercha` | `backend_ecopercha` | `.env.ecopercha` | `./static/ecopercha:/app/static` |
| `backend-apjoya` | `backend_apjoya` | `.env.ecopercha` *(revisar hacia `.env.apjoyas`)* | `./static/apjoya:/app/static` |

*(Los puertos de cada backend no se exponen públicamente en producción; los frontends NGINX se comunican internamente vía DNS Docker en `northcode-net`).*

---

## 🧪 Auditoría y Pruebas Rápidas con `curl`

### 1. Health Check y Catálogo Agrupado (Landing Page)
```bash
curl -s http://localhost:8001/ | python3 -m json.tool
curl -s http://localhost:8001/api/productos/agrupados | python3 -m json.tool
```

### 2. Buscador Público y Buscador Administrativo
```bash
# Búsqueda pública por palabra clave:
curl -s "http://localhost:8001/api/productos/filtrados?search=shampoo" | python3 -m json.tool

# Filtrar productos públicos por categoría:
curl -s "http://localhost:8001/api/productos/filtrados?cat_id=1" | python3 -m json.tool

# Listado administrativo paginado:
curl -s "http://localhost:8001/api/productos/admin/listado?skip=0&limit=20" | python3 -m json.tool
```

### 3. Login y Generación de Token JWT
```bash
curl -s -X POST http://localhost:8001/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email": "admin@beltramelli.com", "password": "tu_password_aqui"}' | python3 -m json.tool
```

### 4. Medición de Latencia HTTP
```bash
curl -o /dev/null -s -w "HTTP Code: %{http_code} | Tiempo Total: %{time_total}s\n" http://localhost:8001/api/productos/agrupados
```

---

## 💻 Entorno de Desarrollo Local

### 1. Requisitos e Instalación
* Python 3.12+, Docker / Docker Compose V2 y PostgreSQL 15 en el puerto `5432`.
```bash
cd api-backend
python3 -m venv venv
source venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

### 2. Ejecución por Tenant con [`run_desarrollo.py`](./run_desarrollo.py)
El script prioriza `clients/<tenant>/.env` (y hace fallback automático a `.env.<tenant>` en `api-backend/` para clientes en transición), forzando en memoria `DB_HOST=localhost`, `IS_DOCKER=false` y `ENV_MODE=development`. Además verifica y crea la base de datos si falta, sincroniza tablas y columnas faltantes (`ALTER TABLE ... ADD COLUMN IF NOT EXISTS`) sin pérdida de datos y lanza Uvicorn con `--reload`:

```bash
# Ejemplos de ejecución local:
python run_desarrollo.py ecopercha     # Usa ../clients/ecopercha/.env (estructura nueva)
python run_desarrollo.py veterinaria   # Alias de veterinariabeltrameli (fallback .env.veterinaria)
python run_desarrollo.py flordeloto    # Fallback .env.flordeloto
python run_desarrollo.py apjoyas       # Fallback .env.apjoyas
```

> **Nota de despliegue Docker:** El despliegue productivo modular se realiza desde la raíz con [`../deploy.sh`](../deploy.sh) y [`../docker-compose.base.yml`](../docker-compose.base.yml) (`COMPOSE_PROFILES=fullstack`). El archivo [`docker-compose.yml`](./docker-compose.yml) local permanece solo como soporte legacy durante la migración.

---

## 🛠️ Scripts Utilitarios y Mantenimiento

Ubicados en [scripts/](./scripts):

- 📄 [crear_admin.py](./scripts/crear_admin.py): Crea o actualiza el usuario administrador en la BD del tenant configurado en `.env`.
- 📄 [crear_caja.py](./scripts/crear_caja.py): Crea una caja física de depósito, asocia productos/variantes y exporta el código QR.
- 📄 [importar_catalogo_csv.py](./scripts/importar_catalogo_csv.py): Ingesta masiva de productos desde CSV (ej. [`app/static/productos.csv`](./app/static/productos.csv)) con normalización de variantes y colores.
- 📄 [seed_subcategorias.py](./scripts/seed_subcategorias.py): Puebla subcategorías iniciales vinculadas con claves de íconos Lucide.

---

## 📚 Enlaces de Referencia Técnica

* 🚀 [FastAPI Documentation](https://fastapi.tiangolo.com/)
* 🗄️ [SQLAlchemy 2.0 Unified Tutorial](https://docs.sqlalchemy.org/en/20/tutorial/)
* 🛡️ [Pydantic v2 Documentation](https://docs.pydantic.dev/latest/)
* ☁️ [Cloudflare R2 S3 API Reference](https://developers.cloudflare.com/r2/api/s3/api/)
* 🐘 [PostgreSQL 15 Documentation](https://www.postgresql.org/docs/15/)
* 🌐 [Documentación de Infraestructura del Proyecto](../infrastructure/README.md)
