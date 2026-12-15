<!-- clients/README.md -->

# 📘 Manual Maestro: Aprovisionamiento y Despliegue Multi-Tenant (VetCore SaaS)

Este documento es la **guía operativa única y centralizada** para dar de alta, configurar y desplegar un nuevo comercio (*tenant*) en todo el ecosistema **VetCore**:
- **Tienda Pública (Frontend Web):** React 19 + Vite 8 ([`apps/web-client`](../apps/web-client/README.md))
- **Portal Administrativo:** Flutter Web / PWA ([`apps/admin-portal`](../apps/admin-portal/README.md))
- **API Backend:** FastAPI + SQLAlchemy 2.0 ([`api-backend`](../api-backend/README.md))
- **Base de Datos Aislada:** PostgreSQL 15 (`vet_db_bel`)
- **Almacenamiento CDN:** Cloudflare R2 (`S3 Compatible`)
- **Publicación HTTPS:** Cloudflare Tunnel + Nginx Proxy Manager ([`infrastructure`](../infrastructure/README.md))

---

## 📍 Mapa de Navegación y Enlaces Directos

| Componente | Archivo / Documentación | Descripción |
| :--- | :--- | :--- |
| **Visión General** | [`../README.md`](../README.md) | Documentación raíz del ecosistema VetCore |
| **Doc. Frontend Web** | [`../apps/web-client/README.md`](../apps/web-client/README.md) | Arquitectura Zero-Rebuild, tokens Tailwind y scripts |
| **Doc. Portal Admin** | [`../apps/admin-portal/README.md`](../apps/admin-portal/README.md) | Arquitectura Screen+Handler, PWA, QR y asistente IA |
| **Doc. Backend API** | [`../api-backend/README.md`](../api-backend/README.md) | Endpoints FastAPI, RBAC, R2 y PostgreSQL |
| **Doc. Infraestructura** | [`../infrastructure/README.md`](../infrastructure/README.md) | Red `northcode-net`, PostgreSQL, R2 y túneles |
| **Scripts Web** | [`../apps/web-client/package.json`](../apps/web-client/package.json) | Scripts de sincronización y ejecución local |
| **Orquestador Web** | [`../apps/web-client/docker-compose.yml`](../apps/web-client/docker-compose.yml) | Contenedores NGINX de React (`8081`–`8085`) |
| **Script Admin Portal** | [`../apps/admin-portal/run_admin.sh`](../apps/admin-portal/run_admin.sh) | Sincronización de assets, favicon, PWA y testeo local |
| **Orquestador Admin** | [`../apps/admin-portal/docker-compose.yml`](../apps/admin-portal/docker-compose.yml) | Contenedores NGINX de Flutter Web (`8090`, `8091`, `8093`) |
| **Plantilla Entorno Backend** | [`../api-backend/.env.example`](../api-backend/.env.example) | Base de variables `.env.<cliente>` para FastAPI |
| **Orquestador Backend** | [`../api-backend/docker-compose.yml`](../api-backend/docker-compose.yml) | Declaración de APIs FastAPI y PostgreSQL `vet_db_bel` |
| **Cloudflare R2 Overview** | [Dashboard R2](https://dash.cloudflare.com/c8cfb64e678b9d08f0fbb247f3d609a9/r2/overview) | Buckets, dominios CDN y tokens S3 por cliente |
| **Cloudflare Zero Trust** | [Túneles `cloudflared`](https://one.dash.cloudflare.com/) | Gestión de rutas y Public Hostnames HTTPS |

---

## 🏢 Silos Activos en `clients/`

| Slug / Carpeta | Config Tienda Web | Config Admin Portal | Perfil Actual |
| :--- | :--- | :--- | :--- |
| [`veterinariabeltrameli/`](./veterinariabeltrameli/) | [`config.json`](./veterinariabeltrameli/config.json) | [`config_admin.json`](./veterinariabeltrameli/config_admin.json) | Veterinaria con backend (`backend_vet_beltramelli`) |
| [`ecopercha/`](./ecopercha/) | [`config.json`](./ecopercha/config.json) | [`config_admin.json`](./ecopercha/config_admin.json) | Boutique sustentable con backend y PWA (`manifest.json` + `pwa_icons/`) |
| [`apjoyas/`](./apjoyas/) | [`config.json`](./apjoyas/config.json) | [`config_admin.json`](./apjoyas/config_admin.json) | Joyería (Web standalone + Admin con backend) |
| [`malandrobarber/`](./malandrobarber/) | [`config.json`](./malandrobarber/config.json) | — | Barbería (Web standalone) |
| [`flordeloto/`](./flordeloto/) | [`config.json`](./flordeloto/config.json) | — | Boutique de indumentaria (Web standalone + backend opcional) |
| [`_template/`](./_template/) | [`config.json`](./_template/config.json) | [`config_admin.json`](./_template/config_admin.json) | Plantilla maestra para clonar nuevos clientes |

---

## ⚡ 1. Regla de Oro: Slug Único (`<cliente>`)

Elige un único identificador corto en minúsculas, sin espacios ni caracteres especiales (ej: `veterinaria`, `ecopercha`, `apjoyas`, `flordeloto`) y úsalo de forma consistente en todo el stack:

- **Directorio de configuración:** `clients/<cliente>/`
- **Archivo de entorno Backend:** `api-backend/.env.<cliente>`
- **Archivo de entorno Web (solo dev local):** `apps/web-client/.env.<cliente>`  
  > ℹ️ *Nota:* En desarrollo local, [`vite.config.ts`](../apps/web-client/vite.config.ts) lee `VITE_BACKEND_PORT` y `VITE_FRONTEND_PORT` desde `.env` (ver [`.env.example`](../apps/web-client/.env.example)) para proxear `/api` y `/static` al backend correspondiente. En producción Docker, la imagen de `web-client` es **Zero-Rebuild** (excluye `.env*` en [`.dockerignore`](../apps/web-client/.dockerignore)) y NGINX resuelve el backend mediante `BACKEND_HOST` en [`apps/web-client/docker-compose.yml`](../apps/web-client/docker-compose.yml).
- **Base de datos física:** `<cliente>_db`
- **Bucket R2:** `<cliente>` (o `vetcore-media-<cliente>`, debe coincidir exacto con `R2_BUCKET_NAME`)
- **Subdominio CDN en R2:** `media-<cliente>.northcode-uy.com`
- **Contenedores Docker:** `nc-web-<cliente>`, `backend_<cliente>`, `nc-admin-<cliente>`

---

## 🛠️ 2. Requisitos Previos del Sistema

1. **Red Docker Compartida:**
   ```bash
   docker network create northcode-net || true
   ```
2. **Motor PostgreSQL Activo:**
   El contenedor principal `vet_db_bel` debe estar en ejecución dentro de `northcode-net`.
3. **Herramientas del Host (íconos PWA, favicon y JSON):**
   ```bash
   sudo apt update && sudo apt install -y python3-pil jq
   ```
4. **Permisos Globales de Lectura:**
   Los archivos montados en Docker deben ser legibles por el worker de NGINX (evita `HTTP 403 Forbidden`):
   ```bash
   chmod -R 755 clients/<cliente>
   ```

---

## 📂 3. Estructura de Archivos del Cliente (`clients/<cliente>/`)

Desde la raíz del repositorio (`vet-core/`), duplica la plantilla maestra [`_template/`](./_template/):

```bash
cp -r clients/_template clients/<cliente>
chmod -R 755 clients/<cliente>
```

Estructura esperada dentro del silo del cliente:

```text
clients/<cliente>/
├── config.json                    # Configuración Tienda Pública (React 19)
├── config_admin.json              # Configuración Portal Administrativo (Flutter Web)
├── manifest.json                  # (Opcional) Manifest PWA para sobrescribir en Docker
├── pwa_icons/                     # (Opcional) Íconos PWA (Icon-192, Icon-512, maskable)
└── assets/
    ├── logo.png / logo.svg        # Logotipo principal transparente (barras y favicon navegador)
    ├── ConFondoBlanco.png         # (Opcional) Logo con fondo sólido para ícono PWA en celular
    ├── hero.png                   # Banner o portada principal
    ├── mision.png / vision.png / valores.png
    ├── nav.png                    # Textura/ícono de cabecera en drawers
    ├── carrito.svg                # Ícono de carrito
    ├── animations/                # Animaciones Lottie JSON (ej: hero_animation.json)
    └── producto_no_disponible.png # Fallback para productos sin fotografía
```

---

## 🌐 4. Configuración de la Tienda Pública (`apps/web-client`)

La imagen Docker de React 19 es **inmutable y agnóstica (Zero-Rebuild)**. La personalización se inyecta en runtime montando `config.json` y `assets/`.

### 4.1. Edición de `clients/<cliente>/config.json`
- Define la paleta de colores en hexadecimal (`theme.primary`, `theme.secondary`, etc.).
- Configura los *feature flags* (`has_cart`, `has_products`, `has_services`, `has_portfolio`, `has_locations`, `is_maintenance`). Si el comercio es una vitrina sin backend, apaga `has_products` y `has_cart` para evitar peticiones HTTP innecesarias.

### 4.2. Registro en `package.json` para Desarrollo Local
Agrega el script en [`apps/web-client/package.json`](../apps/web-client/package.json):
```json
"scripts": {
  "dev:<cliente>": "node scripts/switch-tenant.js <cliente> && vite --host 0.0.0.0"
}
```
*(También puedes ejecutar `npm run tenant <cliente> && npm run dev` directamente sin editar `package.json`).*

### 4.3. Despliegue del Contenedor Web en Docker
En [`apps/web-client/docker-compose.yml`](../apps/web-client/docker-compose.yml), añade el servicio:

```yaml
  front-<cliente>:
    <<: *frontend-build
    container_name: nc-web-<cliente>
    restart: unless-stopped
    ports:
      - "808X:80"                  # Puerto libre en host (ej. 8081..8085)
    environment:
      - BACKEND_HOST=backend_<cliente>:8001   # O 127.0.0.1:80 si es Standalone
      - DOMAIN_NAME=<cliente>.northcode-uy.com
    volumes:
      - ../../clients/<cliente>/config.json:/usr/share/nginx/html/config/client_info.json:ro
      - ../../clients/<cliente>/assets:/usr/share/nginx/html/tenant:ro
    networks:
      - northcode-net
```

---

## 📱 5. Configuración del Portal Administrativo (`apps/admin-portal`)

Todos los portales administrativos comparten **una única imagen compilada** de Flutter Web, diferenciándose únicamente por variables de entorno y volúmenes `:ro`.

### 5.1. Registro del Cliente en [`apps/admin-portal/run_admin.sh`](../apps/admin-portal/run_admin.sh)
- **Caso A — Resolución automática (sin editar el script):** Si la carpeta se llama `clients/<cliente>/` y el archivo de entorno es `api-backend/.env.<cliente>`, el bloque por defecto (`*)`) de `run_admin.sh` ya los vincula automáticamente.
- **Caso B — Alias personalizados:** Si quieres invocar el script con alias cortos o variantes (ej. `valeria` → `veterinariabeltrameli`, o `apjoya` → `apjoyas`), agrégalos en la **Sección 1** (`case $TENANT in`) de [`apps/admin-portal/run_admin.sh`](../apps/admin-portal/run_admin.sh#L24-L46):

```bash
  "alias1" | "<cliente>")
    TENANT_FOLDER="<nombre_carpeta_en_clients>"
    ENV_FILE="../../api-backend/.env.<sufijo_del_env>"
    ;;
```

### 5.2. Sincronización de Assets, Favicon, PWA y Pruebas Locales
Al ejecutar [`run_admin.sh`](../apps/admin-portal/run_admin.sh), el script sanitiza JSONC → JSON estricto, genera `web/favicon.png` (usando `logo.png`), genera los íconos PWA (`web/icons/Icon-*.png`) con **cuadrito blanco sólido** (priorizando `app_icon.png` → `ConFondoBlanco.png` → `logo.png`) y actualiza `web/manifest.json`:

```bash
cd apps/admin-portal

# 1. Validar JSON, sincronizar logo y regenerar favicon + íconos PWA
bash run_admin.sh <cliente> --sync-only

# 2. Probar en PC local (modo debug con Hot Reload)
bash run_admin.sh <cliente> web-server

# 3. Probar desde celular, LAN o WireGuard (desactiva WebSocket DWDS)
bash run_admin.sh <cliente> web-server --release
```

### 5.3. Despliegue en Docker ([`apps/admin-portal/docker-compose.yml`](../apps/admin-portal/docker-compose.yml))
> ⚠️ **Nota importante:** Para montaje directo en Docker, asegúrate de que `config_admin.json` sea **JSON estricto sin comentarios `//`**, y verifica que el nombre del Dockerfile coincida con [`apps/admin-portal/dockerfile`](../apps/admin-portal/dockerfile) (minúscula en disco).

```yaml
  admin-<cliente>:
    build:
      dockerfile: dockerfile
    container_name: nc-admin-<cliente>
    restart: unless-stopped
    networks:
      - northcode-net
    ports:
      - "809X:80"                  # Puerto libre único (ej. 8090, 8091, 8093)
    environment:
      - BACKEND_HOST=backend_<cliente>:8001
    volumes:
      - ../../clients/<cliente>/config_admin.json:/usr/share/nginx/html/assets/tenant/config.json:ro
      - ../../clients/<cliente>/assets/logo.png:/usr/share/nginx/html/assets/tenant/logo.png:ro
      # Opcional para PWA personalizada en producción:
      - ../../clients/<cliente>/manifest.json:/usr/share/nginx/html/manifest.json:ro
      - ../../clients/<cliente>/pwa_icons:/usr/share/nginx/html/icons:ro
```

Levantar el silo:
```bash
cd apps/admin-portal
sudo docker compose up -d --build admin-<cliente>
```

---

## ⚙️ 6. Configuración del Backend FastAPI (`api-backend`)

*(Omitir este paso si el comercio es una web standalone sin catálogo dinámico ni Portal Admin).*

### 6.1. Crear archivo de entorno `.env.<cliente>`
```bash
cd api-backend
cp .env.example .env.<cliente>
```

Configura los valores clave (ver plantilla [`api-backend/.env.example`](../api-backend/.env.example)):
- `TENANT_ID=<cliente>`
- `TENANT_TYPE=RETAIL` *(o `VET` / `SERVICES`)* y `ENABLE_AGENDA=false` *(o `true`)*
- `APP_PORT=8001` *(puerto interno de Uvicorn; si corres varios backends locales sin Docker en paralelo, usa `8002`, `8003`, etc.)*
- `STOREFRONT_URL=https://<cliente>.northcode-uy.com` *(usada por [`qr_generator.py`](../api-backend/app/services/qr_generator.py) para generar códigos QR de carrito)*
- `DB_NAME=<cliente>_db` y `DB_HOST=vet_db_bel`
- `ALLOWED_ORIGINS=http://localhost:5173,http://localhost:5050,http://localhost:8090,https://<cliente>.northcode-uy.com,https://admin-<cliente>.northcode-uy.com`
- `R2_BUCKET_NAME=<nombre_exacto_del_bucket>`
- `R2_ENDPOINT_URL=https://<ACCOUNT_ID>.r2.cloudflarestorage.com` *(sin `/<bucket>` al final)*
- `R2_PUBLIC_URL=https://media-<cliente>.northcode-uy.com`
- *(Opcional Asistente IA)*: `AI_ASSISTANT_ENABLED=true`, `AI_PROVIDER=gemini`, `AI_MODEL=gemini-3.5-flash-lite`, `AI_API_KEY=...`

---

### ☁️ Obtención de Credenciales de Cloudflare R2 (`R2_ACCESS_KEY_ID` y `R2_SECRET_ACCESS_KEY`)

El servicio [`storage_service.py`](../api-backend/app/services/storage_service.py) se conecta a Cloudflare R2 usando el protocolo **S3 compatible** (`boto3`), por lo que necesita un par de claves S3 (**Access Key ID** y **Secret Access Key**), **no** el token Bearer de la API REST de Cloudflare.

#### Paso 1: Obtener `R2_ACCOUNT_ID` y `R2_ENDPOINT_URL`
1. Ingresa al panel de R2 en Cloudflare: [R2 Overview](https://dash.cloudflare.com/c8cfb64e678b9d08f0fbb247f3d609a9/r2/overview).
2. En la barra lateral derecha (**Account Details**):
   * Copia **Account ID** ➔ `R2_ACCOUNT_ID`
   * La URL S3 base (`https://<ACCOUNT_ID>.r2.cloudflarestorage.com`) ➔ `R2_ENDPOINT_URL`

#### Paso 2: Generar `R2_ACCESS_KEY_ID` y `R2_SECRET_ACCESS_KEY`
1. En la misma pantalla derecha (**Account Details**), haz clic en **Manage R2 API Tokens** (o en el menú **API ➔ Manage R2 API Tokens**).
2. Pulsa **Create API token** (puedes usar **Create Account API Token** para que no dependa de un usuario individual).
3. Completa el formulario:
   * **Token name:** `vetcore-backend-<cliente>` (ej. `vetcore-backend-veterinaria`).
   * **Permissions:** **`Object Read & Write`** *(obligatorio para permitir subidas desde el Portal Admin; con solo Read fallará con `403 AccessDenied`)*.
   * **Specify bucket(s):** **Apply to specific buckets only** ➔ selecciona el bucket dedicado del cliente.
   * **TTL:** `Forever` (o período según política de rotación).
4. Confirma en **Create API Token**.
5. En la pantalla final (**Use the following credentials for S3 clients**), copia inmediatamente los dos valores S3:
   * **Access Key ID** ➔ `R2_ACCESS_KEY_ID`
   * **Secret Access Key** ➔ `R2_SECRET_ACCESS_KEY`

> ⚠️ **Importante:** `R2_SECRET_ACCESS_KEY` se muestra **una única vez** al crear el token. Ignora el campo *Token value* superior (es solo para Cloudflare REST API, no para S3/`boto3`).

#### Paso 3: Obtener `R2_BUCKET_NAME` y `R2_PUBLIC_URL`
1. Entra al bucket en Cloudflare R2 ➔ pestaña **Settings**.
2. **`R2_BUCKET_NAME`:** nombre exacto del bucket (ej. `vetcore-media`).
3. **`R2_PUBLIC_URL`:** en la sección **Public Access ➔ Custom Domains**, vincula `media-<cliente>.northcode-uy.com` y copia la URL con `https://` y **sin barra final**:
   ```dotenv
   R2_PUBLIC_URL=https://media-<cliente>.northcode-uy.com
   ```

#### Resumen de mapeo en `.env.<cliente>` (ver [`.env.example`](../api-backend/.env.example))

| Variable `.env` | Origen en Cloudflare Dashboard | Ejemplo |
| :--- | :--- | :--- |
| `R2_ACCOUNT_ID` | R2 Overview ➔ Account Details ➔ *Account ID* | `c8cfb64e678b9d...` |
| `R2_ENDPOINT_URL` | `https://<R2_ACCOUNT_ID>.r2.cloudflarestorage.com` | `https://c8cfb6...r2.cloudflarestorage.com` |
| `R2_ACCESS_KEY_ID` | Manage R2 API Tokens ➔ *Access Key ID* (S3) | `f7ecaf256685f1...` |
| `R2_SECRET_ACCESS_KEY` | Manage R2 API Tokens ➔ *Secret Access Key* (S3, única vista) | `164d902dbf65c7...` |
| `R2_BUCKET_NAME` | Nombre exacto del bucket R2 | `vetcore-media` |
| `R2_PUBLIC_URL` | Bucket ➔ Settings ➔ Custom Domain (con `https://`) | `https://media.veterinaria-beltramelli.com` |

#### 🔐 `SECRET_KEY` en Arquitectura Multi-Silo (Múltiples Contenedores Backend)

Aunque todos los contenedores (`backend_vet_beltramelli`, `backend_ecopercha`, `backend_apjoya`, etc.) ejecuten el mismo código fuente de FastAPI, **cada archivo `.env.<cliente>` debe tener su propia `SECRET_KEY` única**:

```bash
openssl rand -hex 32   # -> pegar en api-backend/.env.<cliente>
```

- **Entre clientes distintos:** Siempre claves **diferentes** (`1 .env.<cliente> = 1 SECRET_KEY única`).
- **Entre módulos del mismo cliente** (Tienda + Portal Admin): Usan el mismo contenedor API.
- **Cuándo NO cambiarla:** Una vez en producción, déjala fija; si la rotas y reinicias el contenedor, solo los usuarios de ese cliente deberán volver a iniciar sesión.

---

### 6.2. Crear Base de Datos Física en PostgreSQL
```bash
docker exec -it vet_db_bel psql -U <postgres_user> -d postgres -c "CREATE DATABASE <cliente>_db;"
```

### 6.3. Desplegar Contenedor API en [`api-backend/docker-compose.yml`](../api-backend/docker-compose.yml)
```yaml
  backend-<cliente>:
    build: .
    container_name: backend_<cliente>
    restart: always
    env_file:
      - .env.<cliente>
    depends_on:
      - db-vet_bel
    volumes:
      - ./app:/app/app
      - ./static/<cliente>:/app/static
    networks:
      - northcode-net
```

Levantar y poblar datos iniciales:
```bash
cd api-backend
docker compose up -d --build backend-<cliente>
docker exec -it backend_<cliente> python scripts/seed_subcategorias.py
docker exec -it backend_<cliente> python scripts/crear_admin.py
```

---

## 🪣 7. Almacenamiento Multimedia Aislado en Cloudflare R2

Para garantizar la portabilidad total de los datos y el aislamiento entre comercios, cada cliente cuenta con **1 Bucket R2 dedicado** (o prefijo por tenant), credenciales S3 restringidas (*scoped*) y su propio subdominio CDN.

### 🧠 Cómo funciona el flujo en VetCore
1. **Subida (Escritura):** Flutter envía la foto a `POST /api/productos/upload-imagen` en FastAPI; el backend la sube a R2 server-to-server con credenciales privadas. El navegador **nunca escribe directo en R2** (`PUT`/`POST`/`DELETE` permanecen bloqueados en CORS).
2. **Lectura (Visualización):** Tanto React (`<img>`) como Flutter Web CanvasKit (`XMLHttpRequest`/`fetch`) leen las imágenes por `GET`. Flutter Web exige cabeceras CORS válidas en la respuesta de R2.

### Paso 1: Crear el Bucket Dedicado
1. Ingresa a [Cloudflare R2 Overview](https://dash.cloudflare.com/c8cfb64e678b9d08f0fbb247f3d609a9/r2/overview) → **+ Crear cubo** (*Create bucket*).
2. **Nombre del cubo:** `<cliente>` *(o `vetcore-media-<cliente>`, debe coincidir exactamente con `R2_BUCKET_NAME` en `.env.<cliente>`)*.
3. **Ubicación:** Automatic (`ENAM`) · **Clase:** Standard → **Crear cubo**.

### Paso 2: Vincular el Subdominio CDN (HTTPS)
1. Dentro del cubo → pestaña **Configuración** (*Settings*) → **Dominios personalizados** → **+ Agregar / Conectar dominio**.
2. Ingresa: `media-<cliente>.northcode-uy.com` *(usar guión medio `-`, nunca `_`)* con **TLS mínimo `1.2`**.
3. Espera ~1 minuto hasta ver estado **Activo / Habilitado**.

### Paso 3: Configurar Política de Seguridad CORS (y Purgar Caché)
En la misma pestaña **Configuración** → **Política CORS** → **Agregar / Editar política CORS**:

#### ✅ Opción Recomendada (SaaS Dinámico Multi-Tenant: Lectura Pública `"*"`)
Al habilitar solo lectura (`GET`, `HEAD`), cualquier dominio de cliente nuevo, LAN, WireGuard o túnel temporal funciona sin reeditar el bucket:

```json
[
  {
    "AllowedOrigins": ["*"],
    "AllowedMethods": ["GET", "HEAD"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag", "Content-Type", "Content-Length"],
    "MaxAgeSeconds": 86400
  }
]
```

#### 🔒 Alternativa Restrictiva (Lista Blanca por Orígenes)
```json
[
  {
    "AllowedOrigins": [
      "https://*.northcode-uy.com",
      "https://<cliente>.com",
      "https://admin.<cliente>.com",
      "https://*.trycloudflare.com",
      "http://localhost:5173",
      "http://localhost:5050",
      "http://localhost:8090"
    ],
    "AllowedMethods": ["GET", "HEAD"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag", "Content-Type", "Content-Length"],
    "MaxAgeSeconds": 86400
  }
]
```

#### 🧹 Paso Obligatorio tras guardar CORS (Purge Cache)
Si el dominio personalizado pasa por el proxy CDN de Cloudflare, ve al sitio en Cloudflare → **Almacenamiento en caché (Caching)** → **Configuración** → **Purgar todo (Purge Everything)**. Verifica desde terminal:
```bash
curl -sI -H "Origin: http://localhost:5050" \
  "https://media-<cliente>.northcode-uy.com/tenants/<cliente>/productos/test.png" \
  | grep -iE "http/|access-control"
```

### Paso 4: Generar Token de API Aislado (*Scoped*)
1. Ve a **R2 → Administrar tokens de API → Crear token de API**.
2. **Nombre:** `Token-VetCore-<cliente>`.
3. **Permisos:** **Objeto de lectura y escritura** (*Object Read & Write*).
4. **Aplicar a cubos específicos:** Selecciona únicamente el cubo de este cliente.
5. Copia `R2_ACCESS_KEY_ID` y `R2_SECRET_ACCESS_KEY` dentro de `api-backend/.env.<cliente>`.

### 📦 Exportación Completa si el Cliente Solicita sus Datos
```bash
# 1. Dump completo de su base PostgreSQL
docker exec -t vet_db_bel pg_dump -U postgres_user -d <cliente>_db > <cliente>_database.sql

# 2. Descarga completa de su bucket R2
aws s3 sync s3://<bucket_cliente> ./backup-<cliente>-media \
  --endpoint-url https://c8cfb64e678b9d08f0fbb247f3d609a9.r2.cloudflarestorage.com

# 3. Empaquetado final
tar -czvf entrega_<cliente>_backup.tar.gz <cliente>_database.sql ./backup-<cliente>-media
```

---

## 🚇 8. Publicación Segura con Cloudflare Tunnel (`cloudflared`)

El túnel expone los contenedores internos de `northcode-net` con HTTPS automático sin abrir puertos en el router ni necesitar IP fija. Para pruebas temporales en desarrollo local también está disponible [`../esponer_entorno_tem.sh`](../esponer_entorno_tem.sh).

Panel: [Cloudflare Zero Trust ➔ Networks ➔ Tunnels](https://one.dash.cloudflare.com/) ➔ **Configure** ➔ **Public Hostnames** ➔ **+ Add a public hostname**.

### A. Subdominios bajo `northcode-uy.com`
| Aplicación | Subdominio | Dominio | Servicio Destino (Red Docker) |
| :--- | :--- | :--- | :--- |
| **Tienda Pública** | `<cliente>` | `northcode-uy.com` | `http://nginx-proxy:80` *(o `http://nc-web-<cliente>:80`)* |
| **API Backend** | `api.<cliente>` | `northcode-uy.com` | `http://nginx-proxy:80` *(o `http://backend_<cliente>:8001`)* |
| **Portal Admin** | `admin-<cliente>` | `northcode-uy.com` | `http://nginx-proxy:80` *(o `http://nc-admin-<cliente>:80`)* |

### B. Dominio Propio Contratado (ej. `veterinaria-beltramelli.com`)
1. Delega los Nameservers del dominio hacia Cloudflare en el registrador.
2. Agrega el Public Hostname en el túnel apuntando a `http://nginx-proxy:80`.

> 📌 **Nota sobre HTTPS y Cámara WebRTC:** El Portal Administrativo **debe** servirse bajo HTTPS (provisto automáticamente por Cloudflare Tunnel o Nginx Proxy Manager con SSL) para habilitar la captura de fotos con cámara en celulares/notebooks y la instalación como PWA.

---

## 🚀 9. Migración entre Entornos (Notebook ➔ Servidor Montevideo ➔ Droplet VPS)

Al usar **túneles nombrados de Cloudflare** + **contenedores Docker en `northcode-net`**:

1. **Mover el túnel sin reasignar subdominios:**
   - Detén `cloudflared` en el servidor origen (para no duplicar conectores).
   - Levanta `cloudflared` en el servidor destino usando exactamente el **mismo `TUNNEL_TOKEN`**. Los subdominios y registros DNS siguen funcionando automáticamente sin cambios ni propagación.
2. **Migrar PostgreSQL con datos actuales:**
   ```bash
   # En origen: exportar dump
   docker exec -t vet_db_bel pg_dump -U postgres_user -Fc <cliente>_db > <cliente>_backup.dump

   # Copiar a destino e importar
   scp <cliente>_backup.dump usuario@<HOST_DESTINO>:/tmp/
   ssh usuario@<HOST_DESTINO> "docker exec -i vet_db_bel pg_restore -U postgres_user -d <cliente>_db --clean --if-exists < /tmp/<cliente>_backup.dump && rm /tmp/<cliente>_backup.dump"
   ```
3. **Migración final al Droplet VPS (Producción 24/7):**
   - **Droplet:** Ejecuta el stack productivo (`postgres`, `backend-*`, `front-*`, `admin-*`, `nginx-proxy`, `cloudflared`). Oculta los `ports:` externos de FastAPI/PostgreSQL dejando solo comunicación interna en `northcode-net`.
   - **Servidor físico en Montevideo (DuckDNS):** Úsalo para **monitoreo externo** (ej. Uptime Kuma) + copia de respaldo off-site (`pg_dump` nocturno).
   - **Notebook:** Desarrollo local (`run_admin.sh`) y respaldo secundario.

---

## ✅ 10. Checklist de Aprobación Final (Smoke Test)

- [ ] Todos los contenedores están `Up` dentro de `northcode-net` (`docker ps`).
- [ ] Tienda Pública y Portal Administrativo responden por HTTPS con certificado válido.
- [ ] `GET /assets/tenant/config.json` (Admin) y `GET /config/client_info.json` (Web) responden `HTTP 200` (sin `403` por permisos ni `404`).
- [ ] El login en el Portal Admin (`POST /api/auth/token`) funciona a través del proxy `/api/`.
- [ ] Las imágenes en `https://media-<cliente>.northcode-uy.com/...` cargan sin errores de CORS.
- [ ] En móvil/notebook, la captura fotográfica con cámara y la instalación PWA (ícono con cuadrito blanco + favicon en pestaña) funcionan correctamente.




























---------------------------------------------------------


Restructuracion de proyecto 

vet-core/
├── apps/
│   ├── api-backend/
│   ├── web-client/
│   └── admin-portal/
├── clients/                         # 👈 INTACTO (no se mueve nada)
│   ├── _template/
│   │   ├── .env                     # Variables base del tenant
│   │   ├── config.json
│   │   ├── config_admin.json
│   │   └── assets/
│   ├── apjoyas/
│   ├── ecopercha/
│   └── ...
├── docker-compose.db.yml            # Solo Postgres central (vet_db_bel)
├── docker-compose.base.yml          # Plantilla modular por tenant (Backend + Web + Admin)
└── deploy.sh                        # CLI para levantar/actualizar 1 tenant aislado