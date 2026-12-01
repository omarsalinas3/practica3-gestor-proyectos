#!/usr/bin/env bash
# Analiza backend, frontend y base de datos con un SonarQube efimero (contenedor de servicio del trabajo),
# espera el Quality Gate y exporta las medidas y las incidencias. Equivale a las etapas "SonarQube Analysis"
# de los Jenkinsfile, pero en la nube y sin depender de un servidor local.
set -euo pipefail
URL=http://localhost:9000
VERSION_PLUGIN=5.5.0.6356

echo "Esperando a SonarQube..."
for _ in $(seq 1 100); do
  curl -s "$URL/api/system/status" | grep -q '"status":"UP"' && break
  sleep 5
done
curl -s "$URL/api/system/status" | grep -q '"status":"UP"' || { echo "SonarQube no arranco a tiempo"; exit 1; }

# El servidor vive solo durante este trabajo. Antes de usarlo se reemplaza la clave inicial del
# proveedor por una aleatoria que nunca se imprime (add-mask) y se genera un token de analisis.
NUEVA="$(openssl rand -hex 16)"; echo "::add-mask::$NUEVA"
curl -sf -u "admin:admin" -X POST "$URL/api/users/change_password" \
  --data-urlencode "login=admin" --data-urlencode "previousPassword=admin" --data-urlencode "password=$NUEVA"
TOKEN="$(curl -sf -u "admin:$NUEVA" -X POST "$URL/api/user_tokens/generate" -d "name=ci" | jq -r .token)"
echo "::add-mask::$TOKEN"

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
{
  echo "## SonarQube (servidor efimero en GitHub Actions)"
  echo "| Proyecto | Quality Gate | Cobertura | Bugs | Vulnerabilidades | Code smells | Lineas |"
  echo "|---|---|---|---|---|---|---|"
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
for key in Ejercicio5MyAPIGestor Ejercicio5Cliente BaseDatos-dbgestor; do
  curl -sf -u "$TOKEN:" "$URL/api/measures/component?component=$key&metricKeys=alert_status,coverage,bugs,vulnerabilities,code_smells,security_hotspots,ncloc,duplicated_lines_density,reliability_rating,security_rating,sqale_rating" > "reportes/sonarqube/$key-medidas.json"
  curl -sf -u "$TOKEN:" "$URL/api/issues/search?componentKeys=$key&resolved=false&ps=100" > "reportes/sonarqube/$key-incidencias.json"
  jq -r --arg k "$key" '(.component.measures | map({(.metric): .value}) | add) as $m | "| \($k) | \($m.alert_status // "-") | \($m.coverage // "-") % | \($m.bugs // "0") | \($m.vulnerabilities // "0") | \($m.code_smells // "0") | \($m.ncloc // "0") |"' \
    "reportes/sonarqube/$key-medidas.json" >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
done
echo "Analisis terminado"
