#!/bin/bash
# Las sondas convertidas a tiempo de juego (docs/ALDEANOS.md 5.26), con paso fijo: `--fixed-fps 30 … -- paso=fijo`.
# Cada cuadro avanza 1/30 s de juego y no espera al reloj; las esperas de la sonda cuentan cuadros
# (tools/sondas/reloj_sonda.gd), así verifican lo mismo que con reloj pero sin esperarlo.
# Uso: tools/sondas/sondas_fijo.sh [sonda …]   (sin nombres: las convertidas, las que usan reloj_sonda.gd)
# En paralelo con otros agentes: SALMAR_TMP=/tmp/salmar_agX SALMAR_AGENTE=agX_ tools/sondas/sondas_fijo.sh …
# Con RELOJ=1 corre las mismas con reloj real (para comparar tiempos y OK).
# De a cuatro (`xargs -P 4`, como lote.sh); cada línea trae el código de salida de Godot (`salida=`; 142 = el
# tope de 660 s de perl).
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/../.." || exit 1
T=${SALMAR_TMP:-/tmp}; OUT=${SONDAS_OUT:-$T/salmar_sondas_fijo}; mkdir -p $OUT   # SONDAS_OUT: otra carpeta (lote.sh)
MODO=fijo; if [ -n "$RELOJ" ]; then MODO=reloj; fi
LISTA=("$@")
if [ ${#LISTA[@]} -eq 0 ]; then
  LISTA=($(grep -l 'reloj_sonda.gd' tools/sondas/sonda_*.gd | sed 's#tools/sondas/sonda_##; s#\.gd##'))
fi
run_one() {
  s=$1; t=$(date +%s); log=$OUT/${MODO}_$s.log
  FIJO=(); PASO=(); if [ "$MODO" = fijo ]; then FIJO=(--fixed-fps 30); PASO=(paso=fijo); fi
  SALMAR_SONDAS=${SALMAR_AGENTE:-}${MODO}_$s perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 "${FIJO[@]}" -s tools/sondas/sonda_$s.gd -- semilla=1234 "${PASO[@]}" > $log 2>&1
  rc=$?
  echo "$s $MODO $(( $(date +%s) - t )) s salida=$rc oks=$(grep -c '^OK' $log) fallas=$(grep -c '^FALLA' $log) errores=$(grep -cE 'SCRIPT ERROR|Parse Error' $log) timeout=$(grep -c 'TIMEOUT' $log)"
}
export -f run_one; export G OUT MODO SALMAR_AGENTE
RES=$(mktemp "${TMPDIR:-/tmp}/sondas_fijo.XXXXXX")
printf '%s\n' "${LISTA[@]}" | xargs -P 4 -I{} bash -c 'run_one {}' | tee "$RES"
# Sale con 1 si alguna falló (fase 12 de Gemini: siempre salía con 0): una falla, un error, un TIMEOUT, Godot cortado
# (salida 142: el tope de 660 s) o una sonda con chequeos que no dio ningún OK (terminó antes de llegar a ellos).
bad=$(printf '%s\n' "${LISTA[@]}" | tools/sondas/sondas_mal.sh "$RES")
rm -f "$RES"
if [ -n "$bad" ]; then echo "SONDAS CON PROBLEMAS: $bad"; fi   # antes del marcador: quien espera el marcador ya tiene el veredicto
echo SONDAS_FIJO_LISTAS
[ -z "$bad" ]
