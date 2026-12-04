class_name SoilView
extends RefCounted
## Las capas del suelo pintadas sobre el terreno (y sobre el pasto): la fertilidad o el agua
## de abajo, como las capas de Manor Lords y Farthest Frontier. Por ahora las prende el panel
## de pruebas (F8); la interfaz (módulo 13) les va a poner teclas.
##
## Va por uniformes globales (ver docs/ARQUITECTURA.md): `global_soil_tex` (rojo = fertilidad,
## verde = agua de abajo, azul = sal; una muestra cada 4 m), `global_soil_map` (de metros a
## coordenadas de la textura) y `global_soil_view` (qué se pinta: NONE, FERTILITY, WATER).

enum { NONE, FERTILITY, WATER, WELL }
## WELL (10c): la de poner un pozo, suave: solo se tiñe donde hay agua (y violeta lo salobre)
const NAMES := {NONE: "Nada", FERTILITY: "Fertilidad", WATER: "Agua de pozo", WELL: "Dónde cavar un pozo"}
const STRIDE_M: float = 4.0   ## metros entre muestras de la textura

static var view: int = NONE   ## lo que se ve ahora

## Arma la textura con las capas del suelo de `t` y la publica (el mundo, al armarse).
static func publish(t: TerrainData) -> void:
	var stride := maxi(1, int(round(STRIDE_M / t.cell)))
	var n := t.size / stride + 1
	var f: PackedFloat32Array = t.layers["fertility"]
	var w: PackedFloat32Array = t.layers["groundwater"]
	var s: PackedFloat32Array = t.layers["salt"]
	var bytes := PackedByteArray()
	bytes.resize(n * n * 3)
	var m := t.size + 1
	for iz in n:
		for ix in n:
			var i := (iz * stride) * m + ix * stride
			var o := (iz * n + ix) * 3
			bytes[o] = int(f[i] * 255.0)
			bytes[o + 1] = int(w[i] * 255.0)
			bytes[o + 2] = int(s[i] * 255.0)
	var tex := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGB8, bytes))
	var step := stride * t.cell
	RenderingServer.global_shader_parameter_set("global_soil_tex", tex)
	# Muestra k (en k·step metros) cae en el centro del píxel k: uv = x / (step·n) + 0.5 / n
	RenderingServer.global_shader_parameter_set("global_soil_map", Vector2(1.0 / (step * n), 0.5 / n))
	show(view)

## Qué capa se pinta (NONE la apaga).
static func show(kind: int) -> void:
	view = kind
	RenderingServer.global_shader_parameter_set("global_soil_view", float(kind))
