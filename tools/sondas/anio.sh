#!/bin/bash
# El año emulado, rápido y repetible (docs/ALDEANOS.md 5.26): varias semillas en paralelo, sin ventana y con
# PASO FIJO (cada cuadro avanza un segundo de juego y no espera al reloj: un año en un minuto, y con la
# misma semilla sale igual), sobre una copia quieta del árbol.
#   tools/sondas/anio.sh [días] [semillas…] [-- opciones del jugador]
#   tools/sondas/anio.sh                      → 28 días, semillas 1234 77 314 4242, siembra=1 caza=1 caminos=1
#   tools/sondas/anio.sh 56 1234 77 -- aldea=1
# Deja $SALMAR_TMP/salmar_anio/<semilla>.{log,md} (sin SALMAR_TMP, en /tmp). Con RELOJ=1 corre como antes (30 cuadros por segundo de reloj).
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
SRC=$(cd "$(dirname "$0")/../.." && pwd)
DIAS=28; SEMS=(); OPTS=()
if [[ "$1" =~ ^[0-9]+$ ]]; then DIAS=$1; shift; fi
while [ $# -gt 0 ] && [ "$1" != "--" ]; do SEMS+=("$1"); shift; done
[ "$1" = "--" ] && shift
OPTS=("$@")
[ ${#SEMS[@]} -eq 0 ] && SEMS=(1234 77 314 4242)
[ ${#OPTS[@]} -eq 0 ] && OPTS=(siembra=1 caza=1 caminos=1)
FIJO=(--fixed-fps 30); PASO=(paso=fijo); if [ -n "$RELOJ" ]; then FIJO=(); PASO=(); fi
T=${SALMAR_TMP:-/tmp}   # en paralelo (varios agentes): cada uno con su SALMAR_TMP y su SALMAR_AGENTE
rsync -a --delete --exclude=.git --exclude=.claude "$SRC/" $T/salmar_anio_src/
cd $T/salmar_anio_src
OUT=$T/salmar_anio; rm -rf "$OUT"; mkdir -p "$OUT"
"$G" --path . --headless --import > $OUT/import.log 2>&1
t0=$(date +%s)
for sem in "${SEMS[@]}"; do
  ( SALMAR_SONDAS=${SALMAR_AGENTE:-}anio_$sem perl -e 'alarm 3000; exec @ARGV' "$G" --headless "${FIJO[@]}" --path . --audio-driver Dummy -s tools/sondas/partida_emulada.gd -- semilla=$sem dias=$DIAS "${OPTS[@]}" "${PASO[@]}" velocidad=30 > $OUT/$sem.log 2>&1
    cp /tmp/salmar_sondas/reinicio/partida_${SALMAR_AGENTE:-}anio_$sem/registro.md $OUT/$sem.md 2>/dev/null ) &
done
wait
echo "(${#SEMS[@]} partidas de $DIAS días en $(( $(date +%s) - t0 )) s${RELOJ:+, con reloj})"
for sem in "${SEMS[@]}"; do
  f=$OUT/$sem
  last=$(awk -F'|' '/^\| [0-9]+ \(/{l=$0} END{print l}' $f.md)
  echo "== $sem: $(grep -E '^PARTIDA' $f.log | sed 's/ · registro en.*//') · gente $(echo "$last" | awk -F'|' '{print $3+0}') · raciones $(echo "$last" | awk -F'|' '{print $5+0}') $(grep -E '^ALDEA:' $f.log) $(grep -E '^CORTE' $f.log)"
  awk '/^## Muertes/{f=1;next} /^## /{f=0} f && /^- /' $f.md | grep -oE ", de [^(]+\(" | sed 's/ ($//; s/^, de //; s/las heridas: //' | sort | uniq -c | sort -rn | head -4 | sed 's/^/   † /'
  awk '/^## Fallas/{f=1;next} f && /^- /' $f.md | head -3 | cut -c1-150 | sed 's/^/   ! /'
done
grep -l "SCRIPT ERROR" $OUT/*.log 2>/dev/null
echo ANIO_LISTO
