extends Node3D

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Rocas")
@export_range(20, 1000) var rock_count: int = 500
@export var rock_water_range: float = 5.0
@export var rock_spacing: float = 3.0

@export_group("Césped / Hierbas")
@export_range(20, 1500) var grass_count: int = 600
@export var grass_water_range: float = 7.0
@export var grass_spacing: float = 1.5

@export_group("Streaming")
@export var stream_distance: float = 400.0

## Piedras propias (las de Kenney eran casi celestes: 0,72/0,89/0,91), mismo tamaño.
const ROCK_A := "res://assets/ground/salmar/piedra_chica_a.glb"
const ROCK_B := "res://assets/ground/salmar/piedra_chica_b.glb"
const ROCK_C := "res://assets/ground/salmar/piedra_grande.glb"
const GRASS_SMALL := "res://assets/kenney/grass.glb"
const GRASS_LARGE := "res://assets/kenney/grass_leafsLarge.glb"
const GRASS_LEAFS := "res://assets/kenney/plant_flatTall.glb"

var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false
var _base_seed: int = 0

var _island_data: Dictionary = {}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}

var _rock_meshes: Array[Mesh] = []
var _grass_meshes: Array[Mesh] = []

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

func _ready() -> void:
	# Esperar a que el WorldGenerator termine la generación en su Thread
	var wg = get_node_or_null(terrain_path)
	if wg and wg.has_signal("generation_complete"):
		if wg._heights.is_empty():
			await wg.generation_complete
	await get_tree().process_frame
	_initialize()

func _initialize() -> void:
	if _spawned: return

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("LakeDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("LakeDecoration: El terreno no tiene get_cell_height()")
		return

	_base_seed = decoration_seed
	if _base_seed == 0:
		if _terrain and "master_seed" in _terrain:
			_base_seed = _terrain.master_seed + 44444
		else:
			_base_seed = randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = _base_seed

	_rock_meshes.clear()
	_rock_meshes.append(_extract_mesh(ROCK_A))
	_rock_meshes.append(_extract_mesh(ROCK_B))
	_rock_meshes.append(_extract_mesh(ROCK_C))

	_grass_meshes.clear()
	_grass_meshes.append(_extract_mesh(GRASS_SMALL))
	_grass_meshes.append(_extract_mesh(GRASS_LARGE))
	_grass_meshes.append(_extract_mesh(GRASS_LEAFS))

	# El pasto de Kenney es turquesa (como sus piedras y pinos): se lleva al verde de
	# la orilla de Salmar. Se duplica el material: el original lo comparten otras escenas.
	for m in _grass_meshes:
		if m: _salmar_green(m)

	for m in _rock_meshes:
		if m == null:
			push_warning("LakeDecoration: No se pudo cargar algún mesh de roca")
			return
	for m in _grass_meshes:
		if m == null:
			push_warning("LakeDecoration: No se pudo cargar algún mesh de césped")
			return

	# Solo isla del jugador al inicio
	_heightmap_ref = _terrain._heights
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level

	# ── Diferir generación para no bloquear el loading ──
	_spawned = true
	get_tree().create_timer(1.5).timeout.connect(_deferred_generate_island0)

func _deferred_generate_island0() -> void:
	if not is_instance_valid(_terrain): return
	var _t_lake := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] LakeDecoration island0 (deferred): %d ms" % (Time.get_ticks_msec() - _t_lake))

func _process(_delta: float) -> void:
	if not _spawned: return
	_stream_timer += _delta
	if _stream_timer >= STREAM_CHECK_INTERVAL:
		_stream_timer = 0.0
		_update_streaming()
	_gen_mutex.lock()
	var completed := _gen_ready.duplicate()
	_gen_ready.clear()
	_gen_mutex.unlock()
	for island_id in completed:
		if not _loaded_islands.has(island_id):
			_load_island_visuals(island_id)

func _exit_tree() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()

func _get_h(x: int, z: int) -> float:
	if _hw_cache <= 0: return -10.0
	var idx: int = z * _hw_cache + x
	if idx < 0 or idx >= _heightmap_ref.size(): return -10.0
	return _heightmap_ref[idx]

func _generate_island_data_sync(island_id: int) -> void:
	var island_gen = _terrain.get("_island_gen")
	var island_center := Vector2(0.5, 0.5)
	if island_gen and island_id < island_gen.islands.size():
		island_center = island_gen.islands[island_id].center
	var gs: int = _grid_size_cache
	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var shore_cells := _find_shore_cells_pure(cx_grid, cz_grid)
	if shore_cells.is_empty():
		_island_data[island_id] = {"rocks": [], "grass": []}
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 7213
	_island_data[island_id] = {
		"rocks": _generate_shore_positions(rng, shore_cells, rock_count, rock_water_range, rock_spacing),
		"grass": _generate_shore_positions(rng, shore_cells, grass_count, grass_water_range, grass_spacing)
	}

func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id):
		_gen_mutex.unlock()
		return
	if _island_data.has(island_id):
		_gen_mutex.unlock()
		if not _loaded_islands.has(island_id):
			_load_island_visuals(island_id)
		return
	_gen_pending[island_id] = true
	_gen_mutex.unlock()
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	_gen_thread = Thread.new()
	_gen_thread.start(_thread_generate.bind(island_id))

func _thread_generate(island_id: int) -> void:
	var island_gen = _terrain.get("_island_gen")
	var island_center := Vector2(0.5, 0.5)
	if island_gen and island_id < island_gen.islands.size():
		island_center = island_gen.islands[island_id].center
	var gs: int = _grid_size_cache
	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var shore_cells := _find_shore_cells_pure(cx_grid, cz_grid)
	var data: Dictionary
	if shore_cells.is_empty():
		data = {"rocks": [], "grass": []}
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = _base_seed + island_id * 7213
		data = {
			"rocks": _generate_shore_positions(rng, shore_cells, rock_count, rock_water_range, rock_spacing),
			"grass": _generate_shore_positions(rng, shore_cells, grass_count, grass_water_range, grass_spacing)
		}
	_gen_mutex.lock()
	_island_data[island_id] = data
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()


func _find_shore_cells_pure(cx_grid: int, cz_grid: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var gs: int = _grid_size_cache
	var sea: float = _sea_level_cache
	var half: int = 175
	var min_x: int = maxi(3, cx_grid - half)
	var max_x: int = mini(gs - 3, cx_grid + half)
	var min_z: int = maxi(3, cz_grid - half)
	var max_z: int = mini(gs - 3, cz_grid + half)
	# STEP=2: escanear cada 2 celdas, marcar bloque 2×2
	for z in range(min_z, max_z, 2):
		for x in range(min_x, max_x, 2):
			var h: float = _get_h(x, z)
			if h < sea or h > sea + 6.0: continue
			var local_cx := (float(x) - float(cx_grid)) / 350.0
			var local_cz := (float(z) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 > 0.70: continue
			# Chequeo rápido: 4 cardinales a dist 2
			var water_neighbors := 0
			if _get_h(x - 2, z) < sea: water_neighbors += 1
			if _get_h(x + 2, z) < sea: water_neighbors += 1
			if _get_h(x, z - 2) < sea: water_neighbors += 1
			if _get_h(x, z + 2) < sea: water_neighbors += 1
			if water_neighbors >= 1:
				cells.append(Vector2i(x, z))
				cells.append(Vector2i(x + 1, z))
				cells.append(Vector2i(x, z + 1))
				cells.append(Vector2i(x + 1, z + 1))
	return cells


func _generate_shore_positions(rng: RandomNumberGenerator, shore_cells: Array[Vector2i],
		count: int, max_range: float, min_dist: float) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level

	var attempts := 0
	var max_attempts := count * 10

	while positions.size() < count and attempts < max_attempts:
		attempts += 1
		var shore_idx := rng.randi_range(0, shore_cells.size() - 1)
		var shore_cell: Vector2i = shore_cells[shore_idx]
		var offset_x := rng.randf_range(-max_range, max_range)
		var offset_z := rng.randf_range(-max_range, max_range)
		var gx := shore_cell.x + int(offset_x)
		var gz := shore_cell.y + int(offset_z)
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2:
			continue
		var h: float = _terrain.get_cell_height(gx, gz)
		if h < sea + 0.2 or h > sea + 5.0:
			continue

		var wx := float(gx) * cs
		var wz := float(gz) * cs

		var too_close := false
		var check_start := maxi(0, positions.size() - 40)
		for i in range(check_start, positions.size()):
			var other: Vector3 = positions[i]["pos"]
			var dx := wx - other.x
			var dz := wz - other.z
			if dx * dx + dz * dz < min_dist * min_dist:
				too_close = true
				break
		if too_close:
			continue

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(1.2, 2.8),
			"type": rng.randi_range(0, 99)
		})

	return positions

## ============================================================
## Streaming
## ============================================================

func _update_streaming() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cam_pos := cam.global_position
	var island_gen = _terrain.get("_island_gen")
	if island_gen == null: return

	for island in island_gen.islands:
		var island_id: int = island.id
		var gs: float = float(_terrain.grid_size)
		var cs: float = _cell_size_cache
		var wc := Vector3(island.center.x * gs * cs, 0, island.center.y * gs * cs)
		var dist: float = Vector2(cam_pos.x - wc.x, cam_pos.z - wc.z).length()

		if dist < stream_distance and not _loaded_islands.has(island_id):
			_request_island_generation(island_id)
		elif dist > stream_distance * 1.3 and _loaded_islands.has(island_id):
			if island_id != 0:
				_unload_island_visuals(island_id)


func _load_island_visuals(island_id: int) -> void:
	if _loaded_islands.has(island_id): return
	if not _island_data.has(island_id): return
	var data: Dictionary = _island_data[island_id]
	var visuals: Array[Node] = []

	for i in range(_rock_meshes.size()):
		var v := _create_multimesh("I%d_Rocks_%d" % [island_id, i], _rock_meshes[i], data["rocks"], i, _rock_meshes.size())
		if v: visuals.append(v)
	for i in range(_grass_meshes.size()):
		var v := _create_multimesh("I%d_Shore_%d" % [island_id, i], _grass_meshes[i], data["grass"], i, _grass_meshes.size())
		if v: visuals.append(v)

	_island_visuals[island_id] = visuals
	_loaded_islands[island_id] = true

func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id): return
	for node in _island_visuals[island_id]:
		if is_instance_valid(node): node.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

func _create_multimesh(group_name: String, mesh: Mesh,
		all_positions: Array, mesh_idx: int, total_types: int) -> MultiMeshInstance3D:
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		if int(p["type"]) % total_types == mesh_idx:
			filtered.append(p)
	if filtered.is_empty(): return null

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = filtered.size()

	for i in range(filtered.size()):
		var data: Dictionary = filtered[i]
		var t := Transform3D()
		t = t.scaled(Vector3(data["scale"], data["scale"], data["scale"]))
		t = t.rotated(Vector3.UP, data["rot_y"])
		t.origin = data["pos"]
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	add_child(mmi)
	return mmi

const SHORE_GREEN := Color(0.30, 0.41, 0.17)

func _salmar_green(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if mat == null: continue
		var c := mat.albedo_color
		if c.g > c.r and c.b > c.r * 0.9:   # verde azulado o turquesa
			var nm := mat.duplicate() as StandardMaterial3D
			nm.albedo_color = SHORE_GREEN.lerp(SHORE_GREEN * 1.25, clampf(c.v - 0.5, 0.0, 1.0))
			mesh.surface_set_material(i, nm)

func _extract_mesh(scene_path: String) -> Mesh:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("LakeDecoration: No se pudo cargar: " + scene_path)
		return null
	var instance := packed.instantiate()
	var found_mesh: Mesh = _find_mesh_recursive(instance)
	instance.queue_free()
	return found_mesh

func _find_mesh_recursive(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	for child in node.get_children():
		var result := _find_mesh_recursive(child)
		if result != null:
			return result
	return null

func _clear() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	for island_id in _island_visuals:
		for node in _island_visuals[island_id]:
			if is_instance_valid(node): node.queue_free()
	_island_visuals.clear()
	_island_data.clear()
	_loaded_islands.clear()
	_gen_pending.clear()
	_gen_ready.clear()
	for child in get_children():
		child.queue_free()
	_spawned = false
