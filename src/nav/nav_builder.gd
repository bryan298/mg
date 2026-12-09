class_name NavBuilder
extends Node3D
## La navegación de la isla: un NavigationRegion3D por tesela de TILE metros, horneadas
## en hilos aparte (NavigationServer3D.bake_from_source_geometry_data_async). Las
## teselas se conectan solas por los bordes (border_size + filter_baking_aabb).
##
## - Caminable: la tierra arriba del mar (los triángulos bajo el agua no entran).
## - Obstáculos: troncos de árboles y rocas grandes se recortan del piso
##   (proyecciones verticales), así el camino los rodea.
## - El agente: 0,5 m de radio, 1,75 m de alto, trepa 0,5 m, pendiente hasta 40°. Radio y
##   alto son múltiplos exactos de la grilla (CELL, CELL_H): con 0,4 y 1,7 Godot los subía
##   igual a 0,5 y 1,75 y avisaba 42 veces por cada horneado.
## - Aristas que encajan: el servidor junta las aristas de polígonos vecinos por su lugar
##   (en celdas de `merge_key_size`: 5 mm, navigation/3d/merge_rasterizer_cell_scale = 0.01
##   en project.godot; con 0,5 m dos aristas distintas caían en la misma celda). Recast deja
##   muy de vez en cuando polígonos encimados (en una ladera o en la costa); `drop_overlaps`
##   los saca al terminar cada tesela, así ninguna arista la comparten más de dos polígonos.
## - El detalle de alturas va cada 6 m (detail_sample_distance 12 celdas): menos polígonos y
##   menos triángulos torcidos; el piso de la malla puede apartarse del terreno unos
##   centímetros, así que quien camine toma la altura del terreno, no la de la malla.
## Lo que arma la geometría de una tesela es puro (`tile_faces`, con tests), igual que lo que
## limpia (`overlapping_polygons`). Cuando terminan todas, emite `baked` y Events.world_ready
## lo puede esperar.
## Lo que cambia después (un árbol talado, una obra nueva: pasos 9.1 y 9.2) se vuelve a hornear
## solo en su tesela (`remove_obstacles_at`, `add_obstacle`), en otro hilo, juntando los
## cambios de REBAKE_DELAY s: veinte árboles talados seguidos son un horneado, no veinte.
## Un obstáculo entra en toda tesela cuya área de horneado toca su EXTENSIÓN (`extent_of`), no su centro:
## con el centro y un margen fijo de 7 m, el muro del fondo de un cementerio grande (8,1 m de medio largo)
## con el centro a 7,5 m de la costura quedaba sin recortar en la tesela de al lado, y la malla lo cruzaba.

signal baked

const TILE: float = 128.0
const BORDER: float = 3.0
const AGENT_RADIUS: float = 0.5   ## 1 celda
const AGENT_HEIGHT: float = 1.75  ## 7 celdas de alto
const MAX_CLIMB: float = 0.5
const MAX_SLOPE: float = 40.0
const CELL: float = 0.5
const CELL_H: float = 0.25
const OB_PAD: float = BORDER + CELL * 2.0   ## un obstáculo entra en una tesela si su extensión toca la tesela más esto: el borde que se hornea (BORDER, filter_baking_aabb) y dos celdas de holgura, como tile_faces

var terrain: TerrainData = null
var _tiles := {}               ## Vector2i (tesela) → RID de su región
var _qp := NavigationPathQueryParameters3D.new()
var _qr := NavigationPathQueryResult3D.new()
const QUERY_MARGIN: float = 16.0   ## m de más alrededor del inicio y el destino al buscar un camino
var pending: int = 0
var tiles: int = 0
var bake_ms: int = 0
var dropped: int = 0      ## polígonos encimados que sacó drop_overlaps (en todas las teselas)
var _t0: int = 0
var _building := false         ## adentro de build(): todavía se están pidiendo teselas
var _obstacles: Array = []     ## [centro, radio] de todo lo que se recorta (para volver a hornear);
                               ## las rocas con forma: [centro, radio, centro de la huella, hx, hz, giro]
var footprints := {}           ## la huella de cada modelo de roca (VegetationView.footprints)
var _regions := {}             ## Vector2i (tesela) → su NavigationRegion3D
var _dirty := {}               ## tesela → s que faltan para volver a hornearla
var _baking := {}              ## tesela → true mientras se hornea de nuevo
var _synced_after := -1        ## la iteración del mapa en que se puso la última malla horneada: el mapa la toma en la siguiente
var rebakes: int = 0           ## cuántas veces se volvió a hornear una tesela (sondas)
const REBAKE_DELAY: float = 1.5

## `extra`: obstáculos que no salen de la vegetación (los hitos: ruina, naufragio, el
## campamento). `skip`: lugares de la vegetación que ya no están (lo talado de una partida
## cargada): sus obstáculos no se recortan.
func build(t: TerrainData, plan: Dictionary, extra: Array = [], skip: Array = []) -> void:
	terrain = t
	for c in get_children(): c.queue_free()
	_tiles.clear()
	_regions.clear()
	_dirty.clear()
	_baking.clear()
	_t0 = Time.get_ticks_msec()
	_building = true
	var obstacles := prune(obstacle_list(plan, footprints) + extra, skip)
	_obstacles = obstacles
	var bins := bin_obstacles(obstacles)   # la extensión de cada obstáculo, una vez: cada tesela recorre solo los suyos
	var n := int(ceil(t.world_size() / TILE))
	for tz in n:
		for tx in n:
			var rect := Rect2(tx * TILE, tz * TILE, TILE, TILE)
			var faces := tile_faces(t, rect.grow(BORDER + CELL * 2.0))
			if faces.is_empty(): continue
			var src := NavigationMeshSourceGeometryData3D.new()
			src.add_faces(faces, Transform3D.IDENTITY)
			for ob in bins.get(Vector2i(tx, tz), []):
				src.add_projected_obstruction(shape_of(ob), (ob[0] as Vector3).y - 1.0, 6.0, true)
			var nm := _navmesh(rect)
			var region := NavigationRegion3D.new()
			region.name = "Nav_%d_%d" % [tx, tz]
			add_child(region)
			_tiles[Vector2i(tx, tz)] = region.get_rid()
			_regions[Vector2i(tx, tz)] = region
			pending += 1
			tiles += 1
			if SimStep.FIXED:
				# Con paso fijo nada de la navegación corre en hilos (un hilo termina cuando quiere el reloj real y
				# la partida deja de salir igual): ni el horneado, ni cada región al tomar su malla, ni el mapa
				NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
				NavigationServer3D.bake_from_source_geometry_data(nm, src, _on_tile_baked.bind(region, nm))
			else: NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _on_tile_baked.bind(region, nm))
	if SimStep.FIXED: NavigationServer3D.map_set_use_async_iterations(get_world_3d().navigation_map, false)
	_building = false
	if pending == 0: _all_baked()

func _on_tile_baked(region: NavigationRegion3D, nm: NavigationMesh) -> void:
	dropped += drop_overlaps(nm, merge_key_size())
	region.navigation_mesh = nm
	pending -= 1
	if pending == 0 and not _building: _all_baked()   # (con paso fijo cada tesela termina adentro de build: se avisa una vez, al final)

func _all_baked() -> void:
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
	nm.edge_max_error = 1.0          # ≤ 1 para teselas: con más, los contornos vecinos se cruzan
	nm.detail_sample_distance = 12.0
	# Teselas que encajan: se hornea la tesela MÁS el borde y `border_size` saca ese borde.
	# Así los lados quedan justo en el límite, sin achicarse por el radio del agente, y
	# las vecinas se conectan. (Horneando solo la tesela, el borde se comía hacia adentro
	# y quedaban franjas de 6 m sin piso entre teselas.)
	nm.border_size = BORDER
	var g := rect.grow(BORDER)
	nm.filter_baking_aabb = AABB(Vector3(g.position.x, -50.0, g.position.y), Vector3(g.size.x, 200.0, g.size.y))
	return nm

## El tamaño de celda con el que el servidor junta las aristas (como en el servidor:
## celda del mapa × merge_rasterizer_cell_scale).
static func merge_key_size() -> Vector3:
	var s: float = ProjectSettings.get_setting("navigation/3d/merge_rasterizer_cell_scale", 1.0)
	var cs: float = ProjectSettings.get_setting("navigation/3d/default_cell_size", CELL)
	var ch: float = ProjectSettings.get_setting("navigation/3d/default_cell_height", CELL_H)
	return Vector3(cs * s, ch * s, cs * s)

## Saca de una malla horneada los polígonos encimados (ver `overlapping_polygons`).
## Devuelve cuántos sacó.
static func drop_overlaps(nm: NavigationMesh, key: Vector3) -> int:
	var polys: Array = []
	for i in nm.get_polygon_count(): polys.append(nm.get_polygon(i))
	var drop := overlapping_polygons(nm.get_vertices(), polys, key)
	if drop.is_empty(): return 0
	nm.clear_polygons()
	for i in polys.size():
		if not drop.has(i): nm.add_polygon(polys[i])
	return drop.size()

## Los polígonos que sobran (pura, con tests). El servidor arma las conexiones por arista y
## una arista sirve para dos polígonos, uno de cada lado; si la comparten más, avisa ("More
## than 2 edges tried to occupy the same map rasterization space") y esas quedan sueltas.
## Pasa cuando Recast deja polígonos encimados. Por cada arista con más de dos: de cada lado
## se queda el polígono de más área; los demás, los chatos (sin lado) y los que repiten la
## arista (doblados sobre sí mismos) se van. Lo que se pierde son astillas de centímetros.
## `key`: el tamaño de celda con que se juntan los vértices (merge_key_size).
static func overlapping_polygons(verts: PackedVector3Array, polys: Array, key: Vector3) -> Dictionary:
	var users := {}
	var ends := {}
	for i in polys.size():
		var p: PackedInt32Array = polys[i]
		for j in p.size():
			var va: Vector3 = verts[p[j]]
			var vb: Vector3 = verts[p[(j + 1) % p.size()]]
			var ka := _point_key(va, key)
			var kb := _point_key(vb, key)
			var k := [ka, kb] if ka < kb else [kb, ka]
			if users.has(k):
				users[k].append(i)
			else:
				users[k] = [i]
				ends[k] = [va, vb]
	var drop := {}
	for k in users:
		var us: Array = users[k]
		if us.size() <= 2: continue
		var a: Vector3 = ends[k][0]
		var d := Vector2(ends[k][1].x - a.x, ends[k][1].z - a.z)
		var sides := {1: [], -1: []}
		var seen := {}
		for i in us:
			if seen.has(i):
				drop[i] = true          # la misma arista dos veces: doblado sobre sí mismo
				continue
			seen[i] = true
			var c := _centroid_xz(verts, polys[i])
			var off := (d.x * (c.y - a.z) - d.y * (c.x - a.x)) / maxf(d.length(), 0.0001)
			if absf(off) < 0.005: drop[i] = true   # chato: ni de un lado ni del otro
			else: sides[1 if off > 0.0 else -1].append(i)
		for s in sides:
			var g: Array = sides[s].filter(func(i): return not drop.has(i))
			if g.size() < 2: continue
			var best: int = g[0]
			for i in g:
				if _area_xz(verts, polys[i]) > _area_xz(verts, polys[best]): best = i
			for i in g:
				if i != best: drop[i] = true
	return drop

static func _point_key(p: Vector3, key: Vector3) -> Vector3i:
	return Vector3i(int(floor(p.x / key.x)), int(floor(p.y / key.y)), int(floor(p.z / key.z)))

static func _centroid_xz(verts: PackedVector3Array, p: PackedInt32Array) -> Vector2:
	var c := Vector2.ZERO
	for i in p: c += Vector2(verts[i].x, verts[i].z)
	return c / maxf(p.size(), 1)

static func _area_xz(verts: PackedVector3Array, p: PackedInt32Array) -> float:
	var s := 0.0
	for j in p.size():
		var a: Vector3 = verts[p[j]]
		var b: Vector3 = verts[p[(j + 1) % p.size()]]
		s += a.x * b.z - b.x * a.z
	return absf(s) * 0.5

## Un camino de `from` a `to` por la malla. Godot busca en qué polígono caen el inicio y el
## destino recorriendo TODA la malla (29.000 polígonos: ~0,7 ms cada búsqueda, el 90 % del costo
## de un camino). Acá se consulta solo con las teselas entre los dos, con QUERY_MARGIN de más
## (25 veces más rápido, el mismo camino); si así no llega (un lago obliga a rodear por fuera,
## o el destino está en el agua), se prueba con la malla entera y queda el que llega más cerca.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var p := _query(from, to, regions_between(from, to, QUERY_MARGIN))
	if _end_gap(p, to) > 0.5:
		var full := _query(from, to, [])
		if _end_gap(full, to) < _end_gap(p, to) - 0.25: p = full
	return p

## Las regiones (teselas) que tocan el rectángulo entre dos puntos, con `margin` de más.
func regions_between(a: Vector3, b: Vector3, margin: float) -> Array[RID]:
	var out: Array[RID] = []
	var x0 := int(floor((minf(a.x, b.x) - margin) / TILE))
	var x1 := int(floor((maxf(a.x, b.x) + margin) / TILE))
	var z0 := int(floor((minf(a.z, b.z) - margin) / TILE))
	var z1 := int(floor((maxf(a.z, b.z) + margin) / TILE))
	for tz in range(z0, z1 + 1):
		for tx in range(x0, x1 + 1):
			var k := Vector2i(tx, tz)
			if _tiles.has(k): out.append(_tiles[k])
	return out

func _query(from: Vector3, to: Vector3, regions: Array[RID]) -> PackedVector3Array:
	_qp.map = get_world_3d().navigation_map
	_qp.start_position = from
	_qp.target_position = to
	_qp.included_regions = regions
	NavigationServer3D.query_path(_qp, _qr)
	return _qr.get_path()

## Qué tan lejos del destino (horizontal) termina un camino; sin camino, lejísimos.
static func _end_gap(p: PackedVector3Array, to: Vector3) -> float:
	if p.is_empty(): return INF
	var e := p[p.size() - 1]
	return Vector2(e.x, e.z).distance_to(Vector2(to.x, to.z))

## Triángulos del terreno dentro de `rect` que no están bajo el agua (pura, con tests).
static func tile_faces(t: TerrainData, rect: Rect2) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ix0 := maxi(int(floor(rect.position.x / t.cell)), 0)
	var iz0 := maxi(int(floor(rect.position.y / t.cell)), 0)
	var ix1 := mini(int(ceil(rect.end.x / t.cell)), t.size)
	var iz1 := mini(int(ceil(rect.end.y / t.cell)), t.size)
	for iz in range(iz0, iz1):
		for ix in range(ix0, ix1):
			var a := Vector3(ix * t.cell, t.h_at(ix, iz), iz * t.cell)
			var b := Vector3((ix + 1) * t.cell, t.h_at(ix + 1, iz), iz * t.cell)
			var c := Vector3(ix * t.cell, t.h_at(ix, iz + 1), (iz + 1) * t.cell)
			var d := Vector3((ix + 1) * t.cell, t.h_at(ix + 1, iz + 1), (iz + 1) * t.cell)
			# Seco = sobre el agua que lo cubre (el mar o un lago), con un margen
			var dry := maxf(maxf(t.water_level_v(ix, iz), t.water_level_v(ix + 1, iz)),
				maxf(t.water_level_v(ix, iz + 1), t.water_level_v(ix + 1, iz + 1))) + 0.15
			# Misma diagonal y mismo orden de vértices que TerrainView: el navmesh usa la
			# normal del triángulo para saber si es caminable (al revés, quedaba boca abajo).
			var tris: Array = [[a, b, d], [a, d, c]] if (ix + iz) % 2 == 0 else [[a, b, c], [b, d, c]]
			for tri in tris:
				if tri[0].y < dry or tri[1].y < dry or tri[2].y < dry: continue
				out.append(tri[0]); out.append(tri[1]); out.append(tri[2])
	return out

## Obstáculos del reparto: [centro, radio] para troncos de árbol y rocas grandes.
## Obstáculos de la vegetación: [centro, radio]. Los troncos de los árboles tienen radio
## fijo (la copa no estorba); las rocas, menhires y tocones crecen con su escala; un
## tronco caído son tres círculos a lo largo (el modelo va a lo largo de Z, 2,85 m).
## Las rocas con huella van con su forma (una elipse girada, más Harvest.ROCK_PAD para que el
## cuerpo no se meta en la piedra): el círculo de 1,1 × escala dejaba hasta 2 m de pasto libre
## alrededor de una piedra grande, y el que la picaba quedaba lejos.
static func obstacle_list(plan: Dictionary, footprints: Dictionary = {}) -> Array:
	var out: Array = []
	for kind in plan:
		var k := String(kind)
		var r := 0.0
		var scaled := true
		if k.begins_with("pine") or k.begins_with("oak") or k.begins_with("birch"):
			r = 0.45
			scaled = false
		elif k.begins_with("roca") or k == "piedra_grande": r = 1.1
		elif k == "menhir": r = 0.55
		elif k == "tocon": r = 0.5
		elif k == "tronco_caido": r = 0.35
		else: continue
		for xf in plan[kind]:
			var x := xf as Transform3D
			var s: float = x.basis.get_scale().x
			var rr := r * (s if scaled else 1.0)
			if footprints.has(kind) and r == 1.1:
				var sh := Harvest.rock_shape(x, footprints[kind])
				var pad := Harvest.ROCK_PAD
				out.append([x.origin, float(sh.r) + pad, sh.c, float(sh.hx) + pad, float(sh.hz) + pad, float(sh.yaw)])
			elif k == "tronco_caido":
				var along := x.basis.z.normalized() * 1.05 * s
				for j in [-1, 0, 1]: out.append([x.origin + along * j, rr])
			else:
				out.append([x.origin, rr])
	return out

## Los obstáculos sin los que están en `positions` (a menos de 0,3 m de su centro: lo talado).
## Los que saca van a `removed`, si se pasa.
static func prune(obstacles: Array, positions: Array, removed: Array = []) -> Array:
	if positions.is_empty(): return obstacles
	var out: Array = []
	for ob in obstacles:
		var c: Vector3 = ob[0]
		var hit := false
		for q in positions:
			if Vector2(c.x - (q as Vector3).x, c.z - (q as Vector3).z).length() < 0.3:
				hit = true
				break
		if hit: removed.append(ob)
		else: out.append(ob)
	return out

## Saca los obstáculos de ese lugar (un árbol talado, una roca picada) y vuelve a hornear su
## tesela dentro de un rato.
func remove_obstacles_at(pos: Vector3) -> void:
	var gone: Array = []
	_obstacles = prune(_obstacles, [pos], gone)
	for ob in gone: _mark_dirty(ob)

## Saca UN obstáculo, el que es igual a `ob` (centro, medidas y giro), no todo lo que esté cerca: dos tramos de muro
## pueden tener el mismo centro (un trazo que se cruza a sí mismo; el revisor del 7-dic).
func remove_obstacle_entry(ob: Array) -> void:
	for i in _obstacles.size():
		var o: Array = _obstacles[i]
		if o.size() != ob.size() or Vector2((o[0] as Vector3).x - (ob[0] as Vector3).x, (o[0] as Vector3).z - (ob[0] as Vector3).z).length() > 0.01: continue
		if o.size() >= 6 and (absf(float(o[3]) - float(ob[3])) > 0.01 or absf(float(o[4]) - float(ob[4])) > 0.01 or absf(wrapf(float(o[5]) - float(ob[5]), -PI, PI)) > 0.001): continue
		_obstacles.remove_at(i)
		_mark_dirty(o)
		return

## ¿Hay un obstáculo en ese lugar? (a menos de 0,3 m de su centro, como prune)
func has_obstacle_at(pos: Vector3) -> bool:
	for ob in _obstacles:
		var c: Vector3 = ob[0]
		if Vector2(c.x - pos.x, c.z - pos.z).length() < 0.3: return true
	return false

## Un obstáculo nuevo (una obra): se recorta en su tesela dentro de un rato.
func add_obstacle(pos: Vector3, r: float) -> void:
	add_obstacle_entry([pos, r])

## Lo mismo con la forma entera ([centro, radio] o con su elipse o su caja: shape_of).
func add_obstacle_entry(ob: Array) -> void:
	_obstacles.append(ob)
	_mark_dirty(ob)

## ¿Sin recortes pendientes? (lo que se agregó o se taló ya está en la malla: los bueyes lo esperan
## para pedir el camino al corral recién terminado, 10·3). La malla nueva se pone en la región, pero
## el mapa la toma recién en su siguiente iteración: hasta entonces un camino sale con la vieja.
func idle() -> bool:
	if not _dirty.is_empty() or not _baking.is_empty(): return false
	return _synced_after < 0 or NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map) > _synced_after

## Las teselas que toca la extensión del obstáculo (las mismas en que lo recortan build y _rebake), para hornearlas de nuevo.
func _mark_dirty(ob: Array) -> void:
	for k in tiles_touching(extent_of(ob)):
		if _regions.has(k): _dirty[k] = REBAKE_DELAY

func _process(delta: float) -> void:
	if _dirty.is_empty() or pending > 0: return
	for k in _dirty.keys():
		if _baking.has(k): continue
		_dirty[k] -= delta
		if _dirty[k] > 0.0: continue
		_dirty.erase(k)
		_rebake(k)

func _rebake(k: Vector2i) -> void:
	var rect := Rect2(k.x * TILE, k.y * TILE, TILE, TILE)
	var faces := tile_faces(terrain, rect.grow(BORDER + CELL * 2.0))
	if faces.is_empty(): return
	var src := NavigationMeshSourceGeometryData3D.new()
	src.add_faces(faces, Transform3D.IDENTITY)
	for ob in tile_obstacles(_obstacles, k):
		src.add_projected_obstruction(shape_of(ob), (ob[0] as Vector3).y - 1.0, 6.0, true)
	_baking[k] = true
	var nm := _navmesh(rect)
	var done := func():
		dropped += drop_overlaps(nm, merge_key_size())
		var region: NavigationRegion3D = _regions.get(k)
		if region: region.navigation_mesh = nm
		_synced_after = NavigationServer3D.map_get_iteration_id(get_world_3d().navigation_map)
		_baking.erase(k)
		rebakes += 1
	if SimStep.FIXED: NavigationServer3D.bake_from_source_geometry_data(nm, src, done)   # con paso fijo, en este mismo cuadro: un hilo termina cuando quiere el reloj real
	else: NavigationServer3D.bake_from_source_geometry_data_async(nm, src, done)

## El contorno que se recorta (puro): la elipse girada de una roca con huella, el rectángulo
## girado de una casa ("caja"), si no un círculo.
static func shape_of(ob: Array) -> PackedVector3Array:
	if ob.size() < 6: return _ring(ob[0], ob[1])
	var c: Vector3 = ob[2]
	var b := Basis(Vector3.UP, float(ob[5]))
	var pts := PackedVector3Array()
	if ob.size() >= 7 and ob[6] == "caja":
		for q in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
			var w := b * Vector3(q.x * float(ob[3]), 0.0, q.z * float(ob[4]))
			pts.append(Vector3(c.x + w.x, ob[0].y, c.z + w.z))
		return pts
	for i in 12:
		var a := TAU * i / 12.0
		var q := b * Vector3(cos(a) * float(ob[3]), 0.0, sin(a) * float(ob[4]))
		pts.append(Vector3(c.x + q.x, ob[0].y, c.z + q.z))
	return pts

## Lo que tapa un obstáculo en el plano (puro): el rectángulo XZ (x, z) que contiene todo su contorno (shape_of),
## sin armarlo. El anillo, alrededor de ob[0]; la caja y la elipse, alrededor de ob[2] (en una roca con huella no
## es ob[0]) con sus medios largos girados: exacto para la caja, de más para la elipse (no cambia nada: el
## recorte es el contorno, esto solo decide en qué teselas entra).
static func extent_of(ob: Array) -> Rect2:
	if ob.size() < 6:
		var c0: Vector3 = ob[0]
		var r := float(ob[1])
		return Rect2(c0.x - r, c0.z - r, r * 2.0, r * 2.0)
	var c: Vector3 = ob[2]
	var co := absf(cos(float(ob[5])))
	var si := absf(sin(float(ob[5])))
	var ex := co * float(ob[3]) + si * float(ob[4])
	var ez := si * float(ob[3]) + co * float(ob[4])
	return Rect2(c.x - ex, c.z - ez, ex * 2.0, ez * 2.0)

## El área de la tesela `k` en la que un obstáculo cuenta (puro): la tesela con OB_PAD alrededor.
static func bake_area(k: Vector2i) -> Rect2:
	return Rect2(k.x * TILE, k.y * TILE, TILE, TILE).grow(OB_PAD)

## Las teselas (existan o no) cuya área (bake_area) toca la extensión `e` (puro). Se prueban las del
## rango de `e` y una más de cada lado, con la misma cuenta que tile_obstacles.
static func tiles_touching(e: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for tz in range(int(floor((e.position.y - OB_PAD) / TILE)) - 1, int(floor((e.end.y + OB_PAD) / TILE)) + 2):
		for tx in range(int(floor((e.position.x - OB_PAD) / TILE)) - 1, int(floor((e.end.x + OB_PAD) / TILE)) + 2):
			var k := Vector2i(tx, tz)
			if bake_area(k).intersects(e, true): out.append(k)
	return out

## Los obstáculos que entran en el horneado de la tesela `k`, en su orden (puro; lo usa _rebake).
static func tile_obstacles(obstacles: Array, k: Vector2i) -> Array:
	var area := bake_area(k)
	var out: Array = []
	for ob in obstacles:
		if area.intersects(extent_of(ob), true): out.append(ob)
	return out

## Lo mismo para todas las teselas de una vez (puro; lo usa build): tesela → sus obstáculos, en su orden.
## La extensión de cada obstáculo se calcula una sola vez.
static func bin_obstacles(obstacles: Array) -> Dictionary:
	var bins := {}
	for ob in obstacles:
		for k in tiles_touching(extent_of(ob)):
			if bins.has(k): bins[k].append(ob)
			else: bins[k] = [ob]
	return bins

static func _ring(c: Vector3, r: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 8:
		var a := TAU * i / 8.0
		pts.append(Vector3(c.x + cos(a) * r, c.y, c.z + sin(a) * r))
	return pts
