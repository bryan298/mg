#!/bin/bash
# El lote de cierre: las pruebas (en paralelo), todas las sondas (de a cuatro, con ventana), la regresión de
# fotos y el rendimiento. Para cerrar una cola de cambios, no para cada cambio (eso: `tools/pruebas.sh <área>`
# y las sondas de lo tocado). Deja todo en /tmp/salmar_lote_cierre (con SALMAR_TMP, en $SALMAR_TMP/salmar_lote_cierre).
# Las sondas convertidas a tiempo de juego (las que usan reloj_sonda.gd: docs/ALDEANOS.md 5.28 y 5.29) corren
# con paso fijo (tools/sondas/sondas_fijo.sh); las demás (fotos, medir cuadros), con reloj como siempre. Todas
# en la misma fila de a cuatro: primero las de reloj (las largas) y atrás las de paso fijo, que llenan el final.
# RELOJ=1 tools/sondas/lote.sh: todas con reloj, como antes (unos 18 minutos las sondas).
# En paralelo con otros agentes: SALMAR_TMP=/tmp/salmar_agX SALMAR_AGENTE=agX_ tools/sondas/lote.sh
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/../.." || exit 1
OUT=${SALMAR_TMP:-/tmp}/salmar_lote_cierre; rm -rf "$OUT"; mkdir -p "$OUT"
AG=${SALMAR_AGENTE:-}   # con agente, cada Godot con su carpeta de partidas (SALMAR_SONDAS=<agente>lote_…)
env ${AG:+SALMAR_SONDAS=${AG}lote_import} "$G" --path . --headless --import > $OUT/import.log 2>&1
tools/pruebas.sh | head -30
t0=$(date +%s)
ls tools/sondas/sonda_*.gd | sed 's#tools/sondas/sonda_##; s#\.gd##' | grep -v rendimiento > $OUT/lista.txt
: > $OUT/fijo.txt
if [ -z "$RELOJ" ]; then
  grep -l 'reloj_sonda.gd' tools/sondas/sonda_*.gd | sed 's#tools/sondas/sonda_##; s#\.gd##' | grep -v rendimiento > $OUT/fijo.txt
fi
{ grep -vxF -f $OUT/fijo.txt $OUT/lista.txt; cat $OUT/fijo.txt; } > $OUT/fila.txt
run_one() {
  s=$1
  if grep -qxF "$s" $OUT/fijo.txt; then   # convertida: paso fijo (log en $OUT/fijo_<sonda>.log)
    SONDAS_OUT=$OUT tools/sondas/sondas_fijo.sh "$s" | grep -v -e SONDAS_FIJO_LISTAS -e '^SONDAS CON PROBLEMAS'; return
  fi
  env ${AG:+SALMAR_SONDAS=${AG}lote_$s} perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_$s.gd -- semilla=1234 > $OUT/$s.log 2>&1; rc=$?; echo "$s fallas=$(grep -c '^FALLA' $OUT/$s.log) errores=$(grep -cE 'SCRIPT ERROR|Parse Error' $OUT/$s.log) timeout=$(grep -c 'TIMEOUT' $OUT/$s.log) oks=$(grep -c '^OK' $OUT/$s.log) salida=$rc"
}
export -f run_one; export G OUT AG
cat $OUT/fila.txt | xargs -P 4 -I{} bash -c 'run_one {}' > $OUT/sondas.txt
echo "SONDAS ($(wc -l < $OUT/lista.txt | tr -d ' ')) en $(( $(date +%s) - t0 )) s · $(wc -l < $OUT/fijo.txt | tr -d ' ') con paso fijo"
# Bien = sin fallas, sin errores, sin TIMEOUT, Godot salió con 0 (142: la cortó el tope de 660 s; el revisor del 6-dic:
# una cortada sin líneas de falla salía como bien) y, si tiene chequeos, por lo menos un OK (fase 12 de Gemini).
bad=$(tools/sondas/sondas_mal.sh $OUT/sondas.txt < $OUT/fila.txt)
if [ -n "$bad" ]; then echo "SONDAS CON PROBLEMAS: $bad"; else echo "todas sin fallas"; fi
env ${AG:+SALMAR_SONDAS=${AG}lote_regresion} tools/sondas/regresion.sh > $OUT/regresion.log 2>&1
echo "REGRESION: $(grep -E 'REGRESION [0-9]+ de' $OUT/regresion.log | tr '\n' ' ')"
env ${AG:+SALMAR_SONDAS=${AG}lote_rendimiento} SALMAR_GRAFICOS=alta perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_rendimiento.gd -- semilla=1234 > $OUT/rendimiento.log 2>&1
echo "RENDIMIENTO: $(grep -E 'RENDIMIENTO' $OUT/rendimiento.log | head -1)"
echo LOTE_CIERRE_LISTO
