#!/usr/bin/env bash
# Simulacro de incidente en el entorno local: detiene el backend, mide cuanto tardan en dispararse
# las alertas, comprueba el comportamiento del frontend, recupera el servicio y confirma la resolucion.
# Requiere la aplicacion y el monitoreo levantados. Deja la bitacora y las capturas en docs/evidencias/incidente/.
set -u
cd "$(dirname "$0")/.."
OUT=docs/evidencias/incidente; mkdir -p "$OUT"; LOG="$OUT/bitacora-simulacro.txt"; : > "$LOG"
EDGE="C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
ahora() { date '+%Y-%m-%d %H:%M:%S'; }
anota() { echo "$(ahora)  $*" | tee -a "$LOG"; }
alertas() { curl -s --max-time 8 http://localhost:9090/api/v1/alerts | grep -oE '"alertname":"[A-Za-z0-9]+"[^}]*"servicio":"[a-z]+"[^}]*\}[^}]*"state":"[a-z]+"' ; }
disparadas() { curl -s --max-time 8 "http://localhost:9090/api/v1/query?query=count(ALERTS%7Balertstate%3D%22firing%22%2Centorno%3D%22local%22%7D)" | grep -oE '"value":\[[0-9.]+,"[0-9]+"' | grep -oE '"[0-9]+"$' | tr -d '"'; }
captura() { # archivo url ancho alto
  local t; t=$(mktemp -d)
  "$EDGE" --headless=new --disable-gpu --user-data-dir="$t" --window-size="$3,$4" --virtual-time-budget=25000 \
    --screenshot="$(pwd -W)/$OUT/$1" "$2" >/dev/null 2>&1; anota "captura guardada: $1"; }
espera() { # condicion(">=1" | "0") segundos_max
  local ini; ini=$(date +%s)
  while true; do
    n=$(disparadas); n=${n:-0}
    if { [ "$1" = ">=1" ] && [ "$n" -ge 1 ]; } || { [ "$1" = "0" ] && [ "$n" -eq 0 ]; }; then echo $(( $(date +%s) - ini )); return 0; fi
    [ $(( $(date +%s) - ini )) -ge "$2" ] && { echo "-1"; return 1; }
    sleep 5
  done; }

anota "SIMULACRO DE INCIDENTE: caida del backend (entorno local)"
anota "alertas locales activas antes de empezar: $(disparadas || echo 0)"
anota "ACCION: docker stop gestor-backend"
docker stop gestor-backend >/dev/null
anota "frontend ante la caida: POST /consultarProyectos -> $(curl -s --max-time 20 -w ' [HTTP %{http_code}]' -X POST http://localhost:9080/consultarProyectos)"
t=$(espera ">=1" 240); anota "DETECCION: primera alerta disparada a los ${t} s"
n=0; until [ "${n:-0}" -ge 2 ] || [ $n -gt 40 ]; do n=$(disparadas); sleep 5; [ "${n:-0}" -ge 2 ] && break; n=$(( ${n:-0} )); c=$(( ${c:-0} + 1 )); [ $c -gt 24 ] && break; done
curl -s --max-time 8 http://localhost:9090/api/v1/alerts > "$OUT/alertas-durante-la-caida.json"
anota "alertas disparadas: $(disparadas)  ->  $(grep -oE '"alertname":"[A-Za-z0-9]+"' "$OUT/alertas-durante-la-caida.json" | cut -d'"' -f4 | sort | uniq -c | tr '\n' ' ')"
captura alertmanager-backend-caido.png "http://localhost:9093/#/alerts" 1500 900
captura grafana-backend-caido.png "http://localhost:3000/d/gestor-observabilidad?orgId=1&from=now-10m&to=now&var-entorno=local&kiosk" 1600 2900
anota "DIAGNOSTICO: 'docker ps' muestra gestor-backend -> $(docker ps -a --filter name=gestor-backend --format '{{.Status}}')"
anota "CORRECCION: docker start gestor-backend"
docker start gestor-backend >/dev/null
ini=$(date +%s); until [ "$(docker inspect -f '{{.State.Health.Status}}' gestor-backend)" = "healthy" ]; do sleep 3; [ $(( $(date +%s) - ini )) -ge 150 ] && break; done
anota "RECUPERACION: backend healthy en $(( $(date +%s) - ini )) s"
anota "verificacion: POST /consultarProyectos -> HTTP $(curl -s -o /dev/null --max-time 20 -w '%{http_code}' -X POST http://localhost:9080/consultarProyectos)"
t=$(espera "0" 420); anota "RESOLUCION: sin alertas locales activas ${t} s despues de la recuperacion"
captura grafana-recuperado.png "http://localhost:3000/d/gestor-observabilidad?orgId=1&from=now-15m&to=now&var-entorno=local&kiosk" 1600 2900
anota "FIN DEL SIMULACRO"
