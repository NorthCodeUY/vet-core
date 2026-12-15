#!/bin/bash

# ./deploy.sh

#!/bin/bash
# Uso:
#   ./deploy.sh <slug_cliente>              -> Levanta usando imagen ya compilada
#   ./deploy.sh <slug_cliente> --build      -> Recompila imágenes y levanta
#   ./deploy.sh <slug_cliente> --dry-run    -> Solo valida config final sin tocar nada

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

TENANT="${1:-}"
FLAG="${2:-}"

if [ -z "$TENANT" ]; then
  echo "❌ Uso: ./deploy.sh <slug_cliente> [--build|--dry-run]"
  exit 1
fi

TENANT_DIR="clients/$TENANT"
ENV_FILE="$TENANT_DIR/.env"

if [ ! -d "$TENANT_DIR" ] || [ ! -f "$ENV_FILE" ]; then
  echo "❌ No existe '$TENANT_DIR' o falta '$ENV_FILE'."
  exit 1
fi

# Carga segura de variables del .env (soporta espacios y comentarios)
set -a
# shellcheck disable=SC1090
source "$ENV_FILE"
set +a

export TENANT_SLUG="${TENANT_SLUG:-$TENANT}"

COMPOSE_CMD=(docker compose --env-file "$ENV_FILE" -f docker-compose.base.yml -p "nc-$TENANT")

if [ "$FLAG" = "--dry-run" ]; then
  echo "🔍 Validando configuración para '$TENANT' (sin aplicar cambios)..."
  "${COMPOSE_CMD[@]}" config
  exit 0
fi

echo "======================================================"
echo "🚀 [VETCORE] Desplegando tenant: $TENANT (stack: nc-$TENANT)"
echo "======================================================"

if [ "$FLAG" = "--build" ]; then
  echo "🔨 Compilando imágenes base..."
  "${COMPOSE_CMD[@]}" build
fi

"${COMPOSE_CMD[@]}" up -d

echo "✅ Tenant '$TENANT' activo:"
echo "   • Backend : ${BACKEND_CONTAINER:-backend_${TENANT_SLUG}}"
echo "   • Web     : ${WEB_CONTAINER:-nc-web-${TENANT_SLUG}} (:${FRONTEND_PORT:-?})"
echo "   • Admin   : ${ADMIN_CONTAINER:-nc-admin-${TENANT_SLUG}} (:${ADMIN_PORT:-?})"
