ç#!/bin/bash
# ./exponer_entorno_tem.sh
# Propósito: Exponer temporalmente vía Cloudflare Tunnel (HTTPS) el entorno local de VetCore:
#   1. Backend FastAPI
#   2. Frontend Tienda Pública (React / Vite)
#   3. Portal Administrativo (Flutter Web local :5050 o Docker NGINX :8090)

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

PORT_FRONTEND=$(get_env_var "VITE_FRONTEND_PORT" "$ENV_WEB")
if [ -z "$PORT_FRONTEND" ]; then
  PORT_FRONTEND=$(get_env_var "VITE_FRONTEN_PORT" "$ENV_WEB")
fi
PORT_FRONTEND=${PORT_FRONTEND:-5173}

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

for svc_port in "$PORT_BACKEND" "$PORT_FRONTEND" "$PORT_ADMIN"; do
  if ! lsof -i :"$svc_port" -sTCP:LISTEN >/dev/null 2>&1; then
    echo "⚠️  Aviso: No hay ningún servicio escuchando en localhost:$svc_port en este momento."
  fi
done

# ==============================================================================
# 3. ARRANQUE ESCALONADO CON REINTENTOS Y LIMPIEZA SEGURA
# ==============================================================================
LOG_BACKEND=$(mktemp)
LOG_FRONTEND=$(mktemp)
LOG_ADMIN=$(mktemp)

PID_BACKEND=""
PID_FRONTEND=""
PID_ADMIN=""

cleanup() {
  local exit_code=${1:-0}
  echo -e "\n🛑 Deteniendo túneles de Cloudflare..."
  kill $PID_BACKEND $PID_FRONTEND $PID_ADMIN 2>/dev/null || true
  wait $PID_BACKEND $PID_FRONTEND $PID_ADMIN 2>/dev/null || true
  rm -f "$LOG_BACKEND" "$LOG_FRONTEND" "$LOG_ADMIN"
  echo "✅ Entorno temporal cerrado con éxito."
  exit "$exit_code"
}
trap 'cleanup 0' INT TERM

# Inicia un túnel con reintentos si trycloudflare rate-limitea (invalid UUID).
# Setea variables globales LAST_PID y LAST_URL (sin subshell para no perder el PID).
start_tunnel() {
  local label="$1"
  local port="$2"
  local log_file="$3"
  local metrics_port="$4"
  local max_attempts=3
  local attempt=1

  LAST_PID=""
  LAST_URL=""

  while [ "$attempt" -le "$max_attempts" ]; do
    : > "$log_file"
    cloudflared tunnel --no-autoupdate --metrics "127.0.0.1:${metrics_port}" --url "http://localhost:${port}" > "$log_file" 2>&1 &
    local pid=$!
    local elapsed=0

    echo -n "⏳ [$label] Conectando (intento $attempt/$max_attempts)"
    while [ "$elapsed" -lt 15 ]; do
      # Si cloudflared ya murió (ej. invalid UUID length: 0), cortar espera al instante.
      if ! kill -0 "$pid" 2>/dev/null; then
        break
      fi

      local url
      url=$(grep -oE "https://[a-zA-Z0-9-]+\.trycloudflare\.com" "$log_file" | head -n 1)
      if [ -n "$url" ]; then
        echo " OK"
        LAST_PID="$pid"
        LAST_URL="$url"
        return 0
      fi

      sleep 1
      ((elapsed++))
      echo -n "."
    done

    echo " falló"
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true

    if [ "$attempt" -lt "$max_attempts" ]; then
      sleep 3
    fi
    ((attempt++))
  done

  return 1
}

echo "🚀 Iniciando túneles temporales (escalonados para evitar rate-limit)..."

if ! start_tunnel "Backend" "$PORT_BACKEND" "$LOG_BACKEND" 20241; then
  echo "❌ Error al iniciar túnel de Backend tras 3 intentos:"
  cat "$LOG_BACKEND"
  cleanup 1
fi
PID_BACKEND="$LAST_PID"
URL_BACKEND="$LAST_URL"

sleep 2

if ! start_tunnel "Tienda" "$PORT_FRONTEND" "$LOG_FRONTEND" 20242; then
  echo "❌ Error al iniciar túnel de Tienda tras 3 intentos:"
  cat "$LOG_FRONTEND"
  cleanup 1
fi
PID_FRONTEND="$LAST_PID"
URL_FRONTEND="$LAST_URL"

sleep 2

if ! start_tunnel "Admin" "$PORT_ADMIN" "$LOG_ADMIN" 20243; then
  echo "❌ Error al iniciar túnel de Admin tras 3 intentos:"
  cat "$LOG_ADMIN"
  cleanup 1
fi
PID_ADMIN="$LAST_PID"
URL_ADMIN="$LAST_URL"

# ==============================================================================
# 4. REPORTE DE ENLACES ACTIVOS
# ==============================================================================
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

wait