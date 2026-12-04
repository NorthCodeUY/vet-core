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
| **Backend Core API** | [`api-backend/README.md`](./api-backend/README.md) | [Diagrama BD (ER)](./api-backend/docs/architecture/diagrama_base_de_datos.md) · [Topología Backend](./api-backend/docs/architecture/diagrama_arquitectura_backend.md) · [CLI `run_desarollo.py`](./api-backend/run_desarollo.py) |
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
├── docker-compose.yml                 # Include Compose raíz (backend + web-client)
├── esponer_entorno_tem.sh             # Script para túneles temporales HTTPS con cloudflared
├── run.sh                             # Lanzador rápido local de Uvicorn
├── apps/
│   ├── web-client/                    # Tienda Pública React 19 (ver apps/web-client/README.md)
│   └── admin-portal/                  # Portal Administrativo Flutter (ver apps/admin-portal/README.md)
├── api-backend/                       # Backend FastAPI + SQLAlchemy 2 (ver api-backend/README.md)
├── clients/                           # Silos de configuración por tenant (ver clients/README.md)
│   ├── _template/                     # Plantilla base (config.json, config_admin.json, assets)
│   ├── veterinariabeltrameli/         # Cliente Veterinaria Beltramelli
│   ├── ecopercha/                     # Cliente EcoPercha (incluye manifest.json y pwa_icons)
│   ├── apjoyas/                       # Cliente AP Joyas
│   ├── malandrobarber/                # Cliente Malandro Barber (Web Standalone)
│   └── flordeloto/                    # Cliente Flor de Loto (Web Standalone / Backend)
└── infrastructure/                    # Guías de red, R2, PostgreSQL y Cloudflare Tunnels
```

**Accesos rápidos a archivos clave:**
[`docker-compose.yml`](./docker-compose.yml) ·
[`apps/web-client/docker-compose.yml`](./apps/web-client/docker-compose.yml) ·
[`apps/admin-portal/docker-compose.yml`](./apps/admin-portal/docker-compose.yml) ·
[`api-backend/docker-compose.yml`](./api-backend/docker-compose.yml) ·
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

### Orquestadores Reales por Módulo
* **Raíz ([`docker-compose.yml`](./docker-compose.yml)):** Incluye [`api-backend/docker-compose.yml`](./api-backend/docker-compose.yml) y [`apps/web-client/docker-compose.yml`](./apps/web-client/docker-compose.yml).
* **Backend ([`api-backend/docker-compose.yml`](./api-backend/docker-compose.yml)):** Levanta `db-vet_bel` (`postgres:15`) junto a `backend-veterinaria`, `backend-flordeloto`, `backend-ecopercha` y `backend-apjoya`.
* **Web Client ([`apps/web-client/docker-compose.yml`](./apps/web-client/docker-compose.yml)):** Levanta `front-valeria` (`8081`), `front-malandrobarber` (`8082`), `front-flordeloto` (`8083`), `front-ecopercha` (`8084`) y `front-apjoya` (`8085`).
* **Admin Portal ([`apps/admin-portal/docker-compose.yml`](./apps/admin-portal/docker-compose.yml)):** Levanta `admin-valeria` (`8090`), `admin-ecopercha` (`8091`) y `admin-apjoyas` (`8093`).

---

## 💻 Inicio Rápido en Desarrollo Local

1. **Backend FastAPI ([`api-backend/run_desarollo.py`](./api-backend/run_desarollo.py)):**
   ```bash
   cd api-backend
   python run_desarollo.py veterinaria   # veterinaria | flordeloto | ecopercha | apjoyas
   ```
2. **Tienda Web React ([`apps/web-client/package.json`](./apps/web-client/package.json)):**
   ```bash
   cd apps/web-client
   npm run dev:veterinariabeltrameli    # o: npm run tenant <cliente> && npm run dev
   ```
3. **Portal Admin Flutter ([`apps/admin-portal/run_admin.sh`](./apps/admin-portal/run_admin.sh)):**
   ```bash
   cd apps/admin-portal
   ./run_admin.sh veterinaria linux       # o: ./run_admin.sh <cliente> web-server --release
   ```
4. **Exponer entorno local por HTTPS temporal ([`esponer_entorno_tem.sh`](./esponer_entorno_tem.sh)):**
   ```bash
   ./esponer_entorno_tem.sh
   ```

---

## 📈 Filosofía de Desarrollo y Licencia

En **NorthCode**, apostamos por la **Arquitectura Agnóstica** y el **Aislamiento por Silos (Zero-Rebuild)**: un único código base mantenible, extensible y desacoplado de la identidad de cada comercio.

© 2026 **VetCore Platform** — Desarrollado por **[NorthCode](https://northcode-uy.com/)** — Artigas / Salto, Uruguay.
