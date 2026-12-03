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
## Capas por vértice (mismo largo que `heights`), 0 … 1: "cliff" (costa alta de roca,
## la pone IslandGenerator), "forest" (densidad del bosque, VegetationPlanner) y las del
## suelo, de SoilPlanner: "fertility", "groundwater" (el agua de abajo, para los pozos) y
## "salt" (la sal del mar en el suelo; un pozo con sal da agua salobre).
## TerrainView pasa "cliff" y "forest" al shader en el color de vértice.
var layers: Dictionary = {}
## Lagos de agua dulce (LakePlanner): cada uno con su centro, forma y nivel. Su agua está
## en la capa "water_level" (el nivel del agua sobre cada vértice: el mar o el lago).
var lakes: Array = []
## El suelo como se ve (la malla facetada): ver TerrainFacets. Lo arma IslandGenerator al final.
var facets: TerrainFacets = null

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

## La altura del SUELO DIBUJADO en un punto: donde se apoya todo lo que está parado (gente,
## árboles, rocas, pasto, hitos). Sin facetas (pruebas chicas), la superficie lisa.
func ground_height(x: float, z: float) -> float:
	if facets == null: return get_height(x, z)
	var y := facets.height_at(x, z)
	return get_height(x, z) if is_nan(y) else y

## La normal de la cara del suelo dibujado (para asentar rocas y troncos).
func ground_normal(x: float, z: float) -> Vector3:
	return facets.normal_at(x, z) if facets else normal_at(x, z)

## Normal del terreno (diferencias centrales a una celda).
func normal_at(x: float, z: float) -> Vector3:
	var e := cell
	var dx := get_height(x + e, z) - get_height(x - e, z)
	var dz := get_height(x, z + e) - get_height(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()

## Pendiente en grados (0 llano, 90 vertical).
func slope_deg(x: float, z: float) -> float:
	return rad_to_deg(acos(clampf(normal_at(x, z).y, -1.0, 1.0)))

## Valor de una capa en un punto (bilineal); 0 si la capa no existe.
func layer_at(name: String, x: float, z: float) -> float:
	if not layers.has(name): return 0.0
	var L: PackedFloat32Array = layers[name]
	var fx := clampf(x / cell, 0.0, size)
	var fz := clampf(z / cell, 0.0, size)
	var ix := mini(int(fx), size - 1)
	var iz := mini(int(fz), size - 1)
	var tx := fx - ix
	var tz := fz - iz
	var n := size + 1
	return lerpf(lerpf(L[iz * n + ix], L[iz * n + ix + 1], tx), lerpf(L[(iz + 1) * n + ix], L[(iz + 1) * n + ix + 1], tx), tz)

## El suelo en un punto: {fertility, groundwater, salt}, cada uno 0 … 1 (ver SoilPlanner).
func soil_at(x: float, z: float) -> Dictionary:
	return {"fertility": layer_at("fertility", x, z), "groundwater": layer_at("groundwater", x, z),
		"salt": layer_at("salt", x, z)}

## El nivel del agua en un punto: el del mar, o el de un lago donde lo hay.
func water_level_at(x: float, z: float) -> float:
	if not layers.has("water_level"): return sea_level
	return layer_at("water_level", x, z)

## Nivel del agua sobre un vértice de la grilla.
func water_level_v(ix: int, iz: int) -> float:
	if not layers.has("water_level"): return sea_level
	var L: PackedFloat32Array = layers["water_level"]
	return L[idx(clampi(ix, 0, size), clampi(iz, 0, size))]

## ¿Agua (mar o lago)?
func is_water(x: float, z: float) -> bool:
	return get_height(x, z) < water_level_at(x, z)

## ¿Agua dulce?
func is_lake(x: float, z: float) -> bool:
	return layer_at("lake", x, z) > 0.0 and get_height(x, z) < water_level_at(x, z) and water_level_at(x, z) > sea_level + 0.1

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
