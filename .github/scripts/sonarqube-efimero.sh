#!/usr/bin/env bash
# Analiza backend, frontend y base de datos con un SonarQube efimero (contenedor de servicio del trabajo),
# espera el Quality Gate y exporta las medidas y las incidencias. Equivale a las etapas "SonarQube Analysis"
# de los Jenkinsfile, pero en la nube y sin depender de un servidor local.
set -euo pipefail
URL=http://localhost:9000
VERSION_PLUGIN=5.5.0.6356
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# Las credenciales viajan en archivos de configuracion de curl (no en la linea de comandos).
credenciales() { printf 'user = "%s:%s"\n' "$2" "$3" > "$TMP/$1.cfg"; }

# llamar <cfg> <metodo> <ruta> [argumentos de curl]: devuelve el cuerpo; si el codigo no es 2xx lo informa.
llamar() {
  local cfg="$1" metodo="$2" ruta="$3"; shift 3
  local salida="$TMP/respuesta.txt" codigo
  codigo="$(curl -s -o "$salida" -w '%{http_code}' -K "$TMP/$cfg.cfg" -X "$metodo" "$URL$ruta" "$@" || true)"
  if [ "${codigo:0:1}" != "2" ]; then
    echo "ERROR HTTP ${codigo:-000} en $metodo $ruta: $(head -c 400 "$salida" 2>/dev/null)" >&2
    return 1
  fi
  cat "$salida"
}

echo "Esperando a SonarQube..."
for _ in $(seq 1 100); do
  curl -s "$URL/api/system/status" | grep -q '"status":"UP"' && break
  sleep 5
done
curl -s "$URL/api/system/status" | grep -q '"status":"UP"' || { echo "SonarQube no arranco a tiempo"; exit 1; }
echo "SonarQube en linea: $(curl -s "$URL/api/system/status")"

# El servidor vive solo durante este trabajo. Antes de usarlo se reemplaza la clave inicial del
# proveedor por una aleatoria que nunca se imprime (add-mask) y se genera un token de analisis.
USUARIO_INICIAL=admin; CLAVE_INICIAL=admin
# SonarQube exige mayuscula, minuscula, digito y simbolo: se antepone un prefijo fijo a la parte aleatoria.
NUEVA="Aa1-$(openssl rand -hex 16)"; echo "::add-mask::$NUEVA"
credenciales inicial "$USUARIO_INICIAL" "$CLAVE_INICIAL"
llamar inicial POST /api/users/change_password \
  --data-urlencode "login=$USUARIO_INICIAL" --data-urlencode "previousPassword=$CLAVE_INICIAL" --data-urlencode "password=$NUEVA" > /dev/null
credenciales admin "$USUARIO_INICIAL" "$NUEVA"
TOKEN="$(llamar admin POST /api/user_tokens/generate -d name=ci | jq -r .token)"
echo "::add-mask::$TOKEN"
credenciales token "$TOKEN" ""

for dir in Ejercicio5MyAPIGestor Ejercicio5Cliente; do
  echo "=== Analisis de $dir"
  (cd "$dir" && mvn -B -ntp verify "org.sonarsource.scanner.maven:sonar-maven-plugin:$VERSION_PLUGIN:sonar" \
    -Dsonar.host.url="$URL" -Dsonar.token="$TOKEN" -Dsonar.qualitygate.wait=true -Dsonar.qualitygate.timeout=300)
done

echo "=== Analisis de la base de datos"
docker run --rm --network host -v "$PWD:/usr/src" sonarsource/sonar-scanner-cli \
  -Dsonar.projectKey=BaseDatos-dbgestor -Dsonar.projectName=BaseDatos-dbgestor -Dsonar.sources=database \
  -Dsonar.host.url="$URL" -Dsonar.token="$TOKEN" -Dsonar.qualitygate.wait=true

mkdir -p reportes/sonarqube
RESUMEN="${GITHUB_STEP_SUMMARY:-/dev/stdout}"
{
  echo "## SonarQube (servidor efimero en GitHub Actions)"
  echo "| Proyecto | Quality Gate | Cobertura | Bugs | Vulnerabilidades | Code smells | Lineas |"
  echo "|---|---|---|---|---|---|---|"
} >> "$RESUMEN"
for key in Ejercicio5MyAPIGestor Ejercicio5Cliente BaseDatos-dbgestor; do
  llamar token GET "/api/measures/component?component=$key&metricKeys=alert_status,coverage,bugs,vulnerabilities,code_smells,security_hotspots,ncloc,duplicated_lines_density,reliability_rating,security_rating,sqale_rating" > "reportes/sonarqube/$key-medidas.json"
  llamar token GET "/api/issues/search?componentKeys=$key&resolved=false&ps=100" > "reportes/sonarqube/$key-incidencias.json"
  jq -r --arg k "$key" '(.component.measures | map({(.metric): .value}) | add // {}) as $m | "| \($k) | \($m.alert_status // "-") | \($m.coverage // "-") % | \($m.bugs // "0") | \($m.vulnerabilities // "0") | \($m.code_smells // "0") | \($m.ncloc // "0") |"' \
    "reportes/sonarqube/$key-medidas.json" >> "$RESUMEN"
done
echo "Analisis terminado"
