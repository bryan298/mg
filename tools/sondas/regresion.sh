#!/bin/bash
# Corre la sonda de estaciones y compara sus fotos con la base guardada
# (tools/sondas/base/). Uso, desde la raíz del proyecto:
#   tools/sondas/regresion.sh            compara
#   tools/sondas/regresion.sh guardar    rehace la base (después de un cambio buscado)
set -e
G="${GODOT:-$HOME/Documents/React/herramientas_salmar/Godot.app/Contents/MacOS/Godot}"
B="${BLENDER:-$(ls -d /Applications/Blender*.app | head -1)/Contents/MacOS/Blender}"
MODO="${1:-comparar}"
# La base de fotos es de calidad alta: esta sonda pide los gráficos de verdad (las demás corren en
# baja y con tope de 30, para no saturar la máquina: GraphicsSettings.apply)
SALMAR_GRAFICOS=alta "$G" --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_estaciones.gd -- semilla=1234 2>&1 | grep -E "^FOTO|TIMEOUT" | cut -c1-60
for d in estaciones; do
	"$B" -b --python tools/sondas/regresion.py -- "$MODO" "/tmp/salmar_sondas/reinicio/$d" "tools/sondas/base/$d" 2>&1 | grep REGRESION
done
