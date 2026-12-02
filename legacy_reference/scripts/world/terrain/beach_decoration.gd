extends Node3D

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Palmeras")
@export_range(10, 800) var palm_count: int = 140
@export var palm_spacing: float = 6.0
@export var max_beach_height: float = 4.0
@export var max_slope: float = 1.2

@export_group("Piedras y Troncos")
@export_range(0, 400) var rock_count: int = 200
@export var rock_spacing: float = 2.5
@export_range(0, 200) var log_count: int = 80
@export var log_spacing: float = 5.0

@export_group("Streaming")
@export var stream_distance: float = 400.0

## Pinos costeros (antes palmeras de Kenney, que no van en una costa atlántica con
## bruma y faros). Los nombres de los MultiMesh siguen diciendo "Palms" por compatibilidad.
const PALM_A := "res://assets/trees/salmar/pine_small.glb"
const PALM_B := "res://assets/trees/salmar/pine_medium.glb"
const COAST_PINE_SCALE := 0.5   ## modelo de 2,8–3,6 m × 2,5–4,5 → pinos de 3,5 a 8 m
## Piedras propias (las de Kenney eran casi celestes), mismo tamaño.
const BEACH_ROCK_A := "res://assets/ground/salmar/piedra_chica_a.glb"
const BEACH_ROCK_B := "res://assets/ground/salmar/piedra_chica_b.glb"
## Tronco de deriva propio (el log de Kenney era rosado: 0,89/0,51/0,34), mismo tamaño.
const BEACH_LOG := "res://assets/ground/salmar/tronco_deriva.glb"

var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false

var _island_beach_data: Dictionary = {}  # island_id -> {"palms":[], "rocks":[], "logs":[]}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}
var _base_seed: int = 0

var _palm_mesh_a: Mesh
var _palm_mesh_b: Mesh
var _rock_mesh_a: Mesh
var _rock_mesh_b: Mesh
var _log_mesh: Mesh

var _stream_timer: float = 0.0
const STREAM_CHECK_INTERVAL: float = 1.0

var _gen_thread: Thread = null
var _gen_pending: Dictionary = {}
var _gen_ready: Array[int] = []
var _gen_mutex: Mutex = Mutex.new()
var _heightmap_ref: PackedFloat32Array = PackedFloat32Array()
var _ocean_mask_ref: PackedByteArray = PackedByteArray()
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
		push_warning("BeachDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("BeachDecoration: El terreno no tiene get_cell_height()")
		return

	_base_seed = decoration_seed
	if _base_seed == 0:
		if _terrain and "master_seed" in _terrain:
			_base_seed = _terrain.master_seed + 33333
		else:
			_base_seed = randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = _base_seed

	_palm_mesh_a = _extract_mesh(PALM_A)
	_palm_mesh_b = _extract_mesh(PALM_B)
	_rock_mesh_a = _extract_mesh(BEACH_ROCK_A)
	_rock_mesh_b = _extract_mesh(BEACH_ROCK_B)
	_log_mesh = _extract_mesh(BEACH_LOG)

	if _palm_mesh_a == null or _palm_mesh_b == null:
		push_warning("BeachDecoration: No se pudo cargar mesh de palmera")
		return

	_heightmap_ref = _terrain._heights
	_ocean_mask_ref = _terrain._ocean_mask
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level

	# Solo isla del jugador al inicio (sync)
	var _t_beach := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] BeachDecoration island0: %d ms" % (Time.get_ticks_msec() - _t_beach))
	_spawned = true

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
	var beach_cells := _find_beach_cells_pure(cx_grid, cz_grid)
	if beach_cells.is_empty():
		_island_beach_data[island_id] = {"palms": [], "rocks": [], "logs": []}
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 5347
	_island_beach_data[island_id] = {
		"palms": _generate_beach_positions(rng, beach_cells, palm_count, palm_spacing),
		"rocks": _generate_beach_positions(rng, beach_cells, rock_count, rock_spacing),
		"logs": _generate_beach_positions(rng, beach_cells, log_count, log_spacing)
	}

func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id):
		_gen_mutex.unlock()
		return
	if _island_beach_data.has(island_id):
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
	var beach_cells := _find_beach_cells_pure(cx_grid, cz_grid)
	var data: Dictionary
	if beach_cells.is_empty():
		data = {"palms": [], "rocks": [], "logs": []}
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = _base_seed + island_id * 5347
		data = {
			"palms": _generate_beach_positions(rng, beach_cells, palm_count, palm_spacing),
			"rocks": _generate_beach_positions(rng, beach_cells, rock_count, rock_spacing),
			"logs": _generate_beach_positions(rng, beach_cells, log_count, log_spacing)
		}
	_gen_mutex.lock()
	_island_beach_data[island_id] = data
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()


func _find_beach_cells_pure(cx_grid: int, cz_grid: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var gs: int = _grid_size_cache
	var sea: float = _sea_level_cache
	var half: int = 175
	var min_x: int = maxi(3, cx_grid - half)
	var max_x: int = mini(gs - 3, cx_grid + half)
	var min_z: int = maxi(3, cz_grid - half)
	var max_z: int = mini(gs - 3, cz_grid + half)
	var w: int = gs + 1
	var mask_size: int = _ocean_mask_ref.size()
	for z in range(min_z, max_z):
		for x in range(min_x, max_x):
			var h: float = _get_h(x, z)
			if h < sea or h > sea + max_beach_height: continue
			var local_cx := (float(x) - float(cx_grid)) / 350.0
			var local_cz := (float(z) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 < 0.55: continue
			# Chequeo rápido: ¿tiene vecino oceánico? (4 cardinales a dist 1-3)
			var has_ocean_water := false
			for d in [1, 2, 3]:
				var ri: int = z * w + (x + d)
				if ri < mask_size and x + d < w and _ocean_mask_ref[ri] == 1:
					has_ocean_water = true; break
				var li: int = z * w + (x - d)
				if li >= 0 and x - d >= 0 and _ocean_mask_ref[li] == 1:
					has_ocean_water = true; break
				var di: int = (z + d) * w + x
				if di < mask_size and z + d < w and _ocean_mask_ref[di] == 1:
					has_ocean_water = true; break
				var ui: int = (z - d) * w + x
				if ui >= 0 and z - d >= 0 and _ocean_mask_ref[ui] == 1:
					has_ocean_water = true; break
			if has_ocean_water:
				cells.append(Vector2i(x, z))
	return cells


func _generate_beach_positions(rng: RandomNumberGenerator, beach_cells: Array[Vector2i],
		count: int, spacing: float) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level

	var attempts := 0
	var max_attempts := count * 12

	while positions.size() < count and attempts < max_attempts:
		attempts += 1
		var beach_idx := rng.randi_range(0, beach_cells.size() - 1)
		var beach_cell: Vector2i = beach_cells[beach_idx]
		var offset_x := rng.randi_range(-3, 3)
		var offset_z := rng.randi_range(-3, 3)
		var gx := beach_cell.x + offset_x
		var gz := beach_cell.y + offset_z
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2:
			continue
		var h: float = _terrain.get_cell_height(gx, gz)
		if h < sea + 0.3 or h > sea + max_beach_height:
			continue

		var h_left: float = _terrain.get_cell_height(gx - 1, gz)
		var h_right: float = _terrain.get_cell_height(gx + 1, gz)
		var h_up: float = _terrain.get_cell_height(gx, gz - 1)
		var h_down: float = _terrain.get_cell_height(gx, gz + 1)
		var slope_x := absf(h_right - h_left) / (2.0 * cs)
		var slope_z := absf(h_down - h_up) / (2.0 * cs)
		var slope := sqrt(slope_x * slope_x + slope_z * slope_z)
		if slope > max_slope:
			continue

		var wx := float(gx) * cs
		var wz := float(gz) * cs

		var too_close := false
		var check_start := maxi(0, positions.size() - 40)
		for i in range(check_start, positions.size()):
			var op: Vector3 = positions[i]["pos"]
			var dx := wx - op.x
			var dz := wz - op.z
			if dx * dx + dz * dz < spacing * spacing:
				too_close = true
				break
		if too_close:
			continue

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(2.5, 4.5),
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
	if not _island_beach_data.has(island_id): return
	var data: Dictionary = _island_beach_data[island_id]
	var visuals: Array[Node] = []

	if _palm_mesh_a and _palm_mesh_b:
		var v := _create_multimesh("I%d_Palms_A" % island_id, _palm_mesh_a, data["palms"], 0, 2)
		if v: visuals.append(v)
		v = _create_multimesh("I%d_Palms_B" % island_id, _palm_mesh_b, data["palms"], 1, 2)
		if v: visuals.append(v)
	if _rock_mesh_a and _rock_mesh_b:
		var v := _create_multimesh("I%d_BRocks_A" % island_id, _rock_mesh_a, data["rocks"], 0, 2)
		if v: visuals.append(v)
		v = _create_multimesh("I%d_BRocks_B" % island_id, _rock_mesh_b, data["rocks"], 1, 2)
		if v: visuals.append(v)
	if _log_mesh:
		var v := _create_multimesh("I%d_BLogs" % island_id, _log_mesh, data["logs"], 0, 1)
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
		var sc: float = data["scale"] * (COAST_PINE_SCALE if group_name.contains("Palms") else 1.0)
		t = t.scaled(Vector3(sc, sc, sc))
		t = t.rotated(Vector3.UP, data["rot_y"])
		t.origin = data["pos"]
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	add_child(mmi)
	return mmi

func _extract_mesh(scene_path: String) -> Mesh:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("BeachDecoration: No se pudo cargar: " + scene_path)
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
	_island_beach_data.clear()
	_loaded_islands.clear()
	_gen_pending.clear()
	_gen_ready.clear()
	for child in get_children():
		child.queue_free()
	_spawned = false
