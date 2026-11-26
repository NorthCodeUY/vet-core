#!/bin/bash
# ./exponer_entorno_tem.sh
# Propósito: Exponer temporalmente vía Cloudflare Tunnel (HTTPS) el entorno local de VetCore:
#   1. Backend FastAPI
#   2. Frontend Tienda Pública (React / Vite)
#   3. Portal Administrativo (Flutter Web local :5050 o Docker NGINX :8090)

# Posiciona la ejecución en la raíz del proyecto donde vive este script.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR" || exit 1

echo "=============================================================================="
echo "🌐 [VETCORE DEV] - EXPOSICIÓN TEMPORAL VÍA CLOUDFLARE TUNNEL (HTTPS)"
echo "=============================================================================="

# ==============================================================================
# 1. VERIFICACIÓN E INSTALACIÓN DE CLOUDFLARED
# ==============================================================================
if ! command -v cloudflared &> /dev/null; then
  echo "📦 cloudflared no encontrado. Instalando..."
  curl -fsSL https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb -o /tmp/cloudflared.deb || exit 1
  sudo dpkg -i /tmp/cloudflared.deb
  rm -f /tmp/cloudflared.deb
  echo "✅ Instalación de cloudflared completada."
fi

# ==============================================================================
# 2. LECTURA DE PUERTOS DESDE .ENV Y AUTODETECCIÓN DE ADMIN PORTAL
# ==============================================================================
# Extrae una variable de un archivo .env ignorando comentarios inline (#) y espacios.
get_env_var() {
  local var_name=$1
  local file_path=$2
  if [ -f "$file_path" ]; then
    grep -E "^${var_name}=" "$file_path" | head -n 1 | cut -d'=' -f2- | sed 's/#.*//' | xargs
  fi
}

ENV_WEB="apps/web-client/.env"

PORT_BACKEND=$(get_env_var "VITE_BACKEND_PORT" "$ENV_WEB")
PORT_BACKEND=${PORT_BACKEND:-8001}

# Soporta tanto VITE_FRONTEND_PORT como el typo histórico VITE_FRONTEN_PORT con fallback 5173.
PORT_FRONTEND=$(get_env_var "VITE_FRONTEND_PORT" "$ENV_WEB")
if [ -z "$PORT_FRONTEND" ]; then
  PORT_FRONTEND=$(get_env_var "VITE_FRONTEN_PORT" "$ENV_WEB")
fi
PORT_FRONTEND=${PORT_FRONTEND:-5173}

# Permite forzar el puerto admin como 1er argumento (ej: ./exponer_entorno_tem.sh 8090).
# Si no se especifica, detecta automáticamente si corre Docker NGINX (8090) o run_admin.sh (5050).
if [ -n "${1:-}" ]; then
  PORT_ADMIN="$1"
elif lsof -i :8090 -sTCP:LISTEN >/dev/null 2>&1; then
  PORT_ADMIN=8090
else
  PORT_ADMIN=5050
fi

echo "🔌 Puertos locales configurados:"
echo "   • Backend (FastAPI) : http://localhost:$PORT_BACKEND"
echo "   • Tienda (Vite)     : http://localhost:$PORT_FRONTEND"
echo "   • Admin (Flutter)   : http://localhost:$PORT_ADMIN"
echo "------------------------------------------------------------------------------"

# Alerta preventiva si algún servicio local aún no está encendido.
for svc_port in "$PORT_BACKEND" "$PORT_FRONTEND" "$PORT_ADMIN"; do
  if ! lsof -i :"$svc_port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "⚠️  Aviso: No hay ningún servicio escuchando en localhost:$svc_port en este momento."
  fi
done

# ==============================================================================
# 3. ARRANQUE DE TÚNELES EN SEGUNDO PLANO Y LIMPIEZA SEGURA
# ==============================================================================
LOG_BACKEND=$(mktemp)
LOG_FRONTEND=$(mktemp)
LOG_ADMIN=$(mktemp)

PID_BACKEND=""
PID_FRONTEND=""
PID_ADMIN=""

# Garantiza el cierre de los 3 túneles y borrado de logs temporales al presionar Ctrl+C.
cleanup() {
  echo -e "\n🛑 Deteniendo túneles de Cloudflare..."
  kill $PID_BACKEND $PID_FRONTEND $PID_ADMIN 2>/dev/null || true
  wait $PID_BACKEND $PID_FRONTEND $PID_ADMIN 2>/dev/null || true
  rm -f "$LOG_BACKEND" "$LOG_FRONTEND" "$LOG_ADMIN"
  echo "✅ Entorno temporal cerrado con éxito."
  exit 0
}
trap cleanup INT TERM

echo "🚀 Iniciando túneles temporales..."
cloudflared tunnel --url "http://localhost:$PORT_BACKEND"  > "$LOG_BACKEND"  2>&1 &
PID_BACKEND=$!

cloudflared tunnel --url "http://localhost:$PORT_FRONTEND" > "$LOG_FRONTEND" 2>&1 &
PID_FRONTEND=$!

cloudflared tunnel --url "http://localhost:$PORT_ADMIN"    > "$LOG_ADMIN"    2>&1 &
PID_ADMIN=$!

# ==============================================================================
# 4. EXTRACCIÓN DE URLS PÚBLICAS ASIGNADAS POR CLOUDFLARE
# ==============================================================================
extract_url() {
  local log_file=$1
  local timeout=20
  local count=0
  local url=""

  while [ $count -lt $timeout ]; do
    url=$(grep -oE "https://[a-zA-Z0-9.-]+\.trycloudflare\.com" "$log_file" | head -n 1)
    if [ -n "$url" ]; then
      echo "$url"
      return 0
    fi
    sleep 1
    ((count++))
    echo -n "." >&2
  done

  echo "ERROR_TIMEOUT"
  return 1
}

echo -n "⏳ Obteniendo enlaces HTTPS"
URL_BACKEND=$(extract_url "$LOG_BACKEND")
URL_FRONTEND=$(extract_url "$LOG_FRONTEND")
URL_ADMIN=$(extract_url "$LOG_ADMIN")
echo ""

# ==============================================================================
# 5. REPORTE DE ENLACES ACTIVOS
# ==============================================================================
if [[ "$URL_BACKEND" == "ERROR_TIMEOUT" || "$URL_FRONTEND" == "ERROR_TIMEOUT" || "$URL_ADMIN" == "ERROR_TIMEOUT" ]]; then
  echo "❌ Error: Uno o más túneles tardaron demasiado en responder."
  echo "--- Log Backend  ---"; cat "$LOG_BACKEND"
  echo "--- Log Frontend ---"; cat "$LOG_FRONTEND"
  echo "--- Log Admin    ---"; cat "$LOG_ADMIN"
  cleanup
fi

echo "=============================================================================="
echo "⚡ TÚNELES HTTPS ACTIVOS (Entorno Temporal)"
echo "=============================================================================="
echo "🛍️  Tienda Pública (Vite)  : $URL_FRONTEND   (-> :$PORT_FRONTEND)"
echo "🛠️  Portal Admin (Flutter) : $URL_ADMIN   (-> :$PORT_ADMIN)"
echo "⚙️  Backend API (FastAPI)  : $URL_BACKEND   (-> :$PORT_BACKEND)"
echo "=============================================================================="
if [ "$PORT_ADMIN" = "8090" ]; then
  echo "💡 Admin corre sobre Docker NGINX (:8090): '/api/' y Cámara WebRTC funcionan directo bajo HTTPS."
else
  echo "💡 Tip Admin + Cámara en celular:"
  echo "   Si usas ':5050' (web-server), recuerda que Flutter debe apuntar API_URL=$URL_BACKEND"
  echo "   (con Docker NGINX en ':8090', en cambio, '/api/' ya funciona integrado sin cambiar API_URL)."
fi
echo "Presiona Ctrl+C para detener todos los túneles..."

# Mantiene el proceso padre bloqueado hasta recibir Ctrl+C.
wait