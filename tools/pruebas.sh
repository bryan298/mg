#!/bin/bash
# Las pruebas (GUT), en paralelo: los archivos repartidos en N procesos (los más grandes primero, de a uno por
# grupo), cada uno con su propia carpeta de partidas (SALMAR_SONDAS=gut_k: no se pisan). Mismo resultado
# que una sola pasada, en una fracción del tiempo.
#   tools/pruebas.sh            → todas, en 6 procesos
#   N=4 tools/pruebas.sh        → en 4
#   tools/pruebas.sh lobos caza → solo los archivos cuyo nombre tenga "lobos" o "caza" (lo del área tocada)
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/.." || exit 1
N=${N:-6}
OUT=${SALMAR_TMP:-/tmp}/salmar_pruebas; rm -rf "$OUT"; mkdir -p "$OUT"
files=$(ls -S test/unit/test_*.gd test/integration/test_*.gd 2>/dev/null)
if [ $# -gt 0 ]; then
  pat=$(printf "|%s" "$@"); files=$(echo "$files" | grep -E "${pat:1}")
fi
total=$(echo "$files" | grep -c .)
[ "$total" -eq 0 ] && { echo "ningún archivo de prueba con ese nombre"; exit 1; }
[ "$total" -lt "$N" ] && N=$total
i=0
for f in $files; do k=$((i % N)); echo "res://$f" >> $OUT/grupo_$k.txt; i=$((i + 1)); done
t0=$(date +%s)
for k in $(seq 0 $((N - 1))); do
  list=$(paste -sd, $OUT/grupo_$k.txt)
  ( SALMAR_SONDAS=${SALMAR_AGENTE:-}gut_$k perl -e 'alarm 1500; exec @ARGV' "$G" --headless --path . --audio-driver Dummy -s addons/gut/gut_cmdln.gd -gexit -gdir= -gtest=$list > $OUT/g$k.log 2>&1 ) &
done
wait
sum() { grep -hE "^$1 " $OUT/g*.log | awk '{s += $NF} END {print s + 0}'; }
scripts=$(sum "Scripts"); tests=$(sum "Tests"); ok=$(sum "Passing Tests"); bad=$(sum "Failing Tests")
echo "PRUEBAS: $ok de $tests bien · $bad fallan · $scripts de $total archivos · $N procesos · $(( $(date +%s) - t0 )) s"
grep -hE "\[Failed\]|SCRIPT ERROR|Parse Error" -B1 -A2 $OUT/g*.log | head -40
[ "$bad" -eq 0 ] && [ "$scripts" -eq "$total" ] && [ "$ok" -eq "$tests" ] && ! grep -qE "SCRIPT ERROR|Parse Error" $OUT/g*.log
