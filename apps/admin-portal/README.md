<!-- apps/admin-portal/README.md -->

# 🏢 VetCore Admin Portal (`apps/admin-portal`)

Suite administrativa multiplataforma (**Web / PWA, Linux Desktop y Mobile**) para la plataforma SaaS **VetCore**. Desarrollada con **[Flutter](https://flutter.dev)** (Dart `>=3.4.0 <4.0.0`, ver [`pubspec.yaml`](pubspec.yaml)) bajo separación **Screen + Handler**, modularización **Feature-First** y **Aislamiento Multi-Tenant en Silos (Zero Hardcoding)**.

Permite a los administradores de cada comercio gestionar su catálogo, visibilidad en vitrina, stock por producto y por variante (SKU), carga de imágenes hacia Cloudflare R2 (con cámara, galería y recorte 1:1), cálculo reactivo de margen financiero, taxonomía de categorías y subcategorías, códigos QR, vista previa fiel de tienda pública y sugerencias de catálogo asistidas por IA contra su silo backend de FastAPI.

---

## 🛠️ Stack Tecnológico y Paquetes ([`pubspec.yaml`](pubspec.yaml))

* **Framework y Localización:** [Flutter SDK](https://flutter.dev) con [`flutter_localizations`](https://api.flutter.dev/flutter/flutter_localizations/flutter_localizations-library.html) configurado en `Locale('es', 'ES')` dentro de [`VetCoreAdminApp`](lib/main.dart#L39-L108).
* **Red e HTTP:** [`dio`](https://pub.dev/packages/dio) (`^5.11.1`) encapsulado en [`ApiClient`](lib/network/api_client.dart#L16-L136) e interceptado por [`AuthInterceptor`](lib/network/interceptors/auth_interceptor.dart#L15-L78).
* **Seguridad y Persistencia:** [`flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage) (`^11.2.0`) para el JWT (`auth_access_token`) y [`shared_preferences`](https://pub.dev/packages/shared_preferences) (`^2.5.6`) para recordar el último usuario (`auth_last_username`).
* **Multimedia, Cámara y Recorte:** [`image_picker`](https://pub.dev/packages/image_picker) (`^1.2.4`), [`camera`](https://pub.dev/packages/camera) (`^0.11.0+2`), [`crop_your_image`](https://pub.dev/packages/crop_your_image) (`^2.0.0`), [`image`](https://pub.dev/packages/image) (`^4.5.4`), [`cached_network_image`](https://pub.dev/packages/cached_network_image) (`^4.0.3`) y [`flutter_svg`](https://pub.dev/packages/flutter_svg) (`^2.3.0`).
* **Códigos QR:** [`qr_flutter`](https://pub.dev/packages/qr_flutter) (`^4.1.0`) usado en [`ProductQrDialog`](lib/widgets/product_qr_dialog.dart#L18-L50).
* **Estado y Enrutamiento (Declarados en [`pubspec.yaml`](pubspec.yaml)):** [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod) (`^3.4.3`), [`provider`](https://pub.dev/packages/provider) (`^6.1.5+1`) y [`go_router`](https://pub.dev/packages/go_router) (`^18.1.0`). *(Nota: la navegación actual se resuelve mediante [`Navigator`](https://api.flutter.dev/flutter/widgets/Navigator-class.html) + [`IndexedStack`](https://api.flutter.dev/flutter/widgets/IndexedStack-class.html) en [`DashboardHandler`](lib/screens/dashboard_handler.dart#L19-L99)).*
* **Calidad Estática:** [`flutter_lints`](https://pub.dev/packages/flutter_lints) (`^4.0.0`) configurado en [`analysis_options.yaml`](analysis_options.yaml).

---

## 🏛️ Arquitectura del Sistema

### 1. Visión General Multi-Tenant y Aislamiento en Silos

```mermaid
flowchart TD
    subgraph ConfigSource["Single Source of Truth (clients/)"]
        ClientConfig["clients/<tenant>/config_admin.json (JSONC)"]
        ClientLogo["clients/<tenant>/assets/logo.png"]
    end

    subgraph SyncTool["Orquestación & Inyección en Runtime"]
        Script["run_admin.sh (JSONC -> JSON estricto + PWA icons)"]
        DockerVol["docker-compose.yml (Montaje :ro en runtime)"]
    end

    subgraph FlutterApp["Flutter Admin Portal (apps/admin-portal)"]
        direction TB
        Bootstrap["main() -> WidgetsFlutterBinding"]
        TConfig["TenantConfig.loadFromAssets()"]
        ThemeGen["Material 3 ThemeData + AppStatusColors"]

        subgraph Layers["Arquitectura en Capas"]
            UI["Pantallas & Handlers (Screen + Handler)"]
            Repo["Repositorios (Auth / Product / Subcategory / AI)"]
            Net["Red (ApiClient / Dio + AuthInterceptor)"]
            Storage["Persistencia (FlutterSecureStorage + SharedPreferences)"]
        end
    end

    subgraph Backends["Silos Backend Independientes (northcode-net)"]
        Proxy["NGINX Proxy (:8090 / :8091 / :8093 -> :80)"]
        FastAPIVet["backend_vet_beltramelli:8001"]
        FastAPIEco["backend_ecopercha:8001"]
        FastAPIApj["backend_apjoyas:8001"]
    end

    ClientConfig --> Script
    ClientLogo --> Script
    ClientConfig --> DockerVol
    ClientLogo --> DockerVol

    Script --> Bootstrap
    DockerVol --> Bootstrap
    Bootstrap --> TConfig --> ThemeGen
    ThemeGen --> UI
    UI --> Repo --> Net
    Net <--> Storage
    Net --> Proxy
    Proxy --> FastAPIVet
    Proxy --> FastAPIEco
    Proxy --> FastAPIApj
```

### 2. Flujo de Datos por Capas

```mermaid
flowchart LR
    subgraph ViewLayer["1. Capa de Presentación (UI)"]
        Screen["*_screen.dart (StatelessWidget)"]
        Handler["*_handler.dart (StatefulWidget)"]
    end

    subgraph RepoLayer["2. Capa de Repositorios y Modelos"]
        Repository["AuthRepository / ProductRepository / SubcategoryRepository / AiAssistantRepository"]
        Models["Product, ProductVariant, Category, Subcategory, AuthSession"]
    end

    subgraph NetworkLayer["3. Capa de Red e Infraestructura"]
        Env["AppEnvironment.apiUrl"]
        Client["ApiClient (Dio)"]
        AuthInt["AuthInterceptor (Bearer + 401)"]
    end

    subgraph SiloLayer["4. Silo Backend FastAPI"]
        FastAPI["FastAPI (/api/... y /static|uploads|media/)"]
        StorageEngine[("PostgreSQL + Cloudflare R2")]
    end

    Screen <-->|Props / Callbacks| Handler
    Handler -->|Casos de Uso| Repository
    Repository -->|fromJson / Payload| Models
    Repository -->|GET / POST / PUT / PATCH / DELETE| Client
    Env --> Client
    Client -->|Interceptado por| AuthInt
    AuthInt -->|HTTP + JWT| FastAPI
    FastAPI --> StorageEngine
```

### 3. Ciclo de Autenticación y Restauración de Sesión

```mermaid
sequenceDiagram
    autonumber
    actor Admin as Administrador
    participant LH as LoginHandler
    participant LS as LoginScreen
    participant AR as AuthRepository
    participant SS as FlutterSecureStorage
    participant SP as SharedPreferences
    participant API as FastAPI (/api/auth/token)
    participant DH as DashboardHandler

    LH->>AR: hasActiveSession()
    AR->>SS: read('auth_access_token')
    alt JWT existente y no expirado (_isJwtExpired == false)
        SS-->>AR: Retorna JWT
        AR-->>LH: true
        LH->>DH: Navigator.pushReplacement(DashboardHandler)
    else Sin token o expirado
        SS-->>AR: null / expirado (delete)
        AR-->>LH: false
        LH->>AR: getLastUsername()
        AR->>SP: getString('auth_last_username')
        SP-->>AR: usuario@comercio.com
        AR-->>LH: Pre-popula _userController
        LH->>LS: Renderiza LoginScreen (AutofillGroup)
        Admin->>LS: Ingresa credenciales y envía
        LS->>LH: onSubmit (_submitForm)
        LH->>AR: login(LoginCredentials)
        AR->>API: POST /api/auth/token (form-url-encoded)
        alt Credenciales Válidas
            API-->>AR: 200 OK + access_token
            AR->>SS: write('auth_access_token', token)
            AR->>SP: setString('auth_last_username', username)
            AR-->>LH: AuthSession
            LH->>DH: Navigator.pushReplacement(DashboardHandler)
        else Error de Credenciales
            API-->>AR: 401 / 400 + detail
            AR-->>LH: Lanza Exception
            LH->>LS: Muestra SnackBar de error
        end
    end
```

---

## 💡 Principios Arquitectónicos Clave

1. **Zero Hardcoding e Identidad Dinámica:**
   - Al arrancar, [`main()`](lib/main.dart#L24-L33) invoca [`TenantConfig.loadFromAssets()`](lib/config/tenant_config.dart#L28-L37) para hidratar `assets/tenant/config.json`, combinando `features` y `admin_modules` en [`TenantConfig.fromJson()`](lib/config/tenant_config.dart#L39-L56) (incluyendo [`TenantFeatures.hasAiAssistant`](lib/config/tenant_config.dart#L122)). Si el archivo falla o falta, aplica [`TenantConfig.fallback()`](lib/config/tenant_config.dart#L58-L77).
   - [`VetCoreAdminApp`](lib/main.dart#L39-L108) genera un [`ThemeData`](https://api.flutter.dev/flutter/material/ThemeData-class.html) Material 3 dinámico con [`ColorScheme.fromSeed`](https://api.flutter.dev/flutter/material/ColorScheme/ColorScheme.fromSeed.html) y registra la extensión [`AppStatusColors`](lib/config/app_colors.dart#L13-L76) (`success`, `successContainer`, `whatsapp`). Los widgets resuelven colores mediante `Theme.of(context).colorScheme`, [`AppStatusColors.of(context)`](lib/config/app_colors.dart#L40-L41) y los helpers [`AppColors.ofPrimary()`](lib/config/app_colors.dart#L123-L136).
   - *(Nota: [`run_admin.sh`](run_admin.sh#L93-L116) es el responsable de sanitizar los comentarios JSONC de `config_admin.json` hacia JSON estricto en `assets/tenant/config.json` antes de ejecutar o compilar Flutter).*

2. **Resolución de Red Desacoplada ([`AppEnvironment`](lib/config/app_environment.dart#L7-L64)):**
   - [`AppEnvironment.apiUrl`](lib/config/app_environment.dart#L22-L42) resuelve la URL base del backend en este orden:
     1. `--dart-define=API_URL=...` explícito (Desktop, Mobile o túnel HTTPS).
     2. Cadena vacía `""` cuando `kIsWeb && kReleaseMode` y **no** se definió `API_PORT` (producción detrás del proxy inverso de NGINX).
     3. En Web con `kIsWeb` activo (`localhost`, LAN o VPN WireGuard), construye `Uri.base.scheme://Uri.base.host:<API_PORT>` (por defecto `8001`).
     4. Fallback nativo `http://127.0.0.1:<API_PORT>`.
   - [`AppEnvironment.resolveMediaUrl()`](lib/config/app_environment.dart#L49-L62) conserva URLs absolutas (`http://` / `https://` de R2/S3) y antepone `apiUrl` cuando llegan rutas relativas (`/static/...`).

3. **Patrón Screen + Handler:**
   - `*_screen.dart`: `StatelessWidget` declarativos que reciben estado inmutable y emiten callbacks (sin importar [`dio`](https://pub.dev/packages/dio) ni instanciar repositorios).
   - `*_handler.dart`: `StatefulWidget` que administran ciclo de vida (`initState`, `dispose`), validaciones, debouncers y mutaciones vía repositorios.

4. **Persistencia Híbrida de Sesión y Validación JWT ([`AuthRepository`](lib/repositories/auth_repository.dart#L17-L143)):**
   - [`AuthRepository.hasActiveSession()`](lib/repositories/auth_repository.dart#L74-L90) lee el token desde [`FlutterSecureStorage`](https://pub.dev/packages/flutter_secure_storage) (`auth_access_token`) y evalúa localmente el claim `exp` mediante [`_isJwtExpired()`](lib/repositories/auth_repository.dart#L122-L142) con un margen de seguridad de 30 segundos.
   - [`AuthRepository.getLastUsername()`](lib/repositories/auth_repository.dart#L102-L105) recupera el último usuario desde [`SharedPreferences`](https://pub.dev/packages/shared_preferences) (`auth_last_username`) para precargar [`LoginHandler`](lib/screens/login_handler.dart#L71-L88).

---

## 🌐 Contrato HTTP y Endpoints Consumidos ([`ApiEndpoints`](lib/network/api_endpoints.dart#L10-L120))

Todas las peticiones pasan por [`ApiClient`](lib/network/api_client.dart#L16-L136) (timeouts de `10s`, `LogInterceptor` activo solo en `kDebugMode`) y [`AuthInterceptor`](lib/network/interceptors/auth_interceptor.dart#L15-L78):

| Módulo | Método / Endpoint | Consumidor | Descripción |
| :--- | :--- | :--- | :--- |
| **Auth** | `POST /api/auth/token` | [`AuthRepository.login()`](lib/repositories/auth_repository.dart#L43-L68) | Login OAuth2 (`x-www-form-urlencoded`) que devuelve [`AuthSession`](lib/models/auth_models.dart#L20-L35). |
| **Productos** | `GET /api/productos/admin/listado` | [`ProductRepository.getProducts()`](lib/repositories/product_repository.dart#L185-L213) | Listado paginado (`skip`, `limit`, `search`, `cat_id`) para inventario y [`getVariantHistory()`](lib/repositories/product_repository.dart#L42-L70). |
| **Búsqueda** | `GET /api/productos/admin/filtrados` | [`ProductRepository.searchAdminProducts()`](lib/repositories/product_repository.dart#L252-L278) | Búsqueda administrativa irrestricta (incluye inactivos, ocultos y sin stock). |
| **CRUD Prod.** | `POST /api/productos` · `PUT /api/productos/{id}` | [`createProduct()`](lib/repositories/product_repository.dart#L508-L519) · [`updateProduct()`](lib/repositories/product_repository.dart#L525-L541) | Alta y actualización integral; [`_buildProductPayload()`](lib/repositories/product_repository.dart#L588-L625) envía `imagenes: List<String>`, `subcategorias_ids` y `variantes`. |
| **Stock/Vitrina** | `PATCH /api/productos/{id}/vitrina` · `PUT /api/productos/{id}` | [`toggleShowcaseVisibility()`](lib/repositories/product_repository.dart#L545-L559) · [`updateProductStockAndPrice()`](lib/repositories/product_repository.dart#L562-L583) | Alternancia rápida de visibilidad y edición puntual de stock/precio. |
| **Baja Prod.** | `DELETE /api/productos/{id}?permanente=bool` | [`ProductRepository.deleteProduct()`](lib/repositories/product_repository.dart#L449-L474) | Baja lógica (`permanente=false`) o borrado físico (`permanente=true`, maneja `409 Conflict`). |
| **Imágenes R2** | `POST /api/productos/upload-imagen` | [`ProductRepository.uploadProductImage()`](lib/repositories/product_repository.dart#L76-L132) | Subida multipart (`JPG`/`PNG`/`WEBP` ≤ 5 MB) forzando `DioMediaType` para Cloudflare R2. |
| **Código QR** | `GET /api/productos/{id}/qr` | [`ProductRepository.getProductQrData()`](lib/repositories/product_repository.dart#L149-L178) | Payload QR de vitrina y código interno con fallback local (`barcode` o `PROD-{id}`). |
| **Categorías** | `GET`/`POST /api/categorias` · `PUT`/`DELETE /api/categorias/{id}` · `PATCH /api/categorias/reordenar` | [`getCategories()`](lib/repositories/product_repository.dart#L287-L308), [`createCategory()`](lib/repositories/product_repository.dart#L333-L351), [`updateCategory()`](lib/repositories/product_repository.dart#L354-L373), [`reorderCategories()`](lib/repositories/product_repository.dart#L376-L410), [`deleteCategory()`](lib/repositories/product_repository.dart#L413-L424) | Administración integral de categorías y su orden en storefront (fallback por `PUT` si `PATCH /reordenar` devuelve 404/405). |
| **Subcategorías** | `GET`/`POST /api/subcategorias` · `GET`/`PUT`/`DELETE /api/subcategorias/{id}` | [`SubcategoryRepository`](lib/repositories/subcategory_repository.dart#L13-L148) | CRUD con discriminador [`SubcategoryIconType`](lib/models/product/subcategory_model.dart#L7-L29) (`ICONO` \| `IMAGEN`). |
| **Asistente IA** | `POST /api/ia/sugerir-producto` | [`AiAssistantRepository.suggestProduct()`](lib/repositories/ai_assistant_repository.dart#L73-L119) | Devuelve [`ProductAiSuggestion`](lib/repositories/ai_assistant_repository.dart#L9-L29) (3 nombres y descripción sugerida). |

*(Nota: `orders`, `orderById` y `businessSettings` están declarados en [`ApiEndpoints`](lib/network/api_endpoints.dart#L108-L118) como contratos reservados para futuros módulos).*

---

## 📂 Mapa Arquitectónico del Proyecto

Haga clic en cualquier enlace para inspeccionar el archivo o módulo correspondiente:

* 📁 **[clients/](../../clients/)** *(Silos de configuración por cliente — [Manual Maestro](../../clients/README.md))*
  * 📁 **[veterinariabeltrameli/](../../clients/veterinariabeltrameli/)** → [config_admin.json](../../clients/veterinariabeltrameli/config_admin.json) | [config.json](../../clients/veterinariabeltrameli/config.json)
  * 📁 **[ecopercha/](../../clients/ecopercha/)** → [config_admin.json](../../clients/ecopercha/config_admin.json) | [manifest.json](../../clients/ecopercha/manifest.json) | [pwa_icons/](../../clients/ecopercha/pwa_icons/)
  * 📁 **[apjoyas/](../../clients/apjoyas/)** → [config_admin.json](../../clients/apjoyas/config_admin.json) | [config.json](../../clients/apjoyas/config.json)
  * 📁 **[malandrobarber/](../../clients/malandrobarber/)** | **[flordeloto/](../../clients/flordeloto/)**
  * 📁 **[_template/](../../clients/_template/)** → [config_admin.json](../../clients/_template/config_admin.json)
* 📁 **apps/admin-portal/** *(Código fuente Portal Administrativo Flutter)*
  * 📄 [README.md](README.md) *(Este documento)*
  * 📄 [dockerfile](dockerfile) *(Multi-stage: `cirruslabs/flutter:stable` → `nginx:1.27-alpine`)*
  * 📄 [docker-compose.yml](docker-compose.yml) *(Silos `admin-valeria`, `admin-ecopercha` y `admin-apjoyas` en `northcode-net`)*
  * 📄 [nginx.conf.template](nginx.conf.template) *(Proxy `/api/` y `/(static|uploads|media)/` + `no-store` SPA/PWA)*
  * 📄 [run_admin.sh](run_admin.sh) *(Orquestador CLI: sanitiza JSONC, genera íconos PWA/favicon y lanza Flutter)*
  * 📄 [pubspec.yaml](pubspec.yaml) | 📄 [pubspec.lock](pubspec.lock) | 📄 [analysis_options.yaml](analysis_options.yaml) | 📄 [.dockerignore](.dockerignore)
  * 📁 **[web/](web/)** (`index.html`, `manifest.json`, `favicon.png`, `icons/`) · 📁 **[android/](android/)** · 📁 **[ios/](ios/)** · 📁 **[linux/](linux/)**
  * 📁 **[test/](test/)** → 📄 [widget_test.dart](test/widget_test.dart) *(Smoke test de [`VetCoreAdminApp`](lib/main.dart#L39-L108) con [`TenantConfig.fallback()`](lib/config/tenant_config.dart#L58-L77))*
  * 📁 **[assets/tenant/](assets/tenant/)** → 📄 [config.json](assets/tenant/config.json) | 🖼️ [logo.png](assets/tenant/logo.png)
  * 📁 **[lib/](lib/)**
    * 🚀 [main.dart](lib/main.dart) *(Bootstrap [`main()`](lib/main.dart#L24-L33) y [`VetCoreAdminApp`](lib/main.dart#L39-L108))*
    * 📁 **[config/](lib/config/)**
      * 📄 [app_colors.dart](lib/config/app_colors.dart) *([`AppStatusColors`](lib/config/app_colors.dart#L13-L76) y [`AppColors`](lib/config/app_colors.dart#L91-L137))*
      * 📄 [app_environment.dart](lib/config/app_environment.dart) *([`AppEnvironment`](lib/config/app_environment.dart#L7-L64): `apiUrl` y `resolveMediaUrl()`)*
      * 📄 [app_theme.dart](lib/config/app_theme.dart) *([`AppTheme`](lib/config/app_theme.dart#L9-L87) — tema auxiliar legacy)*
      * 📄 [subcategory_icon_registry.dart](lib/config/subcategory_icon_registry.dart) *([`SubcategoryIconRegistry`](lib/config/subcategory_icon_registry.dart#L31-L71): mapeo Lucide ↔ Material)*
      * 📄 [tenant_config.dart](lib/config/tenant_config.dart) *([`TenantConfig`](lib/config/tenant_config.dart#L10-L78), [`TenantTheme`](lib/config/tenant_config.dart#L80-L115), [`TenantFeatures`](lib/config/tenant_config.dart#L117-L143))*
    * 📁 **[models/](lib/models/)**
      * 📄 [auth_models.dart](lib/models/auth_models.dart) *([`LoginCredentials`](lib/models/auth_models.dart#L4-L17) y [`AuthSession`](lib/models/auth_models.dart#L20-L35))*
      * 📁 **[product/](lib/models/product/)**
        * 📄 [product.dart](lib/models/product/product.dart) *(Barrel export)*
        * 📄 [product_model.dart](lib/models/product/product_model.dart) *([`Product`](lib/models/product/product_model.dart#L13-L245))*
        * 📄 [product_variant_model.dart](lib/models/product/product_variant_model.dart) *([`ProductVariant`](lib/models/product/product_variant_model.dart#L10-L127))*
        * 📄 [product_image_model.dart](lib/models/product/product_image_model.dart) *([`ProductImage`](lib/models/product/product_image_model.dart))*
        * 📄 [category_model.dart](lib/models/product/category_model.dart) *([`Category`](lib/models/product/category_model.dart#L8-L62))*
        * 📄 [subcategory_model.dart](lib/models/product/subcategory_model.dart) *([`Subcategory`](lib/models/product/subcategory_model.dart#L37-L142) y [`SubcategoryIconType`](lib/models/product/subcategory_model.dart#L7-L29))*
        * 📄 [color_model.dart](lib/models/product/color_model.dart) *([`ProductColor`](lib/models/product/color_model.dart))*
    * 📁 **[network/](lib/network/)**
      * 📄 [api_client.dart](lib/network/api_client.dart) *([`ApiClient`](lib/network/api_client.dart#L16-L136))*
      * 📄 [api_endpoints.dart](lib/network/api_endpoints.dart) *([`ApiEndpoints`](lib/network/api_endpoints.dart#L10-L120))*
      * 📁 **[interceptors/](lib/network/interceptors/)** → 📄 [auth_interceptor.dart](lib/network/interceptors/auth_interceptor.dart) *([`AuthInterceptor`](lib/network/interceptors/auth_interceptor.dart#L15-L78))*
    * 📁 **[repositories/](lib/repositories/)**
      * 📄 [auth_repository.dart](lib/repositories/auth_repository.dart) *([`AuthRepository`](lib/repositories/auth_repository.dart#L17-L143))*
      * 📄 [product_repository.dart](lib/repositories/product_repository.dart) *([`ProductRepository`](lib/repositories/product_repository.dart#L20-L653))*
      * 📄 [subcategory_repository.dart](lib/repositories/subcategory_repository.dart) *([`SubcategoryRepository`](lib/repositories/subcategory_repository.dart#L13-L148))*
      * 📄 [ai_assistant_repository.dart](lib/repositories/ai_assistant_repository.dart) *([`AiAssistantRepository`](lib/repositories/ai_assistant_repository.dart#L32-L141))*
    * 📁 **[screens/](lib/screens/)** ([`README.MD`](lib/screens/README.MD))
      * 📄 [login_handler.dart](lib/screens/login_handler.dart) | [login_screen.dart](lib/screens/login_screen.dart)
      * 📄 [dashboard_handler.dart](lib/screens/dashboard_handler.dart) | [dashboard_screen.dart](lib/screens/dashboard_screen.dart)
      * 📄 [catalog_handler.dart](lib/screens/catalog_handler.dart) | [catalog_screen.dart](lib/screens/catalog_screen.dart)
      * 📁 **[product_form/](lib/screens/product_form/)** ([`product_form_handler.dart`](lib/screens/product_form/product_form_handler.dart) | [`product_form_screen.dart`](lib/screens/product_form/product_form_screen.dart))
        * 📁 **[widgets/](lib/screens/product_form/widgets/)** → [basic_info_section.dart](lib/screens/product_form/widgets/basic_info_section.dart) | [gallery_picker_section.dart](lib/screens/product_form/widgets/gallery_picker_section.dart) | [pricing_finance_section.dart](lib/screens/product_form/widgets/pricing_finance_section.dart) | [inventory_stock_section.dart](lib/screens/product_form/widgets/inventory_stock_section.dart) | [showcase_switches_section.dart](lib/screens/product_form/widgets/showcase_switches_section.dart) | [variants_editor_section.dart](lib/screens/product_form/widgets/variants_editor_section.dart) | [subcategories_selector.dart](lib/screens/product_form/widgets/subcategories_selector.dart) | [form_section_card.dart](lib/screens/product_form/widgets/form_section_card.dart) | [camera_capture_dialog.dart](lib/screens/product_form/widgets/camera_capture_dialog.dart) | [image_cropper_dialog.dart](lib/screens/product_form/widgets/image_cropper_dialog.dart) | [categories_manager_dialog.dart](lib/screens/product_form/widgets/categories_manager_dialog.dart) | [subcategory_form_dialog.dart](lib/screens/product_form/widgets/subcategory_form_dialog.dart) | [variant_form_dialog.dart](lib/screens/product_form/widgets/variant_form_dialog.dart) | [product_ai_suggest_sheet.dart](lib/screens/product_form/widgets/product_ai_suggest_sheet.dart)
    * 📁 **[services/](lib/services/)**
      * 📄 [auth_service.dart](lib/services/auth_service.dart) *(Clase `AuthRepository` heredada; la activa está en [`lib/repositories/auth_repository.dart`](lib/repositories/auth_repository.dart))*
      * 📁 **[pwa/](lib/services/pwa/)** → [pwa_service.dart](lib/services/pwa/pwa_service.dart) | [pwa_service_stub.dart](lib/services/pwa/pwa_service_stub.dart) | [pwa_service_web.dart](lib/services/pwa/pwa_service_web.dart)
    * 📁 **[widgets/](lib/widgets/)**
      * 📄 [dashboard_top_bar.dart](lib/widgets/dashboard_top_bar.dart) | [dashboard_bottom_bar.dart](lib/widgets/dashboard_bottom_bar.dart) | [pwa_status_banner.dart](lib/widgets/pwa_status_banner.dart)
      * 📄 [metrics_header.dart](lib/widgets/metrics_header.dart) | [search_and_filters.dart](lib/widgets/search_and_filters.dart) | [product_card_item.dart](lib/widgets/product_card_item.dart)
      * 📄 [product_qr_dialog.dart](lib/widgets/product_qr_dialog.dart) | [product_store_preview_dialog.dart](lib/widgets/product_store_preview_dialog.dart)

---

## 🛠️ Módulos Funcionales Implementados

### 1. Autenticación y Recuperación de Sesión
* Implementado por [`LoginHandler`](lib/screens/login_handler.dart#L16-L133), [`LoginScreen`](lib/screens/login_screen.dart#L11-L221) y [`AuthRepository`](lib/repositories/auth_repository.dart#L17-L143).
* Envía credenciales mediante **OAuth2 Password Grant** (`x-www-form-urlencoded`) a `POST /api/auth/token`, notifica [`TextInput.finishAutofillContext`](https://api.flutter.dev/flutter/services/TextInput/finishAutofillContext.html) para gestores de contraseñas y restaura la sesión automática al arranque mediante [`hasActiveSession()`](lib/repositories/auth_repository.dart#L74-L90).

### 2. Shell Administrativo, PWA y Navegación
* Implementado por [`DashboardHandler`](lib/screens/dashboard_handler.dart#L19-L99) y [`DashboardScreen`](lib/screens/dashboard_screen.dart#L15-L77), ensamblando [`DashboardTopBar`](lib/widgets/dashboard_top_bar.dart), [`PwaStatusBanner`](lib/widgets/pwa_status_banner.dart#L9-L166) y [`DashboardBottomBar`](lib/widgets/dashboard_bottom_bar.dart).
* Preserva el estado de pestañas con [`IndexedStack`](https://api.flutter.dev/flutter/widgets/IndexedStack-class.html): índice `0` ([`CatalogHandler`](lib/screens/catalog_handler.dart#L26-L31)), índice `1` ([`ProductFormHandler`](lib/screens/product_form/product_form_handler.dart#L39-L48)) e índice `2` (placeholder de *Cajas y Depósito*).
* En Web, [`PwaService`](lib/services/pwa/pwa_service.dart#L26-L45) selecciona mediante importación condicional [`pwa_service_web.dart`](lib/services/pwa/pwa_service_web.dart) (vs [`pwa_service_stub.dart`](lib/services/pwa/pwa_service_stub.dart) en nativo) para detectar `beforeinstallprompt` y actualizaciones del Service Worker.

### 3. Catálogo, Métricas, QR y Vista Previa
* Implementado por [`CatalogHandler`](lib/screens/catalog_handler.dart#L26-L884), [`CatalogScreen`](lib/screens/catalog_screen.dart#L18-L470) y [`ProductCardItem`](lib/widgets/product_card_item.dart#L27-L912).
* **Búsqueda y Filtros:** [`_onSearchChanged()`](lib/screens/catalog_handler.dart#L203-L212) aplica debounce de `380 ms` con control de serial (`_requestSerial`) contra [`ProductRepository.searchAdminProducts()`](lib/repositories/product_repository.dart#L252-L278), combinado con selector de categorías ([`SearchAndFilters`](lib/widgets/search_and_filters.dart)) y métricas en [`MetricsHeader`](lib/widgets/metrics_header.dart) (`total`, `vitrina`, `críticos`, `ocultos`).
* **Acciones en Tarjeta:** Toggles optimistas con rollback ante error ([`_handleToggleShowcase()`](lib/screens/catalog_handler.dart#L236-L261), [`_handleToggleAvailability()`](lib/screens/catalog_handler.dart#L263-L286), [`_handleToggleBackorder()`](lib/screens/catalog_handler.dart#L288-L311)), captura/reemplazo rápido de foto ([`_handleQuickPickImage()`](lib/screens/catalog_handler.dart#L313-L468)), baja lógica o física ([`_handleDeleteProduct()`](lib/screens/catalog_handler.dart#L553-L689)), modal QR ([`ProductQrDialog.show()`](lib/widgets/product_qr_dialog.dart#L37-L46)) y simulación en vivo de `ProductCardV2.tsx` ([`ProductStorePreviewDialog.show()`](lib/widgets/product_store_preview_dialog.dart#L16-L21)).

### 4. Formulario Maestro de Alta/Edición de Producto
* Implementado por [`ProductFormHandler`](lib/screens/product_form/product_form_handler.dart#L39-L943) y [`ProductFormScreen`](lib/screens/product_form/product_form_screen.dart#L17-L235), estructurado en 6 secciones:
  1. [`BasicInfoSection`](lib/screens/product_form/widgets/basic_info_section.dart): Nombre, EAN, descripción, selector de categoría (conectado a [`CategoriesManagerDialog`](lib/screens/product_form/widgets/categories_manager_dialog.dart)), selector multi-tag [`SubcategoriesSelector`](lib/screens/product_form/widgets/subcategories_selector.dart) ([`SubcategoryFormDialog`](lib/screens/product_form/widgets/subcategory_form_dialog.dart) + [`SubcategoryIconRegistry`](lib/config/subcategory_icon_registry.dart#L31-L71)) y botón de asistente IA ([`ProductAiSuggestSheet`](lib/screens/product_form/widgets/product_ai_suggest_sheet.dart)) cuando `has_ai_assistant` está activo.
  2. [`GalleryPickerSection`](lib/screens/product_form/widgets/gallery_picker_section.dart): Selección desde cámara ([`CameraCaptureDialog`](lib/screens/product_form/widgets/camera_capture_dialog.dart)) o galería, recorte 1:1 ([`ImageCropperDialog`](lib/screens/product_form/widgets/image_cropper_dialog.dart)) y subida diferida al guardar mediante [`ProductRepository.uploadProductImage()`](lib/repositories/product_repository.dart#L76-L132).
  3. [`PricingFinanceSection`](lib/screens/product_form/widgets/pricing_finance_section.dart): Precio de venta (PVP), costo y cálculo reactivo en [`_calculateMargin()`](lib/screens/product_form/product_form_handler.dart#L556-L561):
     $$\text{Margen (\%)} = \frac{\text{PVP} - \text{Costo}}{\text{PVP}} \times 100$$
  4. [`InventoryStockSection`](lib/screens/product_form/widgets/inventory_stock_section.dart): Stock actual y stock mínimo crítico.
  5. [`ShowcaseSwitchesSection`](lib/screens/product_form/widgets/showcase_switches_section.dart): Banderas `prod_visible`, `prod_disponible`, `prod_solo_variantes` y `prod_per_sin_stock`.
  6. [`VariantsEditorSection`](lib/screens/product_form/widgets/variants_editor_section.dart): Alta y edición de SKUs con [`VariantFormDialog`](lib/screens/product_form/widgets/variant_form_dialog.dart) asistido por historial de variantes en sesión ([`ProductRepository.getVariantHistory()`](lib/repositories/product_repository.dart#L42-L70)).

---

## 🚀 Guía de Ejecución y Desarrollo Local

### Opción A: Orquestador Automatizado ([`run_admin.sh`](run_admin.sh)) *(Recomendado)*

[`run_admin.sh`](run_admin.sh) automatiza:
1. Resolución de carpeta y `.env` del tenant: prioriza `clients/<tenant>/.env` (con fallback a `api-backend/.env.<tenant>` legacy) para extraer `APP_PORT` (soporta aliases `valeria`/`veterinaria`/`veterinariabeltrameli`, `flordeloto`, `ecopercha`, `apjoyas`/`apjoya` o cualquier slug).
2. Conversión JSONC → JSON estricto (`assets/tenant/config.json`) con permisos `0644` y copia de `logo.png`.
3. Generación automática de `web/favicon.png`, `web/icons/Icon-*.png` (con fondo sólido vía `python3-pil`) y `web/manifest.json`.
4. Liberación del puerto `5050` (en `web-server`), inyección de `API_PORT` / `API_URL` / `TENANT` y flag `--no-pub` cuando aplica.

```bash
cd apps/admin-portal

# 1. Linux Desktop (rápido para desarrollo local):
./run_admin.sh veterinaria linux

# 2. Google Chrome (Flutter Web en puerto 5050):
./run_admin.sh veterinaria chrome

# 3. Web Server accesible desde LAN / WireGuard (desactiva DWDS con --release):
./run_admin.sh ecopercha web-server --release

# 4. Web Server apuntando a un túnel HTTPS remoto para probar cámara en celular:
./run_admin.sh ecopercha web-server --release https://tu-tunel.trycloudflare.com

# 5. Solo sincronizar assets (útil antes de docker build):
./run_admin.sh apjoyas --sync-only
```

### Opción B: Ejecución Manual Paso a Paso

1. **Levantar el Backend FastAPI del tenant:**
   ```bash
   cd api-backend
   python run_desarrollo.py veterinaria
   ```
2. **Sincronizar assets sin lanzar Flutter:**
   ```bash
   cd apps/admin-portal
   ./run_admin.sh veterinaria --sync-only
   ```
3. **Lanzar Flutter con `--dart-define`:**
   ```bash
   flutter run -d linux \
     --dart-define=API_URL="http://localhost:8001" \
     --dart-define=TENANT="veterinaria"
   ```

---

## 🐳 Despliegue con Docker y NGINX

1. **Build Multi-Stage ([`dockerfile`](dockerfile)):** Compila Flutter Web (`flutter build web --release --base-href /`) en `ghcr.io/cirruslabs/flutter:stable` y sirve `/app/build/web` en `nginx:1.27-alpine` con `chmod -R a+rX /usr/share/nginx/html`.
2. **Plantilla NGINX ([`nginx.conf.template`](nginx.conf.template)):**
   - Proxea `/api/` (con soporte WebSocket) y `~ ^/(static|uploads|media)/` hacia `http://${BACKEND_HOST}`.
   - Deshabilita caché (`no-store`) en `/assets/tenant/`, `/`, `index.html`, `flutter_bootstrap.js`, `flutter_service_worker.js`, `manifest.json` y `version.json`.
3. **Orquestación Modular Nueva vs. Legacy:**
   * **Nueva Arquitectura Modular (Raíz):** Se despliega desde la raíz con [`../../deploy.sh`](../../deploy.sh) y [`../../docker-compose.base.yml`](../../docker-compose.base.yml) (`./deploy.sh <cliente> admin --build` con `COMPOSE_PROFILES=fullstack`), leyendo `ADMIN_PORT` (convención `820X`) y `APP_PORT` desde `clients/<tenant>/.env`.
   * **En Transición / Legacy ([`docker-compose.yml`](docker-compose.yml)):** Los clientes aún no migrados a `clients/<tenant>/.env` siguen conviviendo temporalmente aquí:

| Servicio | Contenedor | Puerto Host | `BACKEND_HOST` | Volúmenes Montados (`:ro`) |
| :--- | :--- | :--- | :--- | :--- |
| `admin-valeria` | `nc-admin-valeria` | `8090:80` | `backend_vet_beltramelli:8001` | `config_admin.json`, `logo.png` |
| `admin-ecopercha` | `nc-admin-ecopercha` | `8091:80` | `backend_ecopercha:8001` | `config_admin.json`, `logo.png`, `manifest.json`, `pwa_icons/` |
| `admin-apjoyas` | `nc-admin-apjoyas` | `8093:80` | `backend_apjoyas:8001` | `config_admin.json`, `logo.png` |

> ⚠️ **Nota de build en Linux (case-sensitive):** En [`docker-compose.yml`](docker-compose.yml) cada servicio declara `dockerfile: Dockerfile` mientras el archivo en disco se llama [`dockerfile`](dockerfile) en minúsculas; al construir en Linux verifica que coincida el nombre de archivo o pasa `-f dockerfile` si fuese necesario.

```bash
docker network create northcode-net || true
docker compose up -d --build
```

---

## 🧪 Pruebas y Análisis de Calidad de Código

```bash
cd apps/admin-portal

# 1. Análisis estático de tipos y reglas de analysis_options.yaml
flutter analyze

# 2. Pruebas de widgets (test/widget_test.dart)
flutter test
```

---

## 📚 Enlaces a Documentación Oficial de Flutter

* **Arquitectura y Estado:** [State Management Overview](https://docs.flutter.dev/data-and-backend/state-mgmt/simple) · [Gestión de estado en Flutter](https://docs.flutter.dev/data-and-backend/state-mgmt/options)
* **Material 3 y Temas:** [Material Design 3](https://docs.flutter.dev/ui/design/material) · [Themes y ThemeExtension](https://api.flutter.dev/flutter/material/ThemeExtension-class.html)
* **Formularios y Assets:** [Validación de Formularios](https://docs.flutter.dev/cookbook/forms/validation) · [Assets e Imágenes](https://docs.flutter.dev/ui/assets/assets-and-images)
* **Web, Desktop y Testing:** [Flutter Web](https://docs.flutter.dev/platform-integration/web) · [`--dart-define`](https://docs.flutter.dev/deployment/web#passing-configuration-at-build-time) · [Desktop](https://docs.flutter.dev/desktop) · [Testing Overview](https://docs.flutter.dev/testing/overview)
