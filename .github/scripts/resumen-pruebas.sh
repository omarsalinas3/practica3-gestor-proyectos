#!/usr/bin/env bash
# Escribe en el resumen de la ejecucion las pruebas (Surefire) y la cobertura (JaCoCo) de un servicio.
# Uso: resumen-pruebas.sh <carpeta> <nombre>
dir="$1"; nombre="$2"
sum() { cat "$dir"/target/surefire-reports/TEST-*.xml 2>/dev/null | grep '<testsuite ' | grep -oE " $1=\"[0-9]+\"" | grep -oE '[0-9]+' | awk '{s+=$1} END{print s+0}'; }
{
  echo "## $nombre"
  echo "| Pruebas | Fallas | Errores | Omitidas |"
  echo "|---|---|---|---|"
  echo "| $(sum tests) | $(sum failures) | $(sum errors) | $(sum skipped) |"
  csv="$dir/target/site/jacoco/jacoco.csv"
  if [ -f "$csv" ]; then
    awk -F, 'NR>1{im+=$4;ic+=$5;bm+=$6;bc+=$7;lm+=$8;lc+=$9;mm+=$12;mc+=$13}
      END{print "\n| Cobertura | % |\n|---|---|"
          printf "| Instrucciones | %.1f |\n| Ramas | %.1f |\n| Lineas | %.1f |\n| Metodos | %.1f |\n",
          100*ic/(ic+im), (bc+bm)?100*bc/(bc+bm):100, 100*lc/(lc+lm), 100*mc/(mc+mm)}' "$csv"
  fi
} >> "${GITHUB_STEP_SUMMARY:-/dev/stdout}"
