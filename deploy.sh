#!/bin/bash

# ./deploy.sh
#!/bin/bash
# Uso:
#   ./deploy.sh <cliente>                       -> Levanta todo el cliente (sin recompilar)
#   ./deploy.sh <cliente> --build               -> Recompila y levanta todo el cliente
#   ./deploy.sh <cliente> web --build           -> Recompila y levanta SOLO 'web'
#   ./deploy.sh <cliente> admin backend --build -> Recompila y levanta SOLO 'admin' y 'backend'
#   ./deploy.sh <cliente> admin                 -> Actualiza SOLO 'admin' con la imagen ya compilada
#   ./deploy.sh <cliente> --dry-run             -> Valida configuración sin tocar nada

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

TENANT="${1:-}"
if [ -z "$TENANT" ]; then
  echo "❌ Uso: ./deploy.sh <slug_cliente> [web|admin|backend ...] [--build|--dry-run]"
  exit 1
fi
shift

FLAG_BUILD=false
FLAG_DRY_RUN=false
SERVICES=()

for arg in "$@"; do
  case "$arg" in
    --build)   FLAG_BUILD=true ;;
    --dry-run) FLAG_DRY_RUN=true ;;
    web|admin|backend) SERVICES+=("$arg") ;;
    *)
      echo "❌ Argumento inválido: '$arg'"
      echo "👉 Servicios válidos: web | admin | backend   |   Flags: --build | --dry-run"
      exit 1
      ;;
  esac
done

TENANT_DIR="clients/$TENANT"
ENV_FILE="$TENANT_DIR/.env"

if [ ! -d "$TENANT_DIR" ] || [ ! -f "$ENV_FILE" ]; then
  echo "❌ No existe '$TENANT_DIR' o falta '$ENV_FILE'."
  exit 1
fi

# Parser seguro de .env (soporta espacios sin comillas, '=', comentarios '#' y CRLF)
while IFS= read -r line || [ -n "$line" ]; do
  line="${line%$'\r'}"
  line="${line#"${line%%[![:space:]]*}"}"
  [[ -z "$line" || "$line" == \#* || "$line" != *=* ]] && continue

  key="${line%%=*}"
  val="${line#*=}"
  key="${key%"${key##*[![:space:]]}"}"
  [[ "$key" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]] || continue

  if [[ "$val" != \"* && "$val" != \'* ]]; then
    val="${val%%#*}"
  fi
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"

  if [[ "$val" == \"*\" && "$val" == *\" ]]; then
    val="${val:1:-1}"
  elif [[ "$val" == \'*\' && "$val" == *\' ]]; then
    val="${val:1:-1}"
  fi

  export "$key=$val"
done < "$ENV_FILE"

export TENANT_SLUG="${TENANT_SLUG:-$TENANT}"

COMPOSE_CMD=(docker compose --env-file "$ENV_FILE" -f docker-compose.base.yml -p "nc-$TENANT")

if [ "$FLAG_DRY_RUN" = true ]; then
  echo "🔍 Validando configuración para '$TENANT'..."
  "${COMPOSE_CMD[@]}" config ${SERVICES[@]+"${SERVICES[@]}"}
  exit 0
fi

TARGET_LABEL="${SERVICES[*]:-todos}"
echo "======================================================"
echo "🚀 [VETCORE] Tenant: $TENANT | Servicios: $TARGET_LABEL"
echo "======================================================"

if [ "$FLAG_BUILD" = true ]; then
  echo "🔨 Compilando: $TARGET_LABEL..."
  "${COMPOSE_CMD[@]}" build ${SERVICES[@]+"${SERVICES[@]}"}
fi

if [ ${#SERVICES[@]} -gt 0 ]; then
  "${COMPOSE_CMD[@]}" up -d --no-deps "${SERVICES[@]}"
else
  "${COMPOSE_CMD[@]}" up -d
fi

echo "✅ Despliegue completado para '$TENANT' ($TARGET_LABEL)."