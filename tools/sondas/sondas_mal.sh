#!/bin/bash
# Las sondas que salieron mal, en una línea (nada si todas bien). Uso: `sondas_mal.sh <resultados> < <lista de sondas>`.
# <resultados>: las líneas de sondas_fijo.sh o de lote.sh ("<sonda> … salida=N oks=N fallas=N errores=N timeout=N", en
# cualquier orden). Mal: con fallas, errores o TIMEOUT, con Godot cortado o con salida distinta de 0, sin ningún OK siendo
# una sonda con chequeos (`_check(`; las de fotos y las de medir no tienen), o sin línea (la cortaron antes del eco).
# La usan sondas_fijo.sh y lote.sh (fase 12 de Gemini).
cd "$(dirname "$0")/../.." || exit 1
res=${1:-/dev/null}
out=()
while read -r s; do
  [ -z "$s" ] && continue
  line=$(grep -m1 "^$s " "$res")
  if [ -z "$line" ]; then out+=("$s(sin_linea)"); continue; fi
  num() { echo "$line" | grep -oE "$1=[0-9]+" | head -1 | cut -d= -f2; }
  f=$(num fallas); e=$(num errores); t=$(num timeout); o=$(num oks); rc=$(num salida)
  why=""
  [ "${f:-0}" != 0 ] && why="$why fallas=$f"
  [ "${e:-0}" != 0 ] && why="$why errores=$e"
  [ "${t:-0}" != 0 ] && why="$why timeout"
  [ "${rc:-0}" != 0 ] && why="$why salida=$rc"
  [ "${o:-0}" = 0 ] && [ -f "tools/sondas/sonda_$s.gd" ] && grep -q '_check(' "tools/sondas/sonda_$s.gd" && why="$why sin_OK"
  [ -n "$why" ] && out+=("$s($(echo $why | tr ' ' ','))")
done
echo "${out[*]}"
