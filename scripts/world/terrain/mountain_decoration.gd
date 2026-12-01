extends Node3D
## ═══════════════════════════════════════════════════════════════════
##  MountainDecoration — Acentos de montaña (Estilizado)
##
##  Piedras low-poly procedimentales con variaciones de forma, shading plano
##  por vértices, y un toque de nieve en altitud. Pinos alpinos más densos.
## ═══════════════════════════════════════════════════════════════════

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Piedras")
@export_range(10, 300) var rock_count: int = 150
@export var rock_spacing: float = 3.0

@export_group("Pinos Alpinos")
@export_range(3, 100) var pine_count: int = 40
@export var pine_spacing: float = 5.0

@export_group("Zonas")
@export var rock_zone_min: float = 0.36
@export var treeline_min: float = 0.32
@export var treeline_max: float = 0.46

@export_group("Streaming")
@export var stream_distance: float = 400.0

## Pinos propios de Salmar (antes los de Kenney: 1 m de alto y hojas turquesa, que en
## las laderas se veían como arbolitos celestes). El modelo mide 2,8–3,6 m: con la
## escala de abajo quedan pinos achaparrados de 1,5 a 6 m.
const PINE_A := "res://assets/trees/salmar/pine_small.glb"
const PINE_B := "res://assets/trees/salmar/pine_medium.glb"
const PINE_MODEL_SCALE := 0.55

var _terrain: Node
var _spawned := false
var _base_seed: int = 0

var _island_data: Dictionary = {}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}

var _stream_timer: float = 0.0
const STREAM_CHECK_INTERVAL: float = 1.0
var _gen_thread: Thread = null
var _gen_pending: Dictionary = {}
var _gen_ready: Array[int] = []
var _gen_mutex: Mutex = Mutex.new()

var _heightmap_ref: PackedFloat32Array = PackedFloat32Array()
var _hw_cache: int = 0
var _grid_size_cache: int = 0
var _cell_size_cache: float = 1.0
var _sea_level_cache: float = 0.0
var _max_height_cache: float = 28.0
var _relief_scale_cache: float = 1.0

var _rock_meshes: Array[Mesh] = []
var _pine_meshes: Array[Mesh] = []

# ══════════════════════════════════════════════════════════════════
func _ready() -> void:
	var wg = get_node_or_null(terrain_path)
	if wg and wg.has_signal("generation_complete"):
		if wg._heights.is_empty():
			await wg.generation_complete
	await get_tree().process_frame
	_initialize()

func _initialize() -> void:
	if _spawned: return
	_terrain = get_node_or_null(terrain_path)
	if _terrain == null: return
	if not _terrain.has_method("get_cell_height"): return

	_base_seed = decoration_seed
	if _base_seed == 0:
		if _terrain and "master_seed" in _terrain:
			_base_seed = _terrain.master_seed + 55555
		else:
			_base_seed = randi()

	_heightmap_ref = _terrain._heights
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level
	_max_height_cache = _terrain.max_height
	_relief_scale_cache = _terrain.relief_scale

	_build_rock_meshes()
	_load_pine_meshes()

	var _t_mtn := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] MountainDecoration island0: %d ms" % (Time.get_ticks_msec() - _t_mtn))
	_spawned = true

# ══════════════════════════════════════════════════════════════════
#  Meshes
# ══════════════════════════════════════════════════════════════════

func _build_rock_meshes() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 1.0, 1.0) # El color se da por vértice
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	
	# Varias formas de piedras usando esferas de muy baja resolución de-indexadas
	# para obtener normales planas y sombras facetadas (estilo Low Poly auténtico)
	var shapes = [
		{"r": 0.25, "h": 0.20, "rad": 5, "ring": 2}, # Chata simple
		{"r": 0.30, "h": 0.25, "rad": 6, "ring": 3}, # Redondeada lowpoly
		{"r": 0.20, "h": 0.35, "rad": 4, "ring": 2}, # Puntiaguda o cristal
		{"r": 0.35, "h": 0.15, "rad": 7, "ring": 1}  # Laja plana
	]
	
	_rock_meshes.clear()
	for s in shapes:
		var sphere := SphereMesh.new()
		sphere.radius = s["r"]
		sphere.height = s["h"]
		sphere.radial_segments = s["rad"]
		sphere.rings = s["ring"]
		
		# Proceso para crear shading plano
		var st := SurfaceTool.new()
		st.create_from(sphere, 0)
		st.deindex()
		st.generate_normals() # Genera normales por cara, no suaves
		var mesh := st.commit()
		mesh.surface_set_material(0, mat)
		_rock_meshes.append(mesh)

func _load_pine_meshes() -> void:
	_pine_meshes.clear()
	for path in [PINE_A, PINE_B]:
		if ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed:
				var inst := packed.instantiate()
				var m := _find_mesh_recursive(inst)
				if m: _pine_meshes.append(m)
				inst.queue_free()

func _find_mesh_recursive(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	for child in node.get_children():
		var r := _find_mesh_recursive(child)
		if r != null: return r
	return null

# ══════════════════════════════════════════════════════════════════
#  Heightmap
# ══════════════════════════════════════════════════════════════════

func _get_h(x: int, z: int) -> float:
	if _hw_cache <= 0: return -10.0
	var idx: int = z * _hw_cache + x
	if idx < 0 or idx >= _heightmap_ref.size(): return -10.0
	return _heightmap_ref[idx]

func _get_slope(gx: int, gz: int) -> float:
	var cs: float = _cell_size_cache
	var sx := absf(_get_h(gx + 1, gz) - _get_h(gx - 1, gz)) / (2.0 * cs)
	var sz := absf(_get_h(gx, gz + 1) - _get_h(gx, gz - 1)) / (2.0 * cs)
	return sqrt(sx * sx + sz * sz)

# ══════════════════════════════════════════════════════════════════
#  Data
# ══════════════════════════════════════════════════════════════════

func _get_island_center(island_id: int) -> Vector2:
	var ig = _terrain.get("_island_gen")
	if ig:
		for land in ig.all_land:
			if land.get("id", -1) == island_id:
				return land.center
	return Vector2(0.5, 0.5)

func _generate_island_data_sync(island_id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 7331
	_island_data[island_id] = _gen_data(rng, _get_island_center(island_id))

func _gen_data(rng: RandomNumberGenerator, center: Vector2) -> Dictionary:
	var gs: int = _grid_size_cache
	var cx: int = int(center.x * float(gs))
	var cz: int = int(center.y * float(gs))
	var mh: float = _max_height_cache * _relief_scale_cache

	var rock_cells: Array[Vector2i] = []
	var pine_cells: Array[Vector2i] = []

	var half: int = 200
	for z in range(maxi(4, cz - half), mini(gs - 4, cz + half), 3):
		for x in range(maxi(4, cx - half), mini(gs - 4, cx + half), 3):
			var h: float = _get_h(x, z)
			if h < _sea_level_cache + 1.0: continue
			var hn: float = clampf(h / mh, 0.0, 1.0)

			if hn >= rock_zone_min:
				rock_cells.append(Vector2i(x, z))
			if hn >= treeline_min and hn < treeline_max and _get_slope(x, z) < 1.2:
				pine_cells.append(Vector2i(x, z))

	return {
		"rocks": _gen_pos(rng, rock_cells, rock_count, rock_spacing),
		"pines": _gen_pos(rng, pine_cells, pine_count, pine_spacing),
	}

func _gen_pos(rng: RandomNumberGenerator, cells: Array[Vector2i],
		count: int, spacing: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if cells.is_empty(): return out
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var tries := 0
	while out.size() < count and tries < count * 10:
		tries += 1
		var c: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var gx := c.x + rng.randi_range(-1, 1)
		var gz := c.y + rng.randi_range(-1, 1)
		if gx < 4 or gx >= gs - 4 or gz < 4 or gz >= gs - 4: continue
		var h: float = _get_h(gx, gz)
		if h < _sea_level_cache + 1.0: continue
		var wx := float(gx) * cs
		var wz := float(gz) * cs
		var ok := true
		for i in range(maxi(0, out.size() - 20), out.size()):
			var d: float = wx - out[i]["pos"].x; var e: float = wz - out[i]["pos"].z
			if d * d + e * e < spacing * spacing: ok = false; break
		if not ok: continue
		out.append({"pos": Vector3(wx, h, wz), "rot": rng.randf() * TAU, "s": rng.randf_range(0.7, 1.6), "v": rng.randi_range(0, 9999)})
	return out

# ══════════════════════════════════════════════════════════════════
#  Thread
# ══════════════════════════════════════════════════════════════════

func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id) or _island_data.has(island_id):
		_gen_mutex.unlock(); return
	_gen_pending[island_id] = true
	_gen_mutex.unlock()
	if _gen_thread and _gen_thread.is_started(): _gen_thread.wait_to_finish()
	_gen_thread = Thread.new()
	_gen_thread.start(_thread_gen.bind(island_id))

func _thread_gen(island_id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 7331
	var d := _gen_data(rng, _get_island_center(island_id))
	_gen_mutex.lock()
	_island_data[island_id] = d
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()

# ══════════════════════════════════════════════════════════════════
#  Visuals
# ══════════════════════════════════════════════════════════════════

func _load_island_visuals(island_id: int) -> void:
	if _loaded_islands.has(island_id): return
	if not _island_data.has(island_id): return
	var data: Dictionary = _island_data[island_id]
	var visuals: Array[Node] = []

	# Piedras — dividimos las instancias entre las variaciones de meshes
	if not _rock_meshes.is_empty():
		for mi in range(_rock_meshes.size()):
			var f_rocks: Array[Dictionary] = []
			for p in data["rocks"]:
				if int(p["v"]) % _rock_meshes.size() == mi:
					f_rocks.append(p)
			var rock_mmi := _make_rock_mm("I%d_Rocks_%d" % [island_id, mi], _rock_meshes[mi], f_rocks)
			if rock_mmi: visuals.append(rock_mmi)

	# Pinos alpinos
	if not _pine_meshes.is_empty():
		for pi in range(_pine_meshes.size()):
			var f_pines: Array[Dictionary] = []
			for p in data["pines"]:
				if int(p["v"]) % _pine_meshes.size() == pi:
					f_pines.append(p)
			var mmi := _make_pine_mm("I%d_Pine_%d" % [island_id, pi], _pine_meshes[pi], f_pines)
			if mmi: visuals.append(mmi)

	_island_visuals[island_id] = visuals
	_loaded_islands[island_id] = true

func _make_rock_mm(nm: String, mesh: Mesh, positions: Array) -> MultiMeshInstance3D:
	if mesh == null or positions.is_empty(): return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = positions.size()

	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + 8888 + positions.size()

	# Nieve solo en cumbres altas de verdad (con 0,42 nevaba en cerros de 12 m en primavera)
	var high_snow_zone := _max_height_cache * _relief_scale_cache * 0.9

	for i in range(positions.size()):
		var d: Dictionary = positions[i]
		var s: float = d["s"]
		var sx: float = s * rng.randf_range(0.8, 1.4)
		var sy: float = s * rng.randf_range(0.6, 1.1)
		var sz: float = s * rng.randf_range(0.8, 1.4)
		var t := Transform3D()
		t = t.scaled(Vector3(sx, sy, sz))
		t = t.rotated(Vector3.UP, d["rot"])
		# Ligera inclinación para adaptarse mejor al terreno y dar naturalidad
		t = t.rotated(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		t = t.rotated(Vector3.FORWARD, rng.randf_range(-0.2, 0.2))
		t.origin = d["pos"]
		mm.set_instance_transform(i, t)

		var color: Color
		var alt: float = d["pos"].y
		# Gris cálido de piedra (con 0,40–0,58 se veían casi blancas al sol)
		var base_bright: float = rng.randf_range(0.27, 0.40)
		var base_color := Color(base_bright, base_bright * 0.96, base_bright * 0.90)

		# Integrar nieve si están muy altas en la montaña
		if alt > high_snow_zone:
			var snow_factor := clampf((alt - high_snow_zone) * 0.08, 0.0, 1.0)
			# Ruido suave al factor de nieve para que no sea plano
			snow_factor *= rng.randf_range(0.8, 1.0)
			color = base_color.lerp(Color(0.85, 0.90, 0.95), snow_factor)
		else:
			color = base_color
		
		# Variación microscópica final
		color.r += rng.randf_range(-0.02, 0.02)
		color.g += rng.randf_range(-0.02, 0.02)
		color.b += rng.randf_range(-0.02, 0.02)
		
		mm.set_instance_color(i, color)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)
	return mmi

func _make_pine_mm(nm: String, mesh: Mesh, positions: Array) -> MultiMeshInstance3D:
	if mesh == null or positions.is_empty(): return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# Opcional: Podríamos habilitar use_colors si los pinos de Kenney usan vertex colors,
	# pero por ahora lo mantenemos simple.
	mm.mesh = mesh
	mm.instance_count = positions.size()

	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + 6666 + positions.size()

	for i in range(positions.size()):
		var d: Dictionary = positions[i]
		# Escala mejorada para pinos majestuosos, algo achaparrados por la montaña
		var s: float = d["s"] * rng.randf_range(0.5, 0.8) * PINE_MODEL_SCALE * 1.8
		var t := Transform3D()
		t = t.scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
		
		t = t.rotated(Vector3.UP, d["rot"])
		t = t.rotated(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
		
		t.origin = d["pos"]
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	# Habilitamos sombras para darle mejor tridimensionalidad al bosque
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)
	return mmi

func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id): return
	for n in _island_visuals[island_id]:
		if is_instance_valid(n): n.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

# ══════════════════════════════════════════════════════════════════
#  Process / Streaming
# ══════════════════════════════════════════════════════════════════

func _process(_delta: float) -> void:
	if not _spawned: return
	_stream_timer += _delta
	if _stream_timer >= STREAM_CHECK_INTERVAL:
		_stream_timer = 0.0
		_update_streaming()
	_gen_mutex.lock()
	var done := _gen_ready.duplicate()
	_gen_ready.clear()
	_gen_mutex.unlock()
	for id in done:
		if not _loaded_islands.has(id): _load_island_visuals(id)

func _exit_tree() -> void:
	if _gen_thread and _gen_thread.is_started(): _gen_thread.wait_to_finish()

func _update_streaming() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ig = _terrain.get("_island_gen")
	if ig == null: return
	var cp := cam.global_position
	for island in ig.all_land:
		var id: int = island.id
		var gs: float = float(_terrain.grid_size)
		var cs: float = _cell_size_cache
		var wc := Vector3(island.center.x * gs * cs, 0, island.center.y * gs * cs)
		var dist: float = Vector2(cp.x - wc.x, cp.z - wc.z).length()
		if dist < stream_distance and not _loaded_islands.has(id):
			_request_island_generation(id)
		elif dist > stream_distance * 1.3 and _loaded_islands.has(id):
			if id != 0: _unload_island_visuals(id)

func _clear() -> void:
	if _gen_thread and _gen_thread.is_started(): _gen_thread.wait_to_finish()
	for id in _island_visuals:
		for n in _island_visuals[id]:
			if is_instance_valid(n): n.queue_free()
	_island_visuals.clear(); _island_data.clear()
	_loaded_islands.clear(); _gen_pending.clear(); _gen_ready.clear()
	for c in get_children(): c.queue_free()
	_spawned = false
