#!/usr/bin/env bash
# Resume los hallazgos de Semgrep y detiene el pipeline si hay alguno de severidad ERROR.
# Uso: resumen-semgrep.sh <reporte.json>
f="$1"
total=$(jq '.results | length' "$f")
errores=$(jq '[.results[] | select(.extra.severity=="ERROR")] | length' "$f")
{
  echo "## Semgrep: $total hallazgos ($errores de severidad ERROR)"
  if [ "$total" -gt 0 ]; then
    echo "| Severidad | Regla | Archivo | Linea |"; echo "|---|---|---|---|"
    jq -r '.results[] | "| \(.extra.severity) | \(.check_id | split(".") | .[-1]) | \(.path) | \(.start.line) |"' "$f"
  fi
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
[ "$errores" -eq 0 ]
