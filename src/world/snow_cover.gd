class_name SnowCover
extends RefCounted
## La nieve y la escarcha encima de lo construido (paso 11a, panel 4 de
## docs/referencias/fase11/lena_11a.jpg): un `material_overlay` compartido
## (shaders/snow_overlay.gdshader) que blanquea lo que mira al cielo según la nieve y la helada
## de verdad (los globales de Weather). Lo usan SitesView (los edificios) y CampView (carpas,
## pozo y pilas). La casa sin leña con frío se pone escarchada con `set_cold`.

static var _mat: ShaderMaterial = null

## El material de la nieve (uno solo para todo lo construido).
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://src/world/shaders/snow_overlay.gdshader")
	return _mat

## Le pone la nieve encima a todas las mallas de `node`, menos a las que se nombran en `skip`
## (la luz de la ventana). Devuelve las mallas vestidas (para `set_cold`).
static func dress(node: Node3D, skip: PackedStringArray = PackedStringArray()) -> Array:
	var out: Array = []
	if node == null: return out
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in skip: continue
		(mi as MeshInstance3D).material_overlay = material()
		out.append(mi)
	return out

## Cuánta escarcha de casa fría (0 … 1) en esas mallas.
static func set_cold(meshes: Array, amount: float) -> void:
	for mi in meshes:
		if is_instance_valid(mi): (mi as GeometryInstance3D).set_instance_shader_parameter("cold", amount)

## Hacia dónde va la escarcha de una casa (puro): fría y sin leña, 1; si no, 0. Se acerca de a
## `step` por vez, para que no salte.
static func cold_toward(current: float, home_without_firewood: bool, air_c: float, below: float, step: float) -> float:
	var target := 1.0 if home_without_firewood and air_c < below else 0.0
	return move_toward(current, target, step)
