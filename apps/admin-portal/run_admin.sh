#!/bin/bash
# apps/admin-portal/run_admin.sh
# Propósito: Orquestador CLI para sincronizar assets del tenant, compilar JSONC a JSON
# estricto y ejecutar el Portal Administrativo Flutter (local, LAN y WireGuard).

# Posiciona el directorio de trabajo en la raíz de apps/admin-portal sin importar desde dónde se invoque.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1

# Parámetros de entrada:
#   $1 -> TENANT : identificador del comercio (ej: veterinaria, flordeloto)
#   $2 -> TARGET : dispositivo Flutter ('linux', 'web-server', 'chrome') o '--sync-only'
#   $3 -> MODE   : '--sync-only' o '--release' / '--lan' (desactiva DWDS para acceso en red)
#   $4 -> Opcional: URL pública del backend (ej. túnel https://xxx.trycloudflare.com para pruebas en celular)
TENANT=${1:-veterinaria}
TARGET=${2:-linux}
MODE=${3:-}
CUSTOM_API_URL=${4:-}


# ==============================================================================
# 1. NORMALIZACIÓN DE CLIENTE Y ARCHIVO .ENV DEL BACKEND
# ==============================================================================
case $TENANT in
  "valeria" | "veterinaria" | "veterinariabeltrameli")
    TENANT_FOLDER="veterinariabeltrameli"
    ENV_FILE="../../api-backend/.env.veterinaria"
    ;;
  "flordeloto")
    TENANT_FOLDER="flordeloto"
    ENV_FILE="../../api-backend/.env.flordeloto"
    ;;
  "ecopercha")
    TENANT_FOLDER="ecopercha"
    ENV_FILE="../../api-backend/.env.ecopercha"
    ;;
  # <!> Soporta alias singular y plural apuntando a la carpeta/env oficial 'apjoyas'
  "apjoyas" | "apjoya")
    TENANT_FOLDER="apjoyas"
    ENV_FILE="../../api-backend/.env.apjoyas"
    ;;
  *)
    TENANT_FOLDER="$TENANT"
    ENV_FILE="../../api-backend/.env.$TENANT"
    ;;
esac

# ==============================================================================
# 2. RESOLUCIÓN RESILIENTE DE RUTAS DE CONFIGURACIÓN DEL TENANT
# ==============================================================================
# Soporta carpetas en inglés ('clients/') o español ('clientes/') sin hardcodear rutas absolutas.
if [ -d "../../clients/$TENANT_FOLDER" ]; then
  CLIENT_DIR="../../clients/$TENANT_FOLDER"
elif [ -d "../../clientes/$TENANT_FOLDER" ]; then
  CLIENT_DIR="../../clientes/$TENANT_FOLDER"
else
  echo "❌ Error: Directorio del cliente no encontrado en ../../clients/$TENANT_FOLDER ni ../../clientes/$TENANT_FOLDER"
  exit 1
fi

# Prioriza config_admin.json y usa config.json como respaldo si no existe el específico de admin.
if [ -f "$CLIENT_DIR/config_admin.json" ]; then
  SOURCE_CONFIG="$CLIENT_DIR/config_admin.json"
elif [ -f "$CLIENT_DIR/config.json" ]; then
  SOURCE_CONFIG="$CLIENT_DIR/config.json"
else
  echo "❌ Error: No se encontró config_admin.json ni config.json en $CLIENT_DIR"
  exit 1
fi

# ==============================================================================
# 3. EXTRACCIÓN DEL PUERTO DEL BACKEND FASTAPI
# ==============================================================================
if [ -f "$ENV_FILE" ]; then
  PORT=$(grep -E '^APP_PORT=' "$ENV_FILE" | cut -d '=' -f2 | tr -d ' "\r')
fi
PORT=${PORT:-8001}

echo "============================================================"
echo "🚀 [VETCORE SAAS] - INICIANDO PORTAL ADMINISTRATIVO"
echo "🏢 Tenant Activo  : $TENANT"
echo "📄 Config Admin   : $SOURCE_CONFIG"
echo "🌐 Backend Port   : $PORT"
echo "🖥️  Target Device  : $TARGET"
echo "============================================================"

# ==============================================================================
# 4. SINCRONIZACIÓN DE ASSETS Y SANITIZACIÓN JSONC -> JSON ESTRICTO
# ==============================================================================
mkdir -p assets/tenant
TMP_CONFIG=$(mktemp)

# Elimina comentarios (// y /* */) y comas colgantes preservando strings válidos antes de validar JSON.
if ! python3 -c '
import json, re, sys
raw = open(sys.argv[1], "r", encoding="utf-8").read()
no_comments = re.sub(r"(\"(?:\\.|[^\"\\])*\")|(/\*[\s\S]*?\*/|//[^\r\n]*)", lambda m: m.group(1) or "", raw)
valid_json = re.sub(r"(\"(?:\\.|[^\"\\])*\")|,\s*([}\]])", lambda m: m.group(1) or m.group(2), no_comments)
parsed = json.loads(valid_json)
print(json.dumps(parsed, ensure_ascii=False, indent=2))
' "$SOURCE_CONFIG" > "$TMP_CONFIG"; then
  rm -f "$TMP_CONFIG"
  echo "❌ Error de sintaxis JSON en: $SOURCE_CONFIG"
  exit 1
fi

chmod 644 "$TMP_CONFIG"

# Solo reemplaza config.json si cambió su contenido para evitar recompilaciones innecesarias en Flutter.
if ! cmp -s "$TMP_CONFIG" assets/tenant/config.json; then
  mv "$TMP_CONFIG" assets/tenant/config.json
  echo "🔄 config.json actualizado."
else
  rm -f "$TMP_CONFIG"
  chmod 644 assets/tenant/config.json 2>/dev/null || true
fi

# Sincroniza el logotipo del tenant únicamente si existe y difiere del asset actual.
if [ -f "$CLIENT_DIR/assets/logo.png" ] && ! cmp -s "$CLIENT_DIR/assets/logo.png" assets/tenant/logo.png; then
  cp "$CLIENT_DIR/assets/logo.png" assets/tenant/logo.png
  echo "🔄 logo.png actualizado."
fi






# <!> 4b. GENERACIÓN MULTI-TENANT DE FAVICON (NAVEGADOR) E ÍCONOS PWA CON CUADRITO (CELULAR)
# Prioridad para pestaña del navegador (tarrita): favicon.png -> logo.png
FAVICON_SRC=""
if [ -f "$CLIENT_DIR/assets/favicon.png" ]; then
  FAVICON_SRC="$CLIENT_DIR/assets/favicon.png"
elif [ -f "$CLIENT_DIR/assets/logo.png" ]; then
  FAVICON_SRC="$CLIENT_DIR/assets/logo.png"
fi

# Prioridad para app instalada en celular (requiere fondo/cuadrito sólido):
# app_icon.png -> ConFondoBlanco.png -> logo.png (al que se le agrega cuadrito blanco automático)
PWA_ICON_SRC=""
if [ -f "$CLIENT_DIR/assets/app_icon.png" ]; then
  PWA_ICON_SRC="$CLIENT_DIR/assets/app_icon.png"
elif [ -f "$CLIENT_DIR/assets/ConFondoBlanco.png" ]; then
  PWA_ICON_SRC="$CLIENT_DIR/assets/ConFondoBlanco.png"
elif [ -f "$CLIENT_DIR/assets/logo.png" ]; then
  PWA_ICON_SRC="$CLIENT_DIR/assets/logo.png"
fi

# Genera web/favicon.png, web/icons/Icon-*.png (con cuadrito sólido) y web/manifest.json desde config.json.
python3 - "$FAVICON_SRC" "$PWA_ICON_SRC" "assets/tenant/config.json" "web" <<'PYEOF'
import json
import os
import sys

favicon_src, pwa_src, config_path, web_dir = sys.argv[1:5]

# 1. Extrae nombre y color primario del tenant sin hardcodear valores de marca.
cfg = {}
if os.path.isfile(config_path):
    with open(config_path, "r", encoding="utf-8") as f:
        cfg = json.load(f)

def pick_str(d, keys, default):
    for k in keys:
        cur = d
        for part in k.split("."):
            if isinstance(cur, dict) and part in cur:
                cur = cur[part]
            else:
                cur = None
                break
        if isinstance(cur, str) and cur.strip():
            return cur.strip()
    return default

app_name = pick_str(
    cfg,
    ["app_name", "title", "business_name", "name", "tenant.name", "identity.name", "brand.name"],
    "Portal Administrativo",
)
short_name = pick_str(
    cfg,
    ["short_name", "tenant.short_name", "identity.short_name"],
    app_name[:16].strip(),
)
theme_color = pick_str(
    cfg,
    ["theme_color", "primary_color", "theme.primary_color", "theme.primary", "colors.primary"],
    "#275D9E",
)
bg_color = pick_str(
    cfg,
    ["background_color", "theme.background_color", "theme.background", "colors.background"],
    "#F8FAFC",
)

manifest = {
    "name": app_name,
    "short_name": short_name,
    "start_url": ".",
    "display": "standalone",
    "background_color": bg_color,
    "theme_color": theme_color,
    "description": f"{app_name} - Gestión operativa",
    "orientation": "portrait-primary",
    "prefer_related_applications": False,
    "icons": [
        {"src": "icons/Icon-192.png", "sizes": "192x192", "type": "image/png"},
        {"src": "icons/Icon-512.png", "sizes": "512x512", "type": "image/png"},
        {"src": "icons/Icon-maskable-192.png", "sizes": "192x192", "type": "image/png", "purpose": "maskable"},
        {"src": "icons/Icon-maskable-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"},
    ],
}

manifest_path = os.path.join(web_dir, "manifest.json")
with open(manifest_path, "w", encoding="utf-8") as f:
    json.dump(manifest, f, ensure_ascii=False, indent=2)

try:
    from PIL import Image
except ImportError:
    print("⚠️  Pillow (python3-pil) no está instalado; se omitió la regeneración de favicon/icons.")
    sys.exit(0)

def fit_on_canvas(img_path, size, bg_rgba, inner_ratio):
    with Image.open(img_path) as im:
        im = im.convert("RGBA")
        # Recorta bordes transparentes vacíos para aprovechar mejor el cuadrito.
        bbox = im.getbbox()
        if bbox:
            im = im.crop(bbox)
        target_inner = max(1, int(size * inner_ratio))
        im.thumbnail((target_inner, target_inner), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (size, size), bg_rgba)
        offset = ((size - im.width) // 2, (size - im.height) // 2)
        canvas.paste(im, offset, im)
        return canvas

# 2. Favicon para la pestaña del navegador (transparente usando el logo de siempre).
if favicon_src and os.path.isfile(favicon_src):
    fav = fit_on_canvas(favicon_src, 64, (0, 0, 0, 0), 0.92)
    fav.save(os.path.join(web_dir, "favicon.png"), "PNG")

# 3. Íconos PWA para celular: cuadrito blanco sólido (#FFFFFF) con zona segura maskable.
if pwa_src and os.path.isfile(pwa_src):
    icons_dir = os.path.join(web_dir, "icons")
    os.makedirs(icons_dir, exist_ok=True)
    specs = [
        ("Icon-192.png", 192, 0.78),
        ("Icon-512.png", 512, 0.78),
        ("Icon-maskable-192.png", 192, 0.64),
        ("Icon-maskable-512.png", 512, 0.64),
    ]
    for filename, size, ratio in specs:
        icon_img = fit_on_canvas(pwa_src, size, (255, 255, 255, 255), ratio)
        icon_img.convert("RGB").save(os.path.join(icons_dir, filename), "PNG")

print("🎨 Favicon, íconos PWA (cuadrito blanco) y manifest.json actualizados.")
PYEOF





















# ==============================================================================
# 5. EJECUCIÓN ACELERADA DE FLUTTER (SYNC-ONLY, DEBUG LOCAL O RELEASE EN RED)
# ==============================================================================
# Permite invocar '--sync-only' tanto en el 2do como en el 3er argumento (útil para builds Docker).
if [ "$TARGET" = "--sync-only" ] || [ "$MODE" = "--sync-only" ]; then
  echo "✅ Assets del tenant '$TENANT' sincronizados (modo --sync-only)."
  exit 0
fi

# Construye los flags de ejecución en un array seguro evitando problemas de word-splitting.
FLUTTER_ARGS=(-d "$TARGET")

# Omite 'flutter pub get' si el mapa de paquetes ya es más reciente que pubspec.yaml.
if [ -f ".dart_tool/package_config.json" ] && [ ".dart_tool/package_config.json" -nt "pubspec.yaml" ]; then
  FLUTTER_ARGS+=(--no-pub)
fi

if [ "$TARGET" = "web-server" ]; then
  # Libera el puerto 5050 automáticamente si quedó colgada una instancia previa de Flutter Web (errno 98).
  if lsof -t -i :5050 >/dev/null 2>&1; then
    echo "🧹 Liberando instancia previa en puerto 5050..."
    kill -9 $(lsof -t -i :5050) 2>/dev/null || true
    sleep 1
  fi

  FLUTTER_ARGS+=(--web-hostname=0.0.0.0 --web-port=5050)
  
  

  # Si se pasa un 4to argumento (URL del túnel backend), inyecta API_URL directo;
  # si no, pasa API_PORT para resolver dinámicamente Uri.base.host (localhost, LAN o WireGuard).
  if [ -n "$CUSTOM_API_URL" ]; then
    FLUTTER_ARGS+=(--dart-define="API_URL=$CUSTOM_API_URL")
    echo "🌐 Backend remoto inyectado (API_URL): $CUSTOM_API_URL"
  else
    FLUTTER_ARGS+=(--dart-define="API_PORT=$PORT")
  fi  
  
  
  # En modo debug, el servicio DWDS enlaza WebSocket contra 127.0.0.1 y falla desde otros equipos.
  # Con '--release' o '--lan' se desactiva DWDS para permitir acceso limpio desde celular/LAN/WireGuard.
  if [ "$MODE" = "--release" ] || [ "$MODE" = "--lan" ]; then
    FLUTTER_ARGS+=(--release)
    echo "🔓 Modo LAN/WireGuard (--release): WebSocket DWDS desactivado."
  else
    echo "⚠️  Modo Debug activo: usar solo en http://localhost:5050/."
    echo "💡 Para abrir desde otro dispositivo en LAN/WireGuard sin error WebSocket ejecuta:"
    echo "   bash run_admin.sh $TENANT web-server --release"
  fi

  echo "  ➜  Local  : http://localhost:5050/"
  for ip in $(hostname -I 2>/dev/null); do
    echo "  ➜  Network: http://$ip:5050/"
  done
  echo "📷 Nota Cámara Web: Chrome/Safari móvil bloquea getUserMedia en HTTP plano (192.168.x.x);"
  echo "   para probar cámara en celular usa 'adb reverse tcp:5050 tcp:5050' o un túnel HTTPS."
  echo "============================================================"
elif [ "$TARGET" = "chrome" ]; then
  FLUTTER_ARGS+=(--web-port=5050 --dart-define="API_PORT=$PORT")
  if [ "$MODE" = "--release" ] || [ "$MODE" = "--lan" ]; then
    FLUTTER_ARGS+=(--release)
  fi
else
  # Desktop / Mobile nativo apuntan al backend local según el puerto leído en el .env del tenant.
  FLUTTER_ARGS+=(--dart-define="API_URL=http://localhost:$PORT")
  if [ "$MODE" = "--release" ]; then
    FLUTTER_ARGS+=(--release)
  fi
fi

FLUTTER_ARGS+=(--dart-define="TENANT=$TENANT")

# Ejecuta Flutter con todos los parámetros debidamente aislados.
flutter run "${FLUTTER_ARGS[@]}"