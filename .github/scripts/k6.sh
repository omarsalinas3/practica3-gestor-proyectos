#!/usr/bin/env bash
# Ejecuta un escenario de k6 (validaciones | carga | estres) contra las URL indicadas y deja los reportes.
# Uso: k6.sh <escenario> <url_frontend> <url_backend>
set -euo pipefail
ESCENARIO="${1:?escenario}"; FRONT="${2:?url frontend}"; API="${3:?url backend}"
if [[ ! "$ESCENARIO" =~ ^(validaciones|carga|estres)$ ]]; then
  echo "escenario no valido: $ESCENARIO"; exit 1
fi
mkdir -p rendimiento/resultados && chmod 777 rendimiento/resultados

# Los servicios gratuitos pueden estar dormidos: se despiertan antes de medir.
for url in "$API/actuator/health" "$FRONT/actuator/health"; do
  curl -s -o /dev/null --retry 12 --retry-delay 10 --retry-all-errors --max-time 90 "$url" || true
done

set +e
docker run --rm -v "$PWD/rendimiento:/r" \
  -e K6_WEB_DASHBOARD=true -e "K6_WEB_DASHBOARD_EXPORT=/r/resultados/$ESCENARIO.html" \
  grafana/k6 run --quiet --summary-export="/r/resultados/$ESCENARIO.json" \
  -e BASE_URL="$FRONT" -e API_URL="$API" -e METRICS_TOKEN="${METRICS_TOKEN:-}" \
  -e VUS="${VUS:-5}" -e MAX_VUS="${MAX_VUS:-10}" -e DURACION="${DURACION:-2m}" -e P95_MS="${P95_MS:-3000}" \
  "/r/k6/$ESCENARIO.js" 2>&1 | tee "rendimiento/resultados/$ESCENARIO.txt"
estado=${PIPESTATUS[0]}
set -e

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  { echo "## k6: $ESCENARIO"; echo '```'; sed -n '/THRESHOLDS/,$p' "rendimiento/resultados/$ESCENARIO.txt" | head -80; echo '```'; } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$estado"
