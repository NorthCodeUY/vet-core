<!-- README.md -->
# VetCore & NorthCode SaaS Engine

**Ecosistema Agnóstico Multi-Rubro by [NorthCode](https://northcode-uy.com/)**

> **NOTA DE EVOLUCIÓN ARQUITECTÓNICA:**  
> Aunque la plataforma nació originalmente para **Veterinaria Beltramelli**, el sistema evolucionó hacia un **Motor Agnóstico Multi-Rubro White-Label**. Permite desplegar tiendas públicas, catálogos con variantes, portales administrativos PWA y backends aislados para cualquier comercio (veterinarias, boutiques de indumentaria, joyerías, barberías, etc.) reutilizando las mismas imágenes base sin recompilar código por cliente.

---

## 🌐 Centro de Documentación del Ecosistema

| Módulo | Documentación Principal | Sub-Documentación / Recursos Clave |
| :--- | :--- | :--- |
| **Tienda Pública (Web)** | [`apps/web-client/README.md`](./apps/web-client/README.md) | [Overview Arquitectura](./apps/web-client/docs/architecture/overview.md) · [Landing](./apps/web-client/src/pages/landing/README.md) · [Detalle Producto](./apps/web-client/src/pages/productodetalle/README.md) · [Carrito / Pedidos](./apps/web-client/src/pages/pedido/README.md) |
| **Portal Administrativo** | [`apps/admin-portal/README.md`](./apps/admin-portal/README.md) | [Flujo de Pantallas](./apps/admin-portal/lib/screens/README.MD) · [Orquestador `run_admin.sh`](./apps/admin-portal/run_admin.sh) |
| **Backend Core API** | [`api-backend/README.md`](./api-backend/README.md) | [Diagrama BD (ER)](./api-backend/docs/architecture/diagrama_base_de_datos.md) · [Topología Backend](./api-backend/docs/architecture/diagrama_arquitectura_backend.md) · [CLI `run_desarrollo.py`](./api-backend/run_desarrollo.py) |
| **Aprovisionamiento Tenants** | [`clients/README.md`](./clients/README.md) | [Plantilla `_template/`](./clients/_template/) · [Esquema Web `config.json`](./clients/_template/config.json) · [Esquema Admin `config_admin.json`](./clients/_template/config_admin.json) |
| **Infraestructura y Red** | [`infrastructure/README.md`](./infrastructure/README.md) | [Diagrama de Topología](./infrastructure/diagrama_arquitectura.md) · [Túnel Temporal `esponer_entorno_tem.sh`](./esponer_entorno_tem.sh) |

* 🛒 **Instancia Demo / Revisión:** [https://veterinaria-beltramelli.com/revision](https://veterinaria-beltramelli.com/revision)
* 🏢 **NorthCode:** [https://northcode-uy.com/](https://northcode-uy.com/)

---

## 🚀 Capacidades Implementadas y Roadmap

### Implementado en Producción
- **Tienda Pública Zero-Rebuild ([`apps/web-client`](./apps/web-client/README.md)):** React 19 + Vite 8 + TypeScript 5.9 + Tailwind CSS v3.4 con inyección cromática RGB en runtime, variantes de Hero (`v1`–`v4`), `ProductCard` (`v1`–`v2`), `PortfolioCard`, vista detalle en `/producto/:id`, Deep Linking de carrito (`?cart=...`), cierre por WhatsApp y estudio en vivo `/configuracion`.
- **Portal Administrativo Multiplataforma ([`apps/admin-portal`](./apps/admin-portal/README.md)):** Flutter (Web PWA, Linux Desktop y Mobile) con Material 3 dinámico, login OAuth2/JWT, gestión de catálogo, variantes (SKUs/colores), categorías/subcategorías, captura de cámara y recorte 1:1, subida a Cloudflare R2, códigos QR, vista previa fiel de vitrina y asistente de redacción con IA.
- **API Backend Multi-Tenant ([`api-backend`](./api-backend/README.md)):** FastAPI + SQLAlchemy 2.0 + Pydantic v2 + PostgreSQL 15 con pool LIFO, seguridad Bcrypt/JWT/RBAC, Storage S3 en Cloudflare R2, generación de QR en memoria y endpoints de asistente IA con Google Gemini.
- **Aislamiento por Silos ([`clients/`](./clients/README.md)):** Cada cliente cuenta con su propia carpeta de configuración/assets, contenedor web, contenedor admin, contenedor API y base PostgreSQL independiente.

### Roadmap / Módulos en Evolución
- **Módulos de Backend por Activar:** Endpoints de monitoreo de pedidos ([`pedido_route.py`](./api-backend/app/router/pedido_route.py)) y escaneo de cajas de depósito ([`caja_router.py`](./api-backend/app/router/caja_router.py), tab *Cajas y Depósito* en [`DashboardHandler`](./apps/admin-portal/lib/screens/dashboard_handler.dart#L39-L48)).
- **Verticales Especializadas:** Historia clínica digital veterinaria, módulos agro/producción (DICOSE, DILAVE/SNIG) y extensión polimórfica automotriz ([`diagram_modalidadFutura_Auto.md`](./api-backend/docs/architecture/diagram_modalidadFutura_Auto.md)).

---

## 🛠 Stack Tecnológico

* **Frontend Web:** React 19 · Vite 8 · TypeScript 5.9 · Tailwind CSS v3.4 · React Router DOM v7 · Lottie · Lucide
* **Portal Admin:** Flutter (Dart 3) · Material 3 · Dio · `flutter_secure_storage` · `qr_flutter` · `camera` / `crop_your_image`
* **Backend API:** Python 3.12 · FastAPI · SQLAlchemy 2.0 · Pydantic v2 · Bcrypt / PyJOSE · Boto3 (Cloudflare R2) · Gemini REST
* **Infraestructura:** PostgreSQL 15 · Docker & Compose · NGINX Alpine · Cloudflare Tunnel (`cloudflared`) · Nginx Proxy Manager

---

## 📦 Estructura General del Proyecto

```text
vet-core/
├── README.md                          # Documentación general del ecosistema (este archivo)
├── docker-compose.base.yml            # Plantilla modular Multi-Tenant (profiles: fullstack vs standalone)
├── docker-compose.db.yml              # Base de datos PostgreSQL 15 centralizada (vet_db_bel)
├── deploy.sh                          # CLI de despliegue aislado por cliente (-p nc-<tenant>)
├── docker-compose.yml                 # [Legacy] Include Compose raíz anterior
├── esponer_entorno_tem.sh             # Script para túneles temporales HTTPS con cloudflared
├── run.sh                             # Lanzador rápido local de Uvicorn
├── apps/
│   ├── web-client/                    # Tienda Pública React 19 (ver apps/web-client/README.md)
│   └── admin-portal/                  # Portal Administrativo Flutter (ver apps/admin-portal/README.md)
├── api-backend/                       # Backend FastAPI + SQLAlchemy 2 (ver api-backend/README.md)
├── clients/                           # Silos de configuración por tenant (ver clients/README.md)
│   ├── _template/                     # Plantilla base (.env, config.json, config_admin.json, assets)
│   ├── ecopercha/                     # Cliente EcoPercha (migrado a .env unificado + manifest/pwa_icons)
│   ├── veterinariabeltrameli/         # Cliente Veterinaria Beltramelli
│   ├── apjoyas/                       # Cliente AP Joyas
│   ├── cebolla-club/                  # Cliente Cebolla Club
│   ├── malandrobarber/                # Cliente Malandro Barber (Web Standalone)
│   └── flordeloto/                    # Cliente Flor de Loto (Web Standalone / Backend)
└── infrastructure/                    # Guías de red, R2, PostgreSQL y Cloudflare Tunnels
```

**Accesos rápidos a archivos clave:**
[`docker-compose.base.yml`](./docker-compose.base.yml) ·
[`docker-compose.db.yml`](./docker-compose.db.yml) ·
[`deploy.sh`](./deploy.sh) ·
[`esponer_entorno_tem.sh`](./esponer_entorno_tem.sh) ·
[`clients/README.md`](./clients/README.md)

---

## 🏗️ Arquitectura de Despliegue Multi-Tenant (`northcode-net`)

Todos los servicios productivos se comunican internamente sobre la red Docker externa `northcode-net`, manteniendo PostgreSQL centralizado con bases aisladas por comercio y volúmenes `:ro` para cada frontend:

```mermaid
flowchart TD
    Edge["🛡️ Cloudflare Tunnel / Nginx Proxy Manager (HTTPS)"]

    subgraph Net["🐳 Red Docker: northcode-net"]
        subgraph WebSilos["🌐 Tiendas Públicas (vetcore-web-client)"]
            FE_VAL["nc-web-valeria (:8081)"]
            FE_ECO["nc-web-ecopercha (:8084)"]
            FE_APJ["nc-web-apjoya (:8085)"]
            FE_BAR["nc-web-malandrobarber (:8082, Standalone)"]
            FE_FLO["nc-web-flordeloto (:8083, Standalone)"]
        end

        subgraph AdminSilos["📱 Portales Admin Flutter (NGINX)"]
            AD_VAL["nc-admin-valeria (:8090)"]
            AD_ECO["nc-admin-ecopercha (:8091)"]
            AD_APJ["nc-admin-apjoyas (:8093)"]
        end

        subgraph ApiSilos["⚙️ Backends FastAPI"]
            BE_VAL["backend_vet_beltramelli (:8001)"]
            BE_ECO["backend_ecopercha (:8001)"]
            BE_APJ["backend_apjoya (:8001)"]
            BE_FLO["backend_vestimenta_flordeloto"]
        end

        subgraph DBGroup["🐘 PostgreSQL 15 (vet_db_bel)"]
            PG[("Bases Aisladas por Tenant")]
        end
    end

    R2[("☁️ Cloudflare R2 (Media CDN)")]
    ClientsDir["📁 clients/<tenant>/ (config.json, config_admin.json, assets/)"]

    Edge --> WebSilos
    Edge --> AdminSilos

    ClientsDir -.->|"Volúmenes :ro"| WebSilos
    ClientsDir -.->|"Volúmenes :ro"| AdminSilos

    FE_VAL -->|"Proxy /api/"| BE_VAL
    FE_ECO -->|"Proxy /api/"| BE_ECO
    AD_VAL -->|"Proxy /api/"| BE_VAL
    AD_ECO -->|"Proxy /api/"| BE_ECO
    AD_APJ -->|"Proxy /api/"| BE_APJ

    ApiSilos --> PG
    ApiSilos -.->|"S3 / Boto3"| R2
```

### Orquestación Modular Nueva vs. Legacy (En Transición)
* **Nueva Arquitectura Modular (Raíz):**
  * [`docker-compose.base.yml`](./docker-compose.base.yml): Orquestador único por perfiles (`COMPOSE_PROFILES=fullstack` para Web + Backend + Admin, o vacío para Standalone solo Web) reutilizando las imágenes `vetcore-api:latest`, `vetcore-web-client:latest` y `vetcore-admin-portal:latest`, leyendo configuración y secretos desde `clients/<tenant>/.env`.
  * [`docker-compose.db.yml`](./docker-compose.db.yml): Levanta la base PostgreSQL 15 centralizada (`vet_db_bel`) en `northcode-net` con volumen externo `api-backend_postgres_data_vet_bel`.
  * [`deploy.sh`](./deploy.sh): CLI de despliegue aislado por tenant (`-p nc-<tenant>`):
    ```bash
    ./deploy.sh <cliente>                       # Levanta todo el cliente (sin recompilar)
    ./deploy.sh <cliente> --build               # Recompila y levanta todo el cliente
    ./deploy.sh <cliente> web --build           # Recompila y levanta SOLO 'web'
    ./deploy.sh <cliente> admin backend --build # Recompila y levanta SOLO 'admin' y 'backend'
    ./deploy.sh <cliente> --dry-run             # Valida configuración sin aplicar cambios
    ```
  * **Convención de puertos correlativos (+100):** Tienda Web en `810X` (`FRONTEND_PORT`) y Portal Admin en `820X` (`ADMIN_PORT`).
* **En Transición / Legacy (por módulo):** Los clientes que aún no migraron su `.env` a `clients/<tenant>/.env` (como `veterinariabeltrameli`, `apjoyas`, `flordeloto`, `malandrobarber`) siguen conviviendo temporalmente con los `docker-compose.yml` individuales en [`api-backend/docker-compose.yml`](./api-backend/docker-compose.yml), [`apps/web-client/docker-compose.yml`](./apps/web-client/docker-compose.yml) y [`apps/admin-portal/docker-compose.yml`](./apps/admin-portal/docker-compose.yml).

---

## 💻 Inicio Rápido en Desarrollo Local

1. **Backend FastAPI ([`api-backend/run_desarrollo.py`](./api-backend/run_desarrollo.py)):**
   Lee `clients/<tenant>/.env` (con fallback a `.env.<tenant>` legacy) y fuerza `DB_HOST=localhost`, `IS_DOCKER=false`, `ENV_MODE=development` en memoria:
   ```bash
   cd api-backend
   python run_desarrollo.py ecopercha   # o: veterinaria | flordeloto | apjoyas
   ```
2. **Tienda Web React ([`apps/web-client/package.json`](./apps/web-client/package.json)):**
   [`switch-tenant.js`](./apps/web-client/scripts/switch-tenant.js) sincroniza `config.json`, `assets/` y genera `apps/web-client/.env` solo con variables `VITE_*` seguras:
   ```bash
   cd apps/web-client
   npm run tenant -- <cliente> && npm run dev
   ```
3. **Portal Admin Flutter ([`apps/admin-portal/run_admin.sh`](./apps/admin-portal/run_admin.sh)):**
   Lee `APP_PORT` desde `clients/<tenant>/.env` (con fallback legacy), sincroniza `config_admin.json`, `logo.png`, favicon e íconos PWA:
   ```bash
   cd apps/admin-portal
   ./run_admin.sh ecopercha linux       # o: ./run_admin.sh <cliente> web-server --release [URL_TUNEL]
   ```
4. **Exponer entorno local por HTTPS temporal ([`esponer_entorno_tem.sh`](./esponer_entorno_tem.sh)):**
   ```bash
   ./esponer_entorno_tem.sh [PUERTO_ADMIN]
   ```

---

## 📈 Filosofía de Desarrollo y Licencia

En **NorthCode**, apostamos por la **Arquitectura Agnóstica** y el **Aislamiento por Silos (Zero-Rebuild)**: un único código base mantenible, extensible y desacoplado de la identidad de cada comercio.

© 2026 **VetCore Platform** — Desarrollado por **[NorthCode](https://northcode-uy.com/)** — Artigas / Salto, Uruguay.
