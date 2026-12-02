extends Node3D
## Detalle del suelo de la isla: matas, helechos, flores y rocas (modelos de
## tools/blender/salmar_suelo.py).
##
## Dónde va cada cosa (lo que hace que un claro se lea como claro y un bosque como bosque):
##   - matas: en el BORDE del bosque (pocos árboles alrededor), no en el medio del pasto;
##   - helechos: ADENTRO del bosque, a la sombra;
##   - flores: en manchones de los claros (ruido), nunca bajo los árboles; solo en
##     primavera y verano;
##   - rocas: en laderas y en pedregales sueltos.
## Se dibuja por trozos de 64 m, cada uno con su distancia de visibilidad: con la
## cámara alta lo chico no se dibuja (un MultiMesh de toda la isla nunca se recorta).
## Construir despeja la planta como hace TreeManager con los árboles.

const DIR := "res://assets/ground/salmar/"
const CHUNK := 64.0

## pieza → [archivo, cantidad buscada, escala mínima, escala máxima, distancia de visibilidad, sombra]
const PIECES: Dictionary = {
	"mata_a":           ["mata_a.glb", 520, 0.8, 1.35, 320.0, true],
	"mata_b":           ["mata_b.glb", 480, 0.8, 1.4, 320.0, true],
	"helecho":          ["helecho.glb", 1500, 0.8, 1.5, 170.0, false],
	"flores_amarillas": ["flores_amarillas.glb", 1100, 1.6, 2.4, 160.0, false],
	"flores_blancas":   ["flores_blancas.glb", 1000, 1.6, 2.4, 160.0, false],
	"flores_violetas":  ["flores_violetas.glb", 800, 1.6, 2.4, 160.0, false],
	"roca_a":           ["roca_a.glb", 180, 0.6, 1.6, 380.0, true],
	"roca_b":           ["roca_b.glb", 110, 0.6, 1.5, 380.0, true],
	"roca_c":           ["roca_c.glb", 240, 0.5, 1.4, 300.0, true],
}
const FLOWERS: Array[String] = ["flores_amarillas", "flores_blancas", "flores_violetas"]

var _world: Node = null
var _meshes: Dictionary = {}
var _instances: Dictionary = {}     ## clave de trozo → Array de [mmi, índice, posición]
var _flower_nodes: Array[MultiMeshInstance3D] = []
var _season_timer: float = 0.0
var _last_season: int = -1
var placed_count: Dictionary = {}   ## pieza → cuántas quedaron (lo leen los tests y la consola)

func initialize(world: Node) -> void:
	_world = world
	for k in PIECES:
		var m := _load_mesh(DIR + PIECES[k][0])
		if m: _meshes[k] = m
	if _meshes.is_empty():
		push_warning("GroundDetail: faltan los modelos de assets/ground/salmar/")
		return
	var t0 := Time.get_ticks_msec()
	_scatter()
	print("[PERF] GroundDetail: %d ms %s" % [Time.get_ticks_msec() - t0, placed_count])
	_connect_clearing()

func _load_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path): return null
	var inst := (load(path) as PackedScene).instantiate()
	var found := inst.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	inst.queue_free()
	return mesh

# ── Reparto ────────────────────────────────────────────────────────────────

func _scatter() -> void:
	var td = _world.get_node_or_null("TreeDecoration")
	var trees: Array = []
	if td and "_island_tree_data" in td and td._island_tree_data.has(0):
		trees = td._island_tree_data[0]
	# Densidad de árboles en celdas de 6 m (para saber qué es bosque, borde o claro)
	var dens := {}
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for d in trees:
		var p: Vector3 = d["pos"]
		var key := Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
		dens[key] = int(dens.get(key, 0)) + 1
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var c: Vector3 = _world.get_center()
	if trees.is_empty():
		lo = Vector2(c.x - 180, c.z - 180); hi = Vector2(c.x + 180, c.z + 180)
	lo -= Vector2(30, 30); hi += Vector2(30, 30)

	var seed_base: int = int(_world.get("master_seed")) if _world.get("master_seed") != null else 1234
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base + 424242
	var meadow := FastNoiseLite.new()
	meadow.seed = seed_base + 99
	meadow.frequency = 0.035
	var scree := FastNoiseLite.new()
	scree.seed = seed_base + 177
	scree.frequency = 0.02

	var sea: float = float(_world.get("sea_level")) if _world.get("sea_level") != null else 0.0
	var max_h: float = float(_world.get("max_height")) * 0.4 if _world.get("max_height") != null else 60.0
	var buckets := {}   # pieza → Array de [pos, rot, escala]
	for k in _meshes: buckets[k] = []
	var want := {}
	for k in _meshes: want[k] = int(PIECES[k][1])

	var tries := 0
	while tries < 90000:
		tries += 1
		var x := rng.randf_range(lo.x, hi.x)
		var z := rng.randf_range(lo.y, hi.y)
		var h: float = _world.get_height(x, z)
		if h < sea + 1.1 or h > max_h: continue                 # fuera de la pleamar y de las cumbres
		if _world.has_method("is_lake_at") and _world.is_lake_at(x, z): continue
		var slope := absf(_world.get_height(x + 1.0, z) - _world.get_height(x - 1.0, z)) * 0.5 \
			+ absf(_world.get_height(x, z + 1.0) - _world.get_height(x, z - 1.0)) * 0.5
		var cell := Vector2i(floori(x / 6.0), floori(z / 6.0))
		var near := 0
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				near += int(dens.get(cell + Vector2i(dx, dz), 0))
		var here: int = int(dens.get(cell, 0))
		var piece := ""
		var sn := scree.get_noise_2d(x, z)
		# Las piedras se juntan: pedregales por ruido (más fácil en pendiente), no una
		# ladera entera salpicada pareja (así se veía con "toda pendiente > 0,45").
		if sn > 0.62 - clampf(slope, 0.0, 1.0) * 0.25 and rng.randf() < 0.6:
			piece = ["roca_a", "roca_b", "roca_c", "roca_c"][rng.randi() % 4]
		elif here >= 2 and slope < 0.4:
			piece = "helecho"                                       # adentro del bosque
		elif near >= 1 and here <= 1:
			piece = "mata_a" if rng.randf() < 0.5 else "mata_b"    # borde
		elif near == 0 and meadow.get_noise_2d(x, z) > 0.2 and slope < 0.35:
			piece = FLOWERS[rng.randi() % FLOWERS.size()]           # manchón de claro
		elif near == 0 and rng.randf() < 0.012:
			piece = "roca_c"                                        # piedra suelta en el pasto
		if piece == "" or not buckets.has(piece) or buckets[piece].size() >= want[piece]:
			continue
		var s := rng.randf_range(PIECES[piece][2], PIECES[piece][3])
		buckets[piece].append([Vector3(x, h - 0.03, z), rng.randf() * TAU, s])
		if piece in FLOWERS:
			# Las flores crecen en matas: unas cuantas más alrededor, de la misma especie.
			for k in rng.randi_range(4, 7):
				var fx := x + rng.randf_range(-1.6, 1.6)
				var fz := z + rng.randf_range(-1.6, 1.6)
				if buckets[piece].size() >= want[piece]: break
				var fh: float = _world.get_height(fx, fz)
				if fh < sea + 1.1: continue
				buckets[piece].append([Vector3(fx, fh - 0.03, fz), rng.randf() * TAU, rng.randf_range(PIECES[piece][2], PIECES[piece][3])])
		var done := true
		for k in buckets:
			if buckets[k].size() < want[k]: done = false; break
		if done: break

	for k in buckets:
		_build(k, buckets[k])
		placed_count[k] = buckets[k].size()

func _build(piece: String, items: Array) -> void:
	var by_chunk := {}
	for it in items:
		var p: Vector3 = it[0]
		var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
		if not by_chunk.has(key): by_chunk[key] = []
		by_chunk[key].append(it)
	var spec: Array = PIECES[piece]
	for key in by_chunk:
		var list: Array = by_chunk[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[piece]
		mm.instance_count = list.size()
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d_%d" % [piece, key.x, key.y]
		mmi.multimesh = mm
		mmi.visibility_range_end = spec[4]
		mmi.visibility_range_end_margin = 20.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if spec[5] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in list.size():
			var it: Array = list[i]
			var t := Transform3D(Basis(Vector3.UP, it[1]).scaled(Vector3.ONE * float(it[2])), it[0])
			mm.set_instance_transform(i, t)
			if not _instances.has(key): _instances[key] = []
			_instances[key].append([mmi, i, it[0]])
		add_child(mmi)
		if piece in FLOWERS:
			_flower_nodes.append(mmi)

# ── Desmonte al construir ─────────────────────────────────────────────────

func clear_area(center: Vector3, radius: float) -> int:
	var n := 0
	var r2 := radius * radius
	var k0 := Vector2i(floori((center.x - radius) / CHUNK), floori((center.z - radius) / CHUNK))
	var k1 := Vector2i(floori((center.x + radius) / CHUNK), floori((center.z + radius) / CHUNK))
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			for e in _instances.get(Vector2i(kx, kz), []):
				var p: Vector3 = e[2]
				if Vector2(p.x - center.x, p.z - center.z).length_squared() <= r2:
					(e[0] as MultiMeshInstance3D).multimesh.set_instance_transform(e[1], Transform3D(Basis().scaled(Vector3.ONE * 0.001), p))
					n += 1
	return n

func _radius_for(btype: String) -> float:
	var tm = get_node_or_null("/root/Main/TreeManager")
	var base := 3.5
	if tm and tm.get_script():
		# Las constantes no responden a `in`: se leen del mapa del script.
		var cr: Dictionary = tm.get_script().get_script_constant_map().get("CLEAR_RADIUS", {})
		base = float(cr.get(btype, 3.5))
	return maxf(base, 1.5) + 1.0     # un metro más: las matas no se meten en la pared

func _connect_clearing() -> void:
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else get_node_or_null("/root/Main/BuildingManager")
	if bm == null: return
	if bm.has_signal("construction_started"):
		bm.construction_started.connect(func(site): if site: clear_area(site.position, _radius_for(site.type)))
	if bm.has_signal("building_placed"):
		bm.building_placed.connect(func(b): if b: clear_area(b.position, _radius_for(b.type)))
	for b in bm.placed_buildings:
		clear_area(b.position, _radius_for(b.type))
	# Caminos: se despeja a lo largo del trazado (las flores atravesaban la tierra).
	var rp = get_node_or_null("/root/Main").find_child("RoadPlacement", true, false) if get_node_or_null("/root/Main") else null
	if rp:
		if rp.has_signal("road_confirmed"):
			rp.road_confirmed.connect(func(_pts): _clear_roads(rp))
		_clear_roads(rp)
	if "construction_sites" in bm:
		for s in bm.construction_sites:
			clear_area(s.position, _radius_for(s.type))

func _clear_roads(rp) -> void:
	if not ("placed_roads" in rp): return
	for r in rp.placed_roads:
		var pts: Array = r.get("smooth_points", [])
		var step := 0
		for p in pts:
			step += 1
			if step % 3 == 0 or step == pts.size():   # puntos cada ~1,2 m
				clear_area(p, 1.7)

# ── Estaciones: flores solo en primavera y verano ─────────────────────────

func _process(delta: float) -> void:
	_season_timer -= delta
	if _season_timer > 0.0: return
	_season_timer = 4.0
	var gm = get_node_or_null("/root/GameManager3D")
	if gm == null or not ("season" in gm): return
	var s: int = int(gm.season)
	if s == _last_season: return
	_last_season = s
	var show := s == 0 or s == 1
	for f in _flower_nodes:
		if is_instance_valid(f): f.visible = show
