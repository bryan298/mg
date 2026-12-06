#!/bin/bash
# El lote de cierre: las pruebas (en paralelo), todas las sondas (de a cuatro, con ventana), la regresión de
# fotos y el rendimiento. Para cerrar una cola de cambios, no para cada cambio (eso: `tools/pruebas.sh <área>`
# y las sondas de lo tocado). Deja todo en /tmp/salmar_lote_cierre.
# Las sondas siguen atadas al reloj real (unos 18 minutos): pasarlas a tiempo de juego es lo que sigue (5.26).
G=${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}
cd "$(dirname "$0")/../.." || exit 1
OUT=/tmp/salmar_lote_cierre; rm -rf $OUT; mkdir -p $OUT
"$G" --path . --headless --import > $OUT/import.log 2>&1
tools/pruebas.sh | head -30
t0=$(date +%s)
ls tools/sondas/sonda_*.gd | sed 's#tools/sondas/sonda_##; s#\.gd##' | grep -v rendimiento > $OUT/lista.txt
run_one() { s=$1; perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_$s.gd -- semilla=1234 > $OUT/$s.log 2>&1; echo "$s fallas=$(grep -c '^FALLA' $OUT/$s.log) errores=$(grep -c 'SCRIPT ERROR' $OUT/$s.log) timeout=$(grep -c 'TIMEOUT' $OUT/$s.log) oks=$(grep -c '^OK' $OUT/$s.log)"; }
export -f run_one; export G OUT
cat $OUT/lista.txt | xargs -P 4 -I{} bash -c 'run_one {}' > $OUT/sondas.txt
echo "SONDAS ($(wc -l < $OUT/lista.txt | tr -d ' ')) en $(( $(date +%s) - t0 )) s"
grep -v "fallas=0 errores=0 timeout=0" $OUT/sondas.txt || echo "todas sin fallas"
tools/sondas/regresion.sh > $OUT/regresion.log 2>&1
echo "REGRESION: $(grep -E 'REGRESION [0-9]+ de' $OUT/regresion.log | tr '\n' ' ')"
SALMAR_GRAFICOS=alta perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_rendimiento.gd -- semilla=1234 > $OUT/rendimiento.log 2>&1
echo "RENDIMIENTO: $(grep -E 'RENDIMIENTO' $OUT/rendimiento.log | head -1)"
echo LOTE_CIERRE_LISTO
