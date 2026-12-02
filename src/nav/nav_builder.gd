class_name NavBuilder
extends Node3D
## La navegación de la isla: un NavigationRegion3D por tesela de TILE metros, horneadas
## en hilos aparte (NavigationServer3D.bake_from_source_geometry_data_async). Las
## teselas se conectan solas por los bordes (border_size + filter_baking_aabb).
##
## - Caminable: la tierra arriba del mar (los triángulos bajo el agua no entran).
## - Obstáculos: troncos de árboles y rocas grandes se recortan del piso
##   (proyecciones verticales), así el camino los rodea.
## - El agente: 0,4 m de radio, 1,7 m de alto, trepa 0,5 m, pendiente hasta 40°.
## Lo que arma la geometría de una tesela es puro (`tile_faces`, con tests).
## Cuando terminan todas, emite `baked` y Events.world_ready lo puede esperar.

signal baked

const TILE: float = 128.0
const BORDER: float = 3.0
const AGENT_RADIUS: float = 0.4
const AGENT_HEIGHT: float = 1.7
const MAX_CLIMB: float = 0.5
const MAX_SLOPE: float = 40.0
const CELL: float = 0.5
const CELL_H: float = 0.25

var terrain: TerrainData = null
var pending: int = 0
var tiles: int = 0
var bake_ms: int = 0
var _t0: int = 0

func build(t: TerrainData, plan: Dictionary) -> void:
	terrain = t
	for c in get_children(): c.queue_free()
	_t0 = Time.get_ticks_msec()
	var obstacles := obstacle_list(plan)
	var n := int(ceil(t.world_size() / TILE))
	for tz in n:
		for tx in n:
			var rect := Rect2(tx * TILE, tz * TILE, TILE, TILE)
			var faces := tile_faces(t, rect.grow(BORDER + CELL * 2.0))
			if faces.is_empty(): continue
			var src := NavigationMeshSourceGeometryData3D.new()
			src.add_faces(faces, Transform3D.IDENTITY)
			for ob in obstacles:
				var c: Vector3 = ob[0]
				if rect.grow(BORDER + 4.0).has_point(Vector2(c.x, c.z)):
					src.add_projected_obstruction(_ring(c, ob[1]), c.y - 1.0, 6.0, true)
			var nm := _navmesh(rect)
			var region := NavigationRegion3D.new()
			region.name = "Nav_%d_%d" % [tx, tz]
			add_child(region)
			pending += 1
			tiles += 1
			NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _on_tile_baked.bind(region, nm))
	if pending == 0: baked.emit()

func _on_tile_baked(region: NavigationRegion3D, nm: NavigationMesh) -> void:
	region.navigation_mesh = nm
	pending -= 1
	if pending == 0:
		bake_ms = Time.get_ticks_msec() - _t0
		baked.emit()

func _navmesh(rect: Rect2) -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.cell_size = CELL
	nm.cell_height = CELL_H
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = MAX_CLIMB
	nm.agent_max_slope = MAX_SLOPE
	nm.region_min_size = 4.0
	nm.edge_max_error = 1.3
	# Teselas que encajan: se hornea la tesela MÁS el borde y `border_size` saca ese borde.
	# Así los lados quedan justo en el límite, sin achicarse por el radio del agente, y
	# las vecinas se conectan. (Horneando solo la tesela, el borde se comía hacia adentro
	# y quedaban franjas de 6 m sin piso entre teselas.)
	nm.border_size = BORDER
	var g := rect.grow(BORDER)
	nm.filter_baking_aabb = AABB(Vector3(g.position.x, -50.0, g.position.y), Vector3(g.size.x, 200.0, g.size.y))
	return nm

## Triángulos del terreno dentro de `rect` que no están bajo el agua (pura, con tests).
static func tile_faces(t: TerrainData, rect: Rect2) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ix0 := maxi(int(floor(rect.position.x / t.cell)), 0)
	var iz0 := maxi(int(floor(rect.position.y / t.cell)), 0)
	var ix1 := mini(int(ceil(rect.end.x / t.cell)), t.size)
	var iz1 := mini(int(ceil(rect.end.y / t.cell)), t.size)
	var dry := t.sea_level + 0.15
	for iz in range(iz0, iz1):
		for ix in range(ix0, ix1):
			var a := Vector3(ix * t.cell, t.h_at(ix, iz), iz * t.cell)
			var b := Vector3((ix + 1) * t.cell, t.h_at(ix + 1, iz), iz * t.cell)
			var c := Vector3(ix * t.cell, t.h_at(ix, iz + 1), (iz + 1) * t.cell)
			var d := Vector3((ix + 1) * t.cell, t.h_at(ix + 1, iz + 1), (iz + 1) * t.cell)
			# Misma diagonal y mismo orden de vértices que TerrainView: el navmesh usa la
			# normal del triángulo para saber si es caminable (al revés, quedaba boca abajo).
			var tris: Array = [[a, b, d], [a, d, c]] if (ix + iz) % 2 == 0 else [[a, b, c], [b, d, c]]
			for tri in tris:
				if tri[0].y < dry or tri[1].y < dry or tri[2].y < dry: continue
				out.append(tri[0]); out.append(tri[1]); out.append(tri[2])
	return out

## Obstáculos del reparto: [centro, radio] para troncos de árbol y rocas grandes.
static func obstacle_list(plan: Dictionary) -> Array:
	var out: Array = []
	for kind in plan:
		var k := String(kind)
		var r := 0.0
		if k.begins_with("pine") or k.begins_with("oak") or k.begins_with("birch"): r = 0.45
		elif k.begins_with("roca") or k == "piedra_grande": r = 1.1
		else: continue
		for xf in plan[kind]:
			var s: float = (xf as Transform3D).basis.get_scale().x
			out.append([(xf as Transform3D).origin, r * (s if r > 1.0 else 1.0)])
	return out

static func _ring(c: Vector3, r: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 8:
		var a := TAU * i / 8.0
		pts.append(Vector3(c.x + cos(a) * r, c.y, c.z + sin(a) * r))
	return pts
