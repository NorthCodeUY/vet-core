<!-- apps/web-client/README.md -->

# 🚀 Web Client — Motor Web y E-commerce Agnóstico (SaaS Multi-Tenant)

Plataforma Web y Motor de E-commerce **multi-tenant de marca blanca (White-Label)** desarrollado con **React 19**, **Vite 8**, **TypeScript 5.9** y **Tailwind CSS v3.4**.

El proyecto opera bajo una **Arquitectura de Aislamiento por Silos en Tiempo de Ejecución (Zero-Rebuild)**: una única imagen inmutable de contenedor sirve a múltiples clientes comerciales (veterinarias, barberías, boutiques de indumentaria, joyerías, etc.) adaptando su identidad corporativa, variantes visuales, pasarelas de pago, módulos funcionales y catálogo de servicios/productos **sin recompilar el bundle de JavaScript**.

---

## 📖 Sub-Documentaciones Modulares y Arquitectura

Para facilitar la auditoría técnica y lectura del código, la documentación se organiza en módulos especializados:

* 🏠 **[Módulo Landing Page (`src/pages/landing/README.md`)](src/pages/landing/README.md)**:  
  Orquestación de [`LlandingPage.tsx`](src/pages/landing/LlandingPage.tsx), motor de alternancia automática de fondos (`bg-vete-secondary` ↔ `bg-vete-dark`), divisores SVG ([`SectionDivider.tsx`](src/components/SectionDivider.tsx)), animación ambiental en scroll ([`AmbientScrollAnimation.tsx`](src/components/animations/AmbientScrollAnimation.tsx)) y desglose de las secciones en `sessions/` ([`HederSession`](src/pages/landing/sessions/HederSession.tsx), [`HeroSession`](src/pages/landing/sessions/HeroSession.tsx), [`ProductsSession`](src/pages/landing/sessions/ProductsSession.tsx), [`ServicioSession`](src/pages/landing/sessions/ServicioSession.tsx), [`PlanSession`](src/pages/landing/sessions/PlanSession.tsx), [`PortfolioSession`](src/pages/landing/sessions/PortfolioSession.tsx), [`MapsSession`](src/pages/landing/sessions/MapsSession.tsx), [`AboutSection`](src/pages/landing/sessions/AboutSection.tsx) y [`FooterSession`](src/pages/landing/sessions/FooterSession.tsx)).

* 🔍 **[Módulo Detalle de Producto (`src/pages/productodetalle/README.md`)](src/pages/productodetalle/README.md)**:  
  Vista modal flotante ([`ProductoDetallePage.tsx`](src/pages/productodetalle/ProductoDetallePage.tsx)) accesible tanto desde la Landing como por enlace directo (`/producto/:id`), con galería interactiva, selector de variantes/colores, control de stock y barra inferior transaccional.

* 🛒 **[Módulo de Pedidos y Carrito (`src/pages/pedido/README.md`)](src/pages/pedido/README.md)**:  
  Panel lateral Off-Canvas ([`PedidoDrawer.tsx`](src/pages/pedido/PedidoDrawer.tsx)), edición de cantidad numérica en vivo ([`PedidoItemRow.tsx`](src/pages/pedido/PedidoItemRow.tsx)), acordeón colapsable con selección de pago y logística ([`PedidoFooterCollapsible.tsx`](src/pages/pedido/PedidoFooterCollapsible.tsx)), persistencia en URL por Deep Linking (`?cart=...`) y generador del mensaje estructurado para WhatsApp.

* 🏷️ **[Módulo Tarjetas e Iconografía (`src/components/ProductCard/REDMI.md`)](src/components/ProductCard/REDMI.md)**:  
  Resolución híbrida de íconos de subcategoría (SVG personalizado con fallback a [`DynamicIcon.tsx`](src/components/DynamicIcon.tsx) en Lucide).

* 🏛️ **[Diagrama de Arquitectura Global (`docs/architecture/diagrama_arquitectura_fontend.md`)](docs/architecture/diagrama_arquitectura_fontend.md)**:  
  Esquema de capas: Configuración en Runtime, Infraestructura HTTP, Capa de Estado y Fachadas (Hooks), y Capa de Presentación UI.

* 🔄 **[Diagrama de Secuencia de Integración (`docs/architecture/diagrama_secuencia_fronten.md`)](docs/architecture/diagrama_secuencia_fronten.md)**:  
  Flujo transaccional completo: Inicialización Zero-Rebuild → Petición REST a FastAPI → Mapeo DTO → Carrito con clave compuesta → Despacho por WhatsApp.

* 📑 **[Overview Integral de Arquitectura (`docs/architecture/overview.md`)](docs/architecture/overview.md)**:  
  Especificación de principios de diseño, contratos de datos, patrones de integración y reglas de diseño defensivo Anti-NaN.

* 📘 **[Manual Maestro Multi-Tenant (`clients/README.md`)](../../clients/README.md)**:  
  Guía operativa transversal para dar de alta y desplegar nuevos comercios en todo el ecosistema (Frontend Web, Admin Portal, Backend FastAPI, PostgreSQL y Cloudflare R2/Zero Trust).

---

## 🛠️ Stack Tecnológico Oficial

Según [`package.json`](package.json) y [`dockerfile`](dockerfile), el frontend se apoya en:

- ⚛️ **[React 19 (`^19.2.0`)](https://react.dev/)**: Biblioteca base para UI reactiva con hooks nativos (`useMemo`, `useState`, `useEffect`, `useContext`) y `createPortal`.
- ⚡ **[Vite 8 (`^8.0.0-beta.13`)](https://vite.dev/)**: Bundler con HMR, proxy inverso local (`/api` y `/static`) y transformación de SVG vía `vite-plugin-svgr` (`^5.2.0`).
- 📘 **[TypeScript (`~5.9.3`)](https://www.typescriptlang.org/docs/)**: Tipado estricto en contratos de datos, DTOs de API y configuración del tenant.
- 🎨 **[Tailwind CSS (`^3.4.17`)](https://tailwindcss.com/docs)**: Motor de utilidades CSS con tokens semánticos dinámicos (`vete-*`) respaldados por variables CSS en canales RGB.
- 🧭 **[React Router DOM (`^7.13.2`)](https://reactrouter.com/)**: Enrutamiento declarativo SPA definido en [`src/App.tsx`](src/App.tsx).
- 🧩 **[Lucide React (`^0.564.0`)](https://lucide.dev/)** y **[Lottie React (`^2.4.1`)](https://lottiereact.com/)**: Iconografía vectorial dinámica y animaciones JSON en Hero/Mantenimiento.
- 🐳 **[Docker](https://docs.docker.com/) (`node:22-alpine` + `nginx:stable-alpine`)**: Imagen multi-stage inmutable con enrutamiento SPA, caché desactivado en `/config/` y `/tenant/`, y proxy dinámico hacia FastAPI.

---

## 🧭 Enrutamiento SPA y Modos de Ejecución (`src/App.tsx`)

[`App.tsx`](src/App.tsx) envuelve la aplicación en `TenantProvider` → `PedidoProvider` y evalúa la bandera `features.is_maintenance` de `client_info.json`:

| Ruta | Comportamiento | Descripción |
| :--- | :--- | :--- |
| `/` | `<MaintenancePage />` o `<LandingPage />` | Si `features.is_maintenance` es `true`, muestra la pantalla de mantenimiento (`v1` o `v2` según `ui_variants.maintenance`); en caso contrario renderiza la Landing Page. |
| `/producto/:id` | `<ProductoDetalleWrapper />` | Enlace directo compartible: renderiza `<LandingPage />` de fondo y abre `<ProductoDetallePage />` como modal encima, resolviendo el producto desde `location.state` o buscándolo por `prod_id` en el catálogo. |
| `/revision` | `<LandingPage />` | Ruta de bypass para previsualizar la Landing Page aunque el modo mantenimiento esté activo. |
| `/configuracion` | `<LandingPage />` + `<TenantStudioDrawer />` | Solo disponible en desarrollo (`import.meta.env.DEV`): abre el estudio visual en vivo para editar secciones, tema, imágenes, bancos y feature flags. En producción redirige a `/`. |
| `*` | `<Navigate to="/" replace />` | Fallback global hacia la ruta raíz. |

---

## 🏢 Arquitectura Multi-Tenant (Zero-Rebuild SaaS)

La separación estricta entre la **identidad del tenant** y el **código fuente** permite desplegar múltiples comercios desde una única compilación:


```mermaid
flowchart TD
    subgraph Host ["💻 Directorio de Clientes (Host)"]
        ClientConfig["clients/<cliente>/config.json"]
        ClientAssets["clients/<cliente>/assets/*"]
    end

    subgraph ContainerMount ["🐳 Montaje en Runtime (Docker / switch-tenant.js)"]
        PublicConfig["public/config/client_info.json"]
        PublicTenant["public/tenant/*"]
    end

    subgraph FrontendApp ["🚀 Aplicación Web (React 19 + TypeScript)"]
        Provider["🏢 TenantProvider (tenant_context.tsx)"]
        Sanitize["🧹 stripJsonComments()"]
        Fallback["🛡️ Fusion con DEFAULT_CLIENT_CONFIG"]
        Theme["🎨 Inyector de Tema (theme_config.ts)"]
        RootCSS[":root { --vete-primary: R G B; --vete-base: R G B }"]
        TailwindCSS["🎨 Clases Semánticas (bg-vete-primary, text-vete-base)"]
        StaticAssets["🖼️ Consumo de Assets (/tenant/logo.svg, /tenant/hero.webp)"]
    end

    ClientConfig -->|Volumen :ro / Symlink local| PublicConfig
    ClientAssets -->|Volumen :ro / Symlink local| PublicTenant

    PublicConfig -->|fetch('/config/client_info.json')| Provider
    PublicTenant -.->|Consumo directo URL| StaticAssets
    Provider --> Sanitize
    Sanitize --> Fallback
    Fallback --> Theme
    Theme --> RootCSS
    RootCSS --> TailwindCSS
```


### Proceso de Inicialización:
1. **Montaje Estático:** En producción, Docker monta en solo lectura (`:ro`) el archivo `config.json` en `/usr/share/nginx/html/config/client_info.json` y los recursos en `/usr/share/nginx/html/tenant/`. En desarrollo local, [`switch-tenant.js`](scripts/switch-tenant.js) limpia `public/tenant/` y sincroniza `public/config/client_info.json` y `public/tenant/` desde `clients/<cliente>/`.
2. **Saneamiento Defensivo:** [`tenant_context.tsx`](src/context/tenant_context.tsx) solicita `/config/client_info.json` con `cache: 'no-store'` y ejecuta `stripJsonComments()` para remover comentarios `//` y `/* */` antes de invocar `JSON.parse()`.
3. **Inyección Cromática Dinámica:** [`theme_config.ts`](src/config/theme_config.ts) convierte los códigos hexadecimales (`#RRGGBB` / `#RGB`) a canales RGB separados por espacios (`39 93 158`) y los escribe en las variables `--vete-*` de `:root`. Además actualiza `document.title` y el favicon (`branding.favicon_url`).
4. **Resolución de Variantes (Strategy Pattern):** [`ui-config.ts`](src/config/ui-config.ts) expone `UI_REGISTRY` para resolver en runtime las variantes de `ProductCard` (`v1`, `v2`) y `HeroSection` (`v1`–`v4`). Por su parte, [`PortfolioCard.tsx`](src/components/PortfolioCard/PortfolioCard.tsx) y [`MaintenancePage.tsx`](src/pages/maintenance/MaintenancePage.tsx) resuelven sus propias variantes (`v1`, `v2`) desde `config.ui_variants`.

---

## 🔄 Comunicación con el Backend y Capa de Infraestructura

El consumo del backend FastAPI se desacopla mediante el patrón **Fachada (Facade)** ([`useProducts.ts`](src/hooks/useProducts.ts)) y una **Capa Anti-Corrupción (Mapper)** ([`product_mapper.ts`](src/mapper/product_mapper.ts)):

```mermaid
sequenceDiagram
    autonumber
    participant UI as 📦 ProductsSession.tsx (UI)
    participant Hook as 🪝 useProducts.ts (Fachada)
    participant Service as 🌐 product_service.ts (HTTP)
    participant Logger as 📡 logger.ts (Telemetría)
    participant Backend as ⚡ FastAPI Backend
    participant Mapper as 🔄 product_mapper.ts

    UI->>Hook: useProducts()
    Note over Hook: Evalúa features.has_products / has_backend
    alt Catálogo y Backend habilitados
        Hook->>Service: productService.fetchProductosAgrupados()
        Service->>Backend: GET /api/productos/agrupados
        alt Respuesta Exitosa (200 OK)
            Backend-->>Service: DTO JSON Crudo (ApiCategory[])
            Service-->>Hook: Retorna DTO sin procesar
            Hook->>Mapper: productMapper.toUIList(cat.productos)
            Note over Mapper: Resuelve R2/CDN, precios absolutos y subcategorías
            Mapper-->>Hook: ApiProduct[] normalizados
        else Error de Red o Servidor
            Backend-->>Service: Excepción HTTP
            Service->>Logger: logErrorToBackend(error, endpoint)
            Logger-->>Backend: POST /api/logs/frontend
            Service-->>Hook: Propaga error controlado
        end
    else Catálogo apagado o Modo Standalone
        Hook-->>Hook: Omite la petición HTTP
    end
    Hook-->>UI: Expone { categories, loading, filteredResults, isSearching, searchTerm }
```

### 1. Proxy Inverso y Desactivación de Caché
El cliente emite siempre peticiones relativas hacia `/api/*` y `/static/*`:
* **En Desarrollo (Vite — [`vite.config.ts`](vite.config.ts)):** Redirige `/api` y `/static` hacia `http://127.0.0.1:${backendPort}` (por defecto `VITE_BACKEND_PORT=8001`). El puerto local por defecto es `VITE_FRONTEND_PORT=5173` y permite hosts `.trycloudflare.com`, `localhost` y `127.0.0.1`.
* **En Producción (NGINX — [`nginx.conf.template`](nginx.conf.template)):** Redirige `/api/` hacia `http://${BACKEND_HOST}/api/` y `/static/` hacia `http://${BACKEND_HOST}/static/`. Deshabilita el cacheo (`no-store, no-cache`) para `/config/` y `/tenant/`.

### 2. Endpoints Consumidos ([`product_service.ts`](src/services/product_service.ts) y [`logger.ts`](src/services/logger.ts))
* **`GET /api/productos/agrupados`** (`fetchProductosAgrupados`): Descarga categorías con sus productos anidados para la carga inicial.
* **`GET /api/productos/filtrados?cat_id={id}`** (`fetchProductosPorCategoria`): Carga completa bajo demanda (Lazy Loading) al expandir una categoría desde `useCategoryProducts`.
* **`GET /api/productos/filtrados?search=...&cat_id=...&subc_id=...`** (`fetchProductosFiltrados`): Buscador multicriterio consumido por `useProducts` con debounce de **350 ms**.
* **`POST /api/logs/frontend`** (`logErrorToBackend`): Envía errores de red/HTTP silenciosamente al backend.

### 3. Transformación de Datos ([`product_mapper.ts`](src/mapper/product_mapper.ts))
* **Resolución de Imágenes:** Soporta las claves `rel_imagenes`, `imagenes` y `rel_imagen_url`. Respeta URLs absolutas (`http://` / `https://`, ej. Cloudflare R2 / CDN), antepone `/static/productos/` a rutas relativas y usa `/tenant/producto_no_disponible.png` como fallback.
* **Variantes con Precios Absolutos:** Lee `variantes` o `rel_variantes`, filtra variantes ocultas/inactivas (`var_activo !== false && var_visible !== false`) y normaliza `var_precio_venta` (con fallback a `var_precio`, `prod_precio_venta` o `prod_precio`).
* **Subcategorías e Iconos:** Desempaqueta `subcategorias[].subcategoria` (o `rel_subcategoria`) conservando `subc_icono` y `subc_imagen_url`.
* **Guardias de Visibilidad:** `toUIList()` descarta productos con `prod_activo === false` o `prod_visible === false`.

---

## 📐 Sistema de Tipos TypeScript (`src/types/`)

| Archivo | Contratos Principales | Responsabilidad |
| :--- | :--- | :--- |
| [`product_types.ts`](src/types/product_types.ts) | `ApiProduct`, `ProductoVariante`, `ApiCategory` | Modelos de catálogo público, reglas comerciales (`prod_solo_variantes`, `prod_disponible`, `prod_per_sin_stock`), stock y variantes vendibles. |
| [`tenant_types.ts`](src/types/tenant_types.ts) | `TenantConfig`, `ThemeColors`, `FeaturesConfig`, `BrandingConfig`, `UIVariantsConfig`, `PortfolioSectionConfig`, `PaymentMethodsConfig`, `BankAccountItem` | Esquema completo de `client_info.json` con tokens cromáticos, variantes UI, feature flags y configuración de secciones y cobros. |
| [`pedido_types.ts`](src/types/pedido_types.ts) | `PedidoItem`, `PedidoOrderRequest` | Línea de carrito con clave compuesta `item_key`, variante seleccionada y precio unitario capturado. |
| [`payment_types.ts`](src/types/payment_types.ts) | `PaymentMethodId`, `PaymentOption` | Modalidades de pago (`efectivo`, `transferencia`, `tarjeta`, `mercadopago`) y generador de notas para WhatsApp. |
| [`category_types.ts`](src/types/category_types.ts) | `SubcategoriaItem`, `CategoriaBase` | Subcategorías con icono Lucide (`subc_icono`) o SVG personalizado (`subc_imagen_url`). |
| [`common_types.ts`](src/types/common_types.ts) | `ApiImage`, `Color` | Contratos genéricos para imágenes y swatches cromáticos (`col_hex`, `col_nombre`). |
| [`auth.ts`](src/types/auth.ts) | `User`, `AuthResponse` | Contratos base de usuario y respuesta de autenticación (scaffolding). |

---

## 🛒 Gestión del Carrito y Prevención de NaN (Anti-NaN)

Implementado en [`pedido_context.tsx`](src/context/pedido_context.tsx) y [`useProducts.ts`](src/hooks/useProducts.ts):

1. **Clave Compuesta Única (`item_key`):**  
   `getPedidoItemKey(productId, variantId)` genera `${productId}_${variantId}` cuando existe variante o `${productId}_base` para productos simples, evitando colisiones entre distintas presentaciones o talles del mismo producto.
2. **Cálculo de Precios Anti-NaN:**  
   Prioriza `var_precio_venta` sobre `prod_precio_venta` y aplica validaciones `Number(...) || 0` e `isNaN(...) ? 0 : ...` en carga masiva, agregado y cálculo memoizado de `total` e `itemCount`.
3. **Persistencia Bidireccional en URL (Deep Linking):**  
   `useProducts` serializa el carrito en `?cart=prodId_varId:cantidad` (soportando también formato legado `prodId:cantidad`) y rehidrata el pedido completo al abrir enlaces compartidos.
4. **Despacho Directo a WhatsApp:**  
   `getWhatsAppUrl` construye el resumen formateado del pedido (con variantes, subtotales, entrega, medio de pago y cuentas bancarias en el checkout) y abre `https://wa.me/...` hacia `contact.whatsapp_country_code` + `contact.admin_phone`.

---

## 🎨 Diccionario de Tokens Semánticos (`vete-*`)

Los componentes deben utilizar los tokens semánticos definidos en [`tailwind.config.js`](tailwind.config.js) y respaldados por [`theme_config.ts`](src/config/theme_config.ts) e [`index.css`](src/index.css) (soportando opacidades dinámicas como `bg-vete-primary/20`):

| Token Tailwind (`tailwind.config.js`) | Variable CSS (`:root`) | Uso en Componentes |
| :--- | :--- | :--- |
| `bg-vete-primary` / `text-vete-primary` / `border-vete-primary` | `--vete-primary` | Color principal de marca (botones CTA, enlaces activos, spinners, precios). |
| `hover:bg-vete-primary-hover` | `--vete-primary-hover` | Estado hover de acciones primarias. |
| `bg-vete-secondary` / `text-vete-secondary` | `--vete-secondary` | Fondo alternado claro/secundario, badges y acentos de apoyo. |
| `bg-vete-tertiary` / `text-vete-tertiary` | `--vete-tertiary` | Canales de contacto directo (WhatsApp, llamadas). |
| `bg-vete-dark` | `--vete-dark` | Fondos estructurales oscuros (secciones alternadas, header, footer, draweres). |
| `bg-vete-surface` | `--vete-surface` | Fondo para tarjetas, modales e inputs. |
| `bg-vete-soft` / `text-vete-soft` | `--vete-soft` | Tinte suave de soporte visual y chips pasivos. |
| `bg-vete-overlay` | `--vete-overlay` | Backdrops oscuros de modales y draweres. |
| `text-vete-text-base` | `--vete-text-base` | Tipografía principal de lectura y títulos de alto contraste. |
| `text-vete-text-muted` | `--vete-text-muted` | Tipografía secundaria (subtítulos, descripciones, placeholders). |
| `border-vete-border-subtle` | `--vete-border-subtle` | Bordes suaves de tarjetas y líneas divisorias. |
| `text-vete-error` / `bg-vete-error` | `--vete-error` | Alertas, productos agotados y acciones destructivas (vaciar carrito). |

### Breakpoints y Escala Tipográfica Personalizada ([`tailwind.config.js`](tailwind.config.js))
* **Breakpoints:** `nav-breakpoint` (`1166px`), `tablet-breakpoint` (`858px`), `desktop-breakpoint` (`1008px`).
* **Tipografía (`Inter`):** `text-vete-h1` (`72px`), `text-vete-h2` (`36px`), `text-vete-h3` (`24px`), `text-vete-body` (`18px`), `text-vete-small` (`14px`).

---

## 📂 Estructura Completa del Repositorio (Navegable)

* 📁 **[clients/](../../clients/)** *(Silos de configuración y assets por cliente — [Manual Maestro](../../clients/README.md))*
  * 📁 **[veterinariabeltrameli/](../../clients/veterinariabeltrameli/)** *(Veterinaria — con backend activo)*
  * 📁 **[ecopercha/](../../clients/ecopercha/)** *(Boutique de indumentaria sustentable — configurada en Compose con `backend_ecopercha`)*
  * 📁 **[apjoyas/](../../clients/apjoyas/)** *(Joyería — Standalone)*
  * 📁 **[malandrobarber/](../../clients/malandrobarber/)** *(Barbería — Standalone)*
  * 📁 **[flordeloto/](../../clients/flordeloto/)** *(Boutique de indumentaria — Standalone)*
  * 📁 **[_template/](../../clients/_template/)** *(Plantilla base para nuevos comercios)*
    * 📁 **[assets/](../../clients/_template/assets/)** *(Logos, `hero.png`, `mision.png`, `vision.png`, `valores.png`, `nav.png`, `carrito.svg`, `producto_no_disponible.png`, `animations/`, `trabajos/`)*
    * 📄 [config.json](../../clients/_template/config.json) | 📄 [config_admin.json](../../clients/_template/config_admin.json)
    * 📄 `generator.html` | `generator.js` | `preview copy.html`
* 📁 **apps/web-client/** *(Código fuente Frontend)*
  * 📄 [dockerfile](dockerfile) *(Build multi-stage `node:22-alpine` → `nginx:stable-alpine`)*
  * 📄 [docker-compose.yml](docker-compose.yml) *(Orquestador multi-tenant en red `northcode-net`)*
  * 📄 [nginx.conf.template](nginx.conf.template) *(Plantilla NGINX con proxy dinámico `${BACKEND_HOST}` y `no-store`)*
  * 📄 [inject-seo.sh](inject-seo.sh) *(Script Bash auxiliar para reemplazar metatags Open Graph/SEO en `index.html` usando `jq` y `DOMAIN_NAME`)*
  * 📄 [.dockerignore](.dockerignore) *(Exclusiones de build Docker, incluyendo `*descarte*` y `.env*`)*
  * 📄 [.env.example](.env.example) *(Plantilla de variables `VITE_TENANT_ID`, `VITE_BACKEND_PORT`, `VITE_FRONTEND_PORT`, `VITE_API_URL`)*
  * 📄 [package.json](package.json) *(Dependencias y scripts CLI)*
  * 📄 [vite.config.ts](vite.config.ts) *(Configuración Vite, SVGR y proxy `/api` + `/static`)*
  * 📄 [tailwind.config.js](tailwind.config.js) *(Tokens semánticos `vete-*`, tipografía y breakpoints)*
  * 📄 [postcss.config.js](postcss.config.js) | 📄 [eslint.config.js](eslint.config.js)
  * 📄 [tsconfig.json](tsconfig.json) | [tsconfig.app.json](tsconfig.app.json) | [tsconfig.node.json](tsconfig.node.json)
  * 📄 [index.html](index.html) *(Punto de entrada HTML con placeholders SEO `__META_*__`, `__THEME_COLOR__`, `__OG_IMAGE__`)*
  * 📁 **[public/](public/)**
    * 📄 [CNAME](public/CNAME)
    * 📁 **[config/](public/config/)** → 📄 [client_info.json](public/config/client_info.json) *(Configuración del tenant activo en dev)*
    * 📁 **[tenant/](public/tenant/)** *(Assets sincronizados del tenant activo en dev)*
    * 📁 **[images/branding/](public/images/branding/)** (`carrito.svg`, `LogoWhtSapp.svg`)
  * 📁 **[scripts/](scripts/)**
    * 📄 [switch-tenant.js](scripts/switch-tenant.js) *(Sincronizador de cliente hacia `public/` en desarrollo local)*
  * 📁 **[docs/architecture/](docs/architecture/)**
    * 📄 [diagrama_arquitectura_fontend.md](docs/architecture/diagrama_arquitectura_fontend.md)
    * 📄 [diagrama_secuencia_fronten.md](docs/architecture/diagrama_secuencia_fronten.md)
    * 📄 [overview.md](docs/architecture/overview.md)
  * 📁 **[src/](src/)**
    * 📄 [App.tsx](src/App.tsx) *(Enrutador principal React Router DOM v7 y wrapper `/producto/:id`)*
    * 📄 [App.css](src/App.css) | 📄 [index.css](src/index.css) | 📄 [main.tsx](src/main.tsx) | 📄 [vite-env.d.ts](src/vite-env.d.ts)
    * 📁 **[assets/](src/assets/)** *(Recursos globales empaquetados: `animations/maintenance.json`, `branding/*.svg`, `producto_no_disponible.png`)*
    * 📁 **[config/](src/config/)**
      * 📄 [theme_config.ts](src/config/theme_config.ts) *(Conversión Hex → RGB e inyección de `:root`)*
      * 📄 [ui-config.ts](src/config/ui-config.ts) *(Registro `UI_REGISTRY` para variantes de ProductCard y Hero)*
    * 📁 **[context/](src/context/)**
      * 📄 [tenant_context.tsx](src/context/tenant_context.tsx) *(Carga y saneamiento de `client_info.json` vía `useConfig()`)*
      * 📄 [pedido_context.tsx](src/context/pedido_context.tsx) *(Store global del carrito Anti-NaN vía `usePedidoStore()`)*
      * 📄 [auth_context.tsx](src/context/auth_context.tsx) *(Scaffolding de autenticación, aún sin montar en `App.tsx`)*
    * 📁 **[types/](src/types/)**
      * 📄 [product_types.ts](src/types/product_types.ts) | [tenant_types.ts](src/types/tenant_types.ts) | [pedido_types.ts](src/types/pedido_types.ts) | [payment_types.ts](src/types/payment_types.ts) | [category_types.ts](src/types/category_types.ts) | [common_types.ts](src/types/common_types.ts) | [auth.ts](src/types/auth.ts)
    * 📁 **[hooks/](src/hooks/)**
      * 📄 [useProducts.ts](src/hooks/useProducts.ts) *(Fachada de catálogo, Deep Linking `?cart=`, buscador debounced y `useCategoryProducts`)*
      * 📄 [useAddressManagement.ts](src/hooks/useAddressManagement.ts) *(Gestión de direcciones guardadas en `localStorage`)*
    * 📁 **[services/](src/services/)**
      * 📄 [product_service.ts](src/services/product_service.ts) *(Cliente HTTP REST hacia `/api/productos/*`)*
      * 📄 [logger.ts](src/services/logger.ts) *(Telemetría de errores hacia `/api/logs/frontend`)*
      * 📄 [auth_service.ts](src/services/auth_service.ts) *(Servicio base de autenticación — scaffolding)*
    * 📁 **[mapper/](src/mapper/)**
      * 📄 [product_mapper.ts](src/mapper/product_mapper.ts) *(Adaptador DTO backend → `ApiProduct`)*
    * 📁 **[components/](src/components/)**
      * 📁 **[animations/](src/components/animations/)** → 📄 [AmbientScrollAnimation.tsx](src/components/animations/AmbientScrollAnimation.tsx)
      * 📁 **[ProductCard/](src/components/ProductCard/)** → 📄 [ProductCard.tsx](src/components/ProductCard/ProductCard.tsx) | [ProductCardV1.tsx](src/components/ProductCard/ProductCardV1.tsx) | [ProductCardV2.tsx](src/components/ProductCard/ProductCardV2.tsx) | [REDMI.md](src/components/ProductCard/REDMI.md)
      * 📁 **[PortfolioCard/](src/components/PortfolioCard/)** → 📄 [PortfolioCard.tsx](src/components/PortfolioCard/PortfolioCard.tsx) | [PortfolioCardV1.tsx](src/components/PortfolioCard/PortfolioCardV1.tsx) | [PortfolioCardV2.tsx](src/components/PortfolioCard/PortfolioCardV2.tsx)
      * 📁 **[studio/](src/components/studio/)** → 📄 [TenantStudioDrawer.tsx](src/components/studio/TenantStudioDrawer.tsx) *(Editor visual en vivo en `/configuracion`)*
      * 📄 [DynamicIcon.tsx](src/components/DynamicIcon.tsx) | [FloatingBottomBar.tsx](src/components/FloatingBottomBar.tsx) | [SectionDivider.tsx](src/components/SectionDivider.tsx)
      * 📄 [ServiceCard.tsx](src/components/ServiceCard.tsx) | [PlanCard.tsx](src/components/PlanCard.tsx) | [CategoryGroupCard.tsx](src/components/CategoryGroupCard.tsx) | [ConfirmationModal.tsx](src/components/ConfirmationModal.tsx)
      * 📄 [WhatsAppButtonProps.tsx](src/components/WhatsAppButtonProps.tsx) | [WhatsAppDynamicButton.tsx](src/components/WhatsAppDynamicButton.tsx)
    * 📁 **[pages/](src/pages/)**
      * 📁 **[landing/](src/pages/landing/)** ([README.md](src/pages/landing/README.md) | [LlandingPage.tsx](src/pages/landing/LlandingPage.tsx))
        * 📁 **[sessions/](src/pages/landing/sessions/)** → [HederSession.tsx](src/pages/landing/sessions/HederSession.tsx) | [HeroSession.tsx](src/pages/landing/sessions/HeroSession.tsx) ([V1](src/pages/landing/sessions/HeroSection/HeroSectionV1.tsx), [V2](src/pages/landing/sessions/HeroSection/HeroSectionV2.tsx), [V3](src/pages/landing/sessions/HeroSection/HeroSectionV3.tsx), [V4](src/pages/landing/sessions/HeroSection/HeroSectionV4.tsx)) | [ProductsSession.tsx](src/pages/landing/sessions/ProductsSession.tsx) | [ServicioSession.tsx](src/pages/landing/sessions/ServicioSession.tsx) | [PlanSession.tsx](src/pages/landing/sessions/PlanSession.tsx) | [PortfolioSession.tsx](src/pages/landing/sessions/PortfolioSession.tsx) | [MapsSession.tsx](src/pages/landing/sessions/MapsSession.tsx) | [AboutSection.tsx](src/pages/landing/sessions/AboutSection.tsx) | [FooterSession.tsx](src/pages/landing/sessions/FooterSession.tsx)
      * 📁 **[productodetalle/](src/pages/productodetalle/)** ([README.md](src/pages/productodetalle/README.md) | [ProductoDetallePage.tsx](src/pages/productodetalle/ProductoDetallePage.tsx))
        * 📁 **[sessions/](src/pages/productodetalle/sessions/)** → [DetalleHeaderSession.tsx](src/pages/productodetalle/sessions/DetalleHeaderSession.tsx) | [DetalleGallerySession.tsx](src/pages/productodetalle/sessions/DetalleGallerySession.tsx) | [DetalleInfoSession.tsx](src/pages/productodetalle/sessions/DetalleInfoSession.tsx) | [DetalleSubcategoriasSession.tsx](src/pages/productodetalle/sessions/DetalleSubcategoriasSession.tsx) | [DetalleVariantesSession.tsx](src/pages/productodetalle/sessions/DetalleVariantesSession.tsx) | [DetalleBottomBarSession.tsx](src/pages/productodetalle/sessions/DetalleBottomBarSession.tsx)
      * 📁 **[pedido/](src/pages/pedido/)** ([README.md](src/pages/pedido/README.md) | [PedidoDrawer.tsx](src/pages/pedido/PedidoDrawer.tsx) | [PedidoItemRow.tsx](src/pages/pedido/PedidoItemRow.tsx) | [PedidoFooterCollapsible.tsx](src/pages/pedido/PedidoFooterCollapsible.tsx))
      * 📁 **[maintenance/](src/pages/maintenance/)** ([MaintenancePage.tsx](src/pages/maintenance/MaintenancePage.tsx) | [MaintenancePageV1.tsx](src/pages/maintenance/MaintenancePageV1.tsx) | [MaintenancePageV2/](src/pages/maintenance/MaintenancePageV2/MaintenancePageV2.tsx))
      * 📁 **[cliete/](src/pages/cliete/)** → 📄 [register_cliente.tsx](src/pages/cliete/register_cliente.tsx) *(Scaffolding de registro)*
    * 📁 **utils/** *(Directorio reservado para utilidades compartidas)*

> ℹ️ *Nota: En el repositorio existen algunos archivos heredados prefijados con `descarte_*` que son excluidos automáticamente del empaquetado Docker mediante [`.dockerignore`](.dockerignore).*

---

## 🛠️ Guía de Operación Diaria y Comandos CLI

### 1. Instalación y Scripts Base

```bash
cd apps/web-client
npm install

# Desarrollo local con el tenant actualmente montado en public/
npm run dev

# Compilación de producción (verificación TypeScript + Vite build)
npm run build

# Auditoría estática ESLint
npm run lint

# Previsualización local del bundle compilado
npm run preview
```

### 2. Alternar entre Clientes en Desarrollo Local
El script [`switch-tenant.js`](scripts/switch-tenant.js) limpia `public/tenant/`, copia `config.json` + `assets/` del cliente elegido hacia `public/` y genera `apps/web-client/.env` únicamente con variables `VITE_*` seguras leídas desde `clients/<tenant>/.env` (con fallback a `.env.<tenant>` legacy si el cliente aún no migró):

```bash
# Sincronización universal para cualquier carpeta dentro de clients/ (sin editar package.json):
npm run tenant -- <cliente> && npm run dev

# Atajos preconfigurados en package.json (levantan Vite en http://localhost:5173):
npm run dev:veterinariabeltrameli
npm run dev:ecopercha
npm run dev:apjoyas
npm run dev:malandrobarber
npm run dev:flordeloto
npm run dev:template
```

> 💡 **Editor visual en desarrollo:** Con `npm run dev` activo, puedes abrir `http://localhost:5173/configuracion` para editar en vivo textos, paleta de colores, variantes y feature flags mediante [`TenantStudioDrawer.tsx`](src/components/studio/TenantStudioDrawer.tsx) y exportar el `config.json` resultante.

> 💡 **Backend y puertos en desarrollo:** [`vite.config.ts`](vite.config.ts) lee `VITE_BACKEND_PORT` (default `8001`) y `VITE_FRONTEND_PORT` (default `5173`) desde archivos `.env*` (ver [`.env.example`](.env.example)). Los clientes con catálogo dinámico en FastAPI deben tener su backend levantado en ese puerto; los clientes standalone no requieren backend.

### 3. Crear un Nuevo Comercio en 3 Pasos

1. **Clonar la plantilla:** Copia `clients/_template/` a `clients/<nuevo_cliente>/`.
2. **Definir Identidad y Recursos:** Reemplaza sus imágenes en `clients/<nuevo_cliente>/assets/` y configura `clients/<nuevo_cliente>/config.json` (colores, variantes, `features`, contacto, bancos).
3. **Probar localmente:**
   ```bash
   npm run tenant <nuevo_cliente>
   npm run dev
   ```

---

## 🐳 Despliegue en Producción (Docker Silo Architecture)

La imagen `vetcore-web-client:latest` se compila **una única vez** vía [`dockerfile`](dockerfile).

* **Nueva Arquitectura Modular (Raíz):** Se despliega desde la raíz con [`../../deploy.sh`](../../deploy.sh) y [`../../docker-compose.base.yml`](../../docker-compose.base.yml) (`./deploy.sh <cliente> web --build`), leyendo `FRONTEND_PORT` (convención `810X`), `DOMAIN_NAME` y `BACKEND_CONTAINER` desde `clients/<tenant>/.env`.
* **En Transición / Legacy:** Los clientes aún no migrados a `clients/<tenant>/.env` siguen conviviendo temporalmente en [`docker-compose.yml`](docker-compose.yml) sobre la red externa `northcode-net`:

| Servicio Compose | Contenedor | Puerto Host | Backend (`BACKEND_HOST`) | Silo en `clients/` |
| :--- | :--- | :--- | :--- | :--- |
| `front-valeria` | `nc-web-valeria` | `8081:80` | `backend_vet_beltramelli:8001` | `veterinariabeltrameli` |
| `front-malandrobarber` | `nc-web-malandrobarber` | `8082:80` | `127.0.0.1:80` (Standalone) | `malandrobarber` |
| `front-flordeloto` | `nc-web-flordeloto` | `8083:80` | `127.0.0.1:80` (Standalone) | `flordeloto` |
| `front-ecopercha` | `nc-web-ecopercha` | `8084:80` | `backend_ecopercha:8001` | `ecopercha` |
| `front-apjoya` | `nc-web-apjoya` | `8085:80` | `127.0.0.1:80` (Standalone) | `apjoyas` |

### Comandos de Despliegue:
```bash
# Asegurar red externa compartida (solo la primera vez)
docker network create northcode-net || true

# Levantar una instancia puntual (con build inicial o actualización de imagen):
sudo docker compose up -d --build front-valeria
sudo docker compose up -d front-ecopercha
sudo docker compose up -d front-apjoya
sudo docker compose up -d front-malandrobarber
sudo docker compose up -d front-flordeloto

# Levantar todos los tenants simultáneamente:
sudo docker compose up -d --build
```

---

## 🌐 Configuración en Nginx Proxy Manager (NPM)

Para exponer cada tenant con certificado SSL automático (Let's Encrypt):

1. **Host:** Crear un nuevo **Proxy Host**.
2. **Domain Names:** Dominio asignado al comercio (ej. `veterinaria-beltramelli.com`, `ecopercha.northcode-uy.com`, `apjoyas.northcode-uy.com`, `malandrobarber.northcode-uy.com`, `flordeloto.northcode-uy.com`).
3. **Scheme:** `http`
4. **Forward Hostname / IP:** Nombre del contenedor en Docker (`nc-web-valeria`, `nc-web-ecopercha`, `nc-web-apjoya`, `nc-web-malandrobarber`, `nc-web-flordeloto`).
5. **Forward Port:** `80`.
6. **Opciones:**
   - [x] **Block Common Exploits**
   - [x] **Websockets Support**
   - [ ] *Cache Assets: Apagado (para reflejar cambios en volúmenes inmediatamente).*
7. **Pestaña SSL:** Solicitar certificado Let's Encrypt con **Force SSL** y **HTTP/2 Support**.

---

## 📄 Licencia y Créditos
© 2026 **VetCore Platform** — Desarrollado por **[NorthCode](https://github.com/NorthCodeUY)**.  
Arquitectura de Silos Multi-tenant y Motor E-commerce de Marca Blanca.
