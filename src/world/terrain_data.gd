class_name TerrainData
extends RefCounted
## Las alturas de la isla en una grilla de (size + 1)² vértices, una cada `cell` metros.
## El mundo va de (0, 0) a (size·cell, size·cell); el mar está a `sea_level`.
## Lo leen el terreno, el agua, la vegetación, la navegación y la IA. Puro, con tests.

var size: int = 0                     ## celdas por lado
var cell: float = 2.0                 ## metros por celda
var sea_level: float = 0.0
var heights := PackedFloat32Array()   ## (size + 1)² alturas, fila por fila (z), columna (x)
var spawn := Vector3.ZERO             ## centro del claro del campamento
var landmarks: Dictionary = {}        ## nombre → Vector3 (por ejemplo "faro")

func _init(p_size: int = 0, p_cell: float = 2.0) -> void:
	size = p_size
	cell = p_cell
	if size > 0:
		heights.resize((size + 1) * (size + 1))

func world_size() -> float:
	return size * cell

func idx(ix: int, iz: int) -> int:
	return iz * (size + 1) + ix

func h_at(ix: int, iz: int) -> float:
	ix = clampi(ix, 0, size)
	iz = clampi(iz, 0, size)
	return heights[iz * (size + 1) + ix]

## Altura en un punto del mundo (bilineal). Fuera de la grilla: mar profundo.
func get_height(x: float, z: float) -> float:
	var fx := x / cell
	var fz := z / cell
	if fx < 0.0 or fz < 0.0 or fx > size or fz > size:
		return sea_level - 20.0
	var ix := mini(int(fx), size - 1)
	var iz := mini(int(fz), size - 1)
	var tx := fx - ix
	var tz := fz - iz
	var h00 := heights[iz * (size + 1) + ix]
	var h10 := heights[iz * (size + 1) + ix + 1]
	var h01 := heights[(iz + 1) * (size + 1) + ix]
	var h11 := heights[(iz + 1) * (size + 1) + ix + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

## Normal del terreno (diferencias centrales a una celda).
func normal_at(x: float, z: float) -> Vector3:
	var e := cell
	var dx := get_height(x + e, z) - get_height(x - e, z)
	var dz := get_height(x, z + e) - get_height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()

## Pendiente en grados (0 llano, 90 vertical).
func slope_deg(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))

func is_water(x: float, z: float) -> bool:
	return get_height(x, z) < sea_level

func point(x: float, z: float) -> Vector3:
	return Vector3(x, get_height(x, z), z)

## Fracción de la grilla que es tierra (para las pruebas y el balance).
func land_fraction() -> float:
	var n := 0
	for h in heights:
		if h >= sea_level: n += 1
	return float(n) / float(heights.size())

func max_height() -> float:
	var m := -INF
	for h in heights: m = maxf(m, h)
	return m
