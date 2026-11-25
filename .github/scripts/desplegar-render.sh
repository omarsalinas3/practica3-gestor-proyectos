#!/usr/bin/env bash
# Lanza un despliegue en Render por su API y espera a que quede en linea.
# Uso: desplegar-render.sh <serviceId> <nombre>     (requiere la variable RENDER_API_KEY)
set -euo pipefail
ID="${1:?id del servicio}"; NOMBRE="${2:?nombre}"
: "${RENDER_API_KEY:?Define el secreto RENDER_API_KEY}"
API="https://api.render.com/v1/services/$ID/deploys"
auth=(-H "Authorization: Bearer $RENDER_API_KEY" -H "Accept: application/json")

respuesta=$(curl -sf "${auth[@]}" -H "Content-Type: application/json" -X POST "$API" -d '{}')
deploy=$(echo "$respuesta" | jq -r '.id')
echo "Despliegue de $NOMBRE iniciado: $deploy"

for _ in $(seq 1 90); do
  estado=$(curl -sf "${auth[@]}" "$API/$deploy" | jq -r '.status')
  echo "  $NOMBRE: $estado"
  case "$estado" in
    live) echo "### $NOMBRE desplegado ($deploy)" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; exit 0 ;;
    build_failed|update_failed|canceled|pre_deploy_failed|deactivated) echo "Fallo el despliegue de $NOMBRE: $estado"; exit 1 ;;
  esac
  sleep 10
done
echo "Tiempo de espera agotado para $NOMBRE"; exit 1
