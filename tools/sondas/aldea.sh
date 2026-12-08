#!/bin/bash
# La aldea entera (docs/ALDEANOS.md 5.25): el jugador emulado juega años y construye todo.
#   tools/sondas/aldea.sh <días> <modo:semilla> [modo:semilla…]
# modo: `aldea` (la partida orgánica: el primer año de siempre y la aldea desde el segundo) o `muestra`
# (la aldea de muestra: con manos y despensa de sobra). Todas en paralelo, sin ventana, sobre una copia
# quieta del árbol (así se puede seguir trabajando mientras corren). Con PASO FIJO (cada cuadro avanza un
# segundo de juego y no espera al reloj): rápido y, con la misma semilla, sale igual. RELOJ=1 corre como
# antes (30 cuadros por segundo de reloj: unos 6 minutos por año con poca gente y el doble con treinta).
# Deja $SALMAR_TMP/salmar_aldea/<modo>_<semilla>.{log,md} (sin SALMAR_TMP, en /tmp) y la partida guardada en su mejor momento (ranura
# «aldea» de user://salmar/sondas_<tag>, tag = las tres primeras letras del modo + _ + la semilla).
# EXTRA="mercado=1 …": opciones de más para partida_emulada (las mismas para todas las semillas).
# Las fotos: SALMAR_SONDAS=<tag> Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_aldea_fotos.gd
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
SRC=$(cd "$(dirname "$0")/../.." && pwd)
DIAS=$1; shift
FIJO=(--fixed-fps 30); PASO=(paso=fijo); if [ -n "$RELOJ" ]; then FIJO=(); PASO=(); fi
T=${SALMAR_TMP:-/tmp}   # en paralelo (varios agentes): cada uno con su SALMAR_TMP y su SALMAR_AGENTE
rsync -a --delete --exclude=.git --exclude=.claude "$SRC/" $T/salmar_ald/
cd $T/salmar_ald
OUT=$T/salmar_aldea; mkdir -p $OUT
"$G" --path . --headless --import > $OUT/import.log 2>&1
t0=$(date +%s)
for ms in "$@"; do
  modo=${ms%%:*}; sem=${ms##*:}; tag=${SALMAR_AGENTE:-}${modo:0:3}_$sem
  ( SALMAR_SONDAS=$tag perl -e 'alarm 9000; exec @ARGV' "$G" --headless "${FIJO[@]}" --path . --audio-driver Dummy -s tools/sondas/partida_emulada.gd -- semilla=$sem dias=$DIAS $modo=1 "${PASO[@]}" velocidad=30 ${EXTRA:-} > $OUT/${modo}_$sem.log 2>&1
    cp /tmp/salmar_sondas/reinicio/partida_$tag/registro.md $OUT/${modo}_$sem.md 2>/dev/null ) &
done
wait
echo "($# partidas de $DIAS días en $(( $(date +%s) - t0 )) s${RELOJ:+, con reloj})"
for ms in "$@"; do
  modo=${ms%%:*}; sem=${ms##*:}; f=$OUT/${modo}_$sem
  echo "== $modo $sem: $(grep -E '^PARTIDA' $f.log | sed 's/registro en.*//') · $(grep -E '^ALDEA:' $f.log) · $(grep -E '^ALDEA_HUELLA' $f.log)"
  echo "   errores de script: $(grep -c 'SCRIPT ERROR' $f.log) · $(grep -E '^ALDEA_MEJOR_DIA' $f.log)"
  awk -F'|' '/^\| [0-9]+ \(/{d=$2+0; if (d%7==0) printf "   día %d: gente%s raciones%s\n", d, $3, $5}' $f.md
done
echo ALDEA_LISTA
