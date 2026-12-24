
<!-- /tools/vetcore-cli/README.md -->

# ⚡ NorthCode Platform CLI (`vetcore-cli`)

Herramienta de línea de comandos (CLI) de alto rendimiento desarrollada en **Go (Golang)** para la orquestación, aprovisionamiento automático y despliegue *Zero-Touch* de nuevos comercios (*tenants*) en el ecosistema SaaS multi-tenant **VetCore / NorthCode**.

Reduce el proceso de alta manual de ~15 pasos a un único comando interactivo en milisegundos, manteniendo el aislamiento estricto de silos (`clients/<tenant>/`), bases de datos independientes en PostgreSQL, túneles cifrados en Cloudflare y almacenamiento multimedia dedicado en Cloudflare R2.

---

## 🏗️ Arquitectura de Directorios y Paquetes

El proyecto sigue la convención estándar de Go (*Standard Go Project Layout*), aislando la lógica de negocio y de infraestructura dentro de paquetes privados en `internal/`:

```text
tools/vetcore-cli/
├── go.mod                     # Definición del módulo Go y compatibilidad de runtime
├── main.go                    # Punto de entrada, router del menú interactivo y flags
├── README.md                  # Manual técnico y especificación de arquitectura
├── .env.example               # Plantilla pública de credenciales requeridas
└── internal/                  # Paquetes privados (inmutables fuera de la CLI)
    ├── cloudflare/            # API REST v4: Túneles Zero Trust, DNS CNAME y R2 Buckets
    │   └── client.go
    ├── config/                # Carga de credenciales locales (.env) sin librerías externas
    │   └── loader.go
    ├── infra/                 # Orquestación de Docker, deploy.sh y ciclo de vida (Destroy)
    │   ├── destroyer.go
    │   └── docker.go
    ├── npm/                   # API REST de Nginx Proxy Manager (Proxy Hosts automáticos)
    │   └── client.go
    ├── portscanner/           # Escaneo y asignación de puertos correlativos sin colisiones
    │   └── scanner.go
    ├── preflight/             # Validaciones de sanidad pre-vuelo (slug seguro, red, BD viva)
    │   └── checker.go
    ├── scaffold/              # Clonación de plantillas, inyección .env y regex para JSONC
    │   └── scaffolder.go
    ├── security/              # Generación de SECRET_KEY con entropía criptográfica del kernel
    │   └── crypto.go
    └── wizard/                # Asistente interactivo por terminal (TUI) para captura de datos
        └── wizard.go
```

---

## 🚀 Capacidades y Flujo de Aprovisionamiento

### 1. Detección Inteligente de Puertos (`internal/portscanner`)
Escanea en milisegundos todos los archivos `clients/*/.env` existentes para calcular el próximo slot disponible `N`, asignando puertos correlativos sin riesgo de colisión:
* **Frontend Web (React):** `FRONTEND_PORT = 8100 + N` (ej. `8105`)
* **Portal Admin (Flutter Web):** `ADMIN_PORT = 8200 + N` (ej. `8205`)

### 2. Preservación de Comentarios en JSONC (`internal/scaffold`)
A diferencia de los deserializadores tradicionales (`encoding/json`) que descartan los comentarios del desarrollador según el estándar RFC 8259, la CLI utiliza **expresiones regulares quirúrgicas** (`regexp`) para sustituir únicamente los valores de identidad, redes sociales, horarios y *feature flags* booleanos (`true`/`false`), **dejando el 100% de la documentación viva y comentarios `//` intactos** en `config.json`.

### 3. Seguridad y Conformidad *Twelve-Factor App* (`internal/security`)
* **Aislamiento Criptográfico:** Cada cliente recibe una `SECRET_KEY` única de 64 caracteres hexadecimales generada con `crypto/rand` (32 bytes de entropía segura del sistema operativo `/dev/urandom`).
* **Cero Fuga de Secretos:** La CLI inyecta contraseñas maestras desde su entorno local no trackeado hacia `clients/<slug>/.env`, asegurando que el repositorio público solo contenga plantillas `.env.example`.

### 4. Automatización Cloud Zero-Touch (`internal/cloudflare` & `internal/npm`)
* **Cloudflare Zero Trust Tunnel:** Registra las rutas de entrada públicas `<slug>.northcode-uy.com` y `administracion-<slug>.northcode-uy.com` dirigidas al proxy local sin abrir puertos en el router.
* **Cloudflare DNS:** Crea registros CNAME `proxied: true` automáticos hacia `<tunnel_id>.cfargotunnel.com`.
* **Cloudflare R2:** Crea el Bucket dedicado del tenant con políticas CORS universales de lectura (`GET`, `HEAD`) para consumo directo desde Web y Móvil.
* **Nginx Proxy Manager:** Autentica vía JWT y genera los Proxy Hosts enrutando el tráfico a los contenedores internos en la red Docker `northcode-net`.

### 5. Destrucción Limpia e Idempotencia (`internal/infra`)
Incluye un mecanismo de rollback y baja total (*Destroy*) que:
1. Detiene y purga contenedores y volúmenes huérfanos con `docker compose -f docker-compose.base.yml -p nc-<slug> down -v`.
2. Ejecuta `DROP DATABASE IF EXISTS "<slug>_db" WITH (FORCE)` en PostgreSQL.
3. Elimina el silo de archivos en disco `clients/<slug>`.

---

## ⚙️ Requisitos y Configuración

### Prerrequisitos
* **Go:** Versión `>= 1.22` instalada en el sistema.
* **Docker & Docker Compose V2:** Con la red compartida activa:
  ```bash
  docker network create northcode-net || true
  ```
* **PostgreSQL Clúster:** Contenedor `vet_db_bel` en ejecución dentro de `northcode-net`.

### Variables de Entorno Locales
Copia la plantilla y configura tus credenciales maestras:
```bash
cp tools/vetcore-cli/.env.example tools/vetcore-cli/.env
```

Variables esperadas en `tools/vetcore-cli/.env`:
```dotenv
# Clúster PostgreSQL
DB_USER=ary
DB_PASSWORD=tu_password_db
DB_CONTAINER=vet_db_bel

# Proveedor de Inteligencia Artificial
AI_API_KEY=tu_gemini_api_key

# Cloudflare (Túnel, DNS y R2)
CF_ACCOUNT_ID=c8cfb64e678b9d08f0fbb247f3d609a9
CF_TUNNEL_ID=ee2723fd-671f-4b01-9c47-071d813a8344
CF_ZONE_ID=tu_zone_id_cloudflare
CF_API_TOKEN=tu_api_token_con_permisos_dns_tunnel_r2

# Nginx Proxy Manager
NPM_BASE_URL=http://localhost:81
NPM_EMAIL=admin@example.com
NPM_PASSWORD=tu_password_npm
```

---

## 💻 Modos de Uso

### Modo Asistente Interactivo (Recomendado)
Ejecuta la CLI sin argumentos para abrir el menú principal:

```bash
cd tools/vetcore-cli
go run main.go
```

```text
======================================================
⚡ [NorthCode SaaS Platform Manager]
======================================================
🏢 Comercios Activos en clients/:
   • apjoyas
   • ecopercha
   • flordeloto
   • malandrobarber
   • veterinariabeltrameli
------------------------------------------------------
1. 🚀 Crear nuevo comercio (Local + Docker)
2. ☁️  Configurar Cloud en comercio existente (Cloudflare + R2 + NPM)
3. 🗑️  Eliminar comercio existente (Destroy)
4. 🚪 Salir

Selecciona una opción [1]:
```

### Compilar a Binario Único Nativo
Para ejecutar la CLI desde cualquier parte del sistema operativo sin depender del compilador `go`:

```bash
# Compilar binario optimizado
go build -ldflags="-s -w" -o ncctl main.go

# Mover al PATH del sistema (opcional)
sudo mv ncctl /usr/local/bin/

# Ejecutar directamente
ncctl
```

---

## 🛡️ Principios Arquitectónicos Aplicados
* **Simplicidad sobre Magia (KISS):** Sin frameworks de reflexión pesados; uso exclusivo de la biblioteca estándar de Go (`net/http`, `os/exec`, `crypto/rand`, `regexp`).
* **Fail-Fast & Early Return:** Cualquier fallo de infraestructura cancela la operación informando el error exacto con contexto enriquecido (`fmt.Errorf("...: %w", err)`).
* **Control de Procesos con Cancelación:** Comandos del sistema operativo encapsulados con `context.WithTimeout` para evitar bloqueos indefinidos en la terminal.
```
