extends Node3D

@export_group("General")
@export var terrain_path: NodePath
@export_range(100, 8000) var tree_count: int = 2000
@export var vegetation_seed: int = 0

@export_group("Distribución")
@export var min_spacing: float = 1.8
@export_range(0.0, 1.0) var cluster_factor: float = 0.85
@export var cluster_frequency: float = 0.012

@export_group("Zonas")
@export var min_height_above_sea: float = 1.0
@export var max_height_norm: float = 0.38
@export var max_slope: float = 1.8
@export var city_clear_radius: float = 0.20

@export_group("Proporción")
@export_range(0.0, 1.0) var pine_ratio: float = 0.65
## De los árboles de hoja ancha, qué parte son abedules (el resto, robles)
@export_range(0.0, 1.0) var birch_ratio: float = 0.35

@export_group("Bosquecillos Densos")
@export_range(0, 40) var grove_count: int = 20
@export_range(5, 80) var grove_trees_min: int = 30
@export_range(10, 120) var grove_trees_max: int = 65
@export var grove_radius: float = 12.0
@export var grove_spacing: float = 1.2

@export_group("Streaming")
@export var stream_distance: float = 400.0

## Árboles propios de Salmar (tools/blender/salmar_arboles.py): tres especies,
## tres tamaños. La especie de cada MultiMesh va en su nombre (_P_ pino, _T_ roble,
## _B_ abedul): de ahí TreeManager saca la madera y SeasonVisuals el color de otoño.
const TREE_DIR := "res://assets/trees/salmar/"
const PINE_SMALL := TREE_DIR + "pine_small.glb"
const PINE_MEDIUM := TREE_DIR + "pine_medium.glb"
const PINE_LARGE := TREE_DIR + "pine_large.glb"
const TREE_SMALL := TREE_DIR + "oak_small.glb"
const TREE_MEDIUM := TREE_DIR + "oak_medium.glb"
const TREE_LARGE := TREE_DIR + "oak_large.glb"
const BIRCH_SMALL := TREE_DIR + "birch_small.glb"
const BIRCH_MEDIUM := TREE_DIR + "birch_medium.glb"
const BIRCH_LARGE := TREE_DIR + "birch_large.glb"

var _terrain: Node
var _cluster_noise: FastNoiseLite
var _rng: RandomNumberGenerator
var _spawned := false

var _island_tree_data: Dictionary = {}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}

## Cache de cayos: island_id -> {center, radius_cells}
## Poblado en _initialize(), read-only después → thread-safe
var _cay_data: Dictionary = {}

var _pine_meshes: Array[Mesh] = []
var _tree_meshes: Array[Mesh] = []
var _birch_meshes: Array[Mesh] = []

var _stream_timer: float = 0.0
const STREAM_CHECK_INTERVAL: float = 1.0

# --- Thread-based async generation ---
var _gen_thread: Thread = null
var _gen_pending: Dictionary = {}   # island_id -> true (queued)
var _gen_ready: Array[int] = []     # islands with data ready for visual creation
var _gen_mutex: Mutex = Mutex.new()
var _heightmap_ref: PackedFloat32Array = PackedFloat32Array()  # read-only ref to heightmap for thread safety
var _hw_cache: int = 0  # stride for flat buffer
var _grid_size_cache: int = 0
var _cell_size_cache: float = 1.0
var _sea_level_cache: float = 0.0
var _max_height_cache: float = 20.0
var _relief_scale_cache: float = 1.0
var _base_seed_cache: int = 0

func _ready() -> void:
	# Esperar a que el WorldGenerator termine la generación en su Thread
	var wg = get_node_or_null(terrain_path)
	if wg and wg.has_signal("generation_complete"):
		if wg._heights.is_empty():
			await wg.generation_complete
	# Un frame extra para que los nodos de SceneTree estén listos
	await get_tree().process_frame
	_initialize()

func respawn() -> void:
	_clear_all()
	_initialize()

func _initialize() -> void:
	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("TreeDecoration: No se encontró el terreno en terrain_path")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("TreeDecoration: El nodo terreno no tiene get_cell_height()")
		return

	var actual_seed := vegetation_seed
	if actual_seed == 0:
		# Derivar del master_seed del mundo para que sea determinista entre save/load
		if _terrain and "master_seed" in _terrain:
			actual_seed = _terrain.master_seed + 11111
		else:
			actual_seed = randi()
	_base_seed_cache = actual_seed
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	_cluster_noise = FastNoiseLite.new()
	_cluster_noise.seed = actual_seed + 777
	_cluster_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cluster_noise.frequency = cluster_frequency
	_cluster_noise.fractal_octaves = 3

	_pine_meshes.clear()
	_tree_meshes.clear()
	_pine_meshes.append(_extract_mesh(PINE_SMALL))
	_pine_meshes.append(_extract_mesh(PINE_MEDIUM))
	_pine_meshes.append(_extract_mesh(PINE_LARGE))
	_tree_meshes.append(_extract_mesh(TREE_SMALL))
	_tree_meshes.append(_extract_mesh(TREE_MEDIUM))
	_tree_meshes.append(_extract_mesh(TREE_LARGE))
	_birch_meshes.clear()
	_birch_meshes.append(_extract_mesh(BIRCH_SMALL))
	_birch_meshes.append(_extract_mesh(BIRCH_MEDIUM))
	_birch_meshes.append(_extract_mesh(BIRCH_LARGE))

	for m in _pine_meshes:
		if m == null:
			push_warning("TreeDecoration: No se pudo cargar algún mesh de pino")
			return
	for m in _tree_meshes + _birch_meshes:
		if m == null:
			push_warning("TreeDecoration: No se pudo cargar algún mesh de árbol")
			return

	# Cache terrain data for thread-safe access
	_heightmap_ref = _terrain._heights
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level
	_max_height_cache = _terrain.max_height
	_relief_scale_cache = _terrain.relief_scale

	# Generate player island synchronously (during loading screen)
	var _t_tree := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] TreeDecoration island0: %d ms" % (Time.get_ticks_msec() - _t_tree))

	_spawned = true

	# Cachear qué island_ids son cayos y su radio aproximado en celdas
	# Debe hacerse DESPUÉS de que el terreno haya generado all_land
	_cay_data.clear()
	var island_gen_ref = _terrain.get("_island_gen")
	if island_gen_ref:
		for land in island_gen_ref.all_land:
			if land.get("type", "") == "cay":
				# Radio en celdas: radius_norm * 153.5 (factor del heightmap, ver WorldGenerator)
				var r_cells: int = maxi(10, int(land.radius * 153.5))
				_cay_data[land.id] = {"center": land.center, "radius_cells": r_cells}

func _process(_delta: float) -> void:
	if not _spawned:
		return
	_stream_timer += _delta
	if _stream_timer >= STREAM_CHECK_INTERVAL:
		_stream_timer = 0.0
		_update_streaming()

	# Check if background thread finished generating any islands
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

## ============================================================
## Data generation (player island = sync, AI islands = threaded)
## ============================================================

func _generate_island_data_sync(island_id: int) -> void:
	"""Para la isla del jugador en carga — hilo principal."""
	var island_gen = _terrain.get("_island_gen")
	var island_center := Vector2(0.5, 0.5)
	if island_gen:
		for land in island_gen.all_land:
			if land.get("id", -1) == island_id:
				island_center = land.center
				break

	var island_seed: int = _base_seed_cache + island_id * 6271
	var positions: Array[Dictionary]

	if _cay_data.has(island_id):
		# Cayo: generar solo 20-50 árboles en el radio real del islote
		var r_cells: int = _cay_data[island_id]["radius_cells"]
		positions = _generate_cay_trees_pure(island_seed, island_center, r_cells)
	else:
		# Isla principal: generación completa
		positions = _generate_positions_pure(island_seed, island_center)
		var groves := _generate_groves_pure(island_seed + 100, island_center)
		positions.append_array(groves)

	_island_tree_data[island_id] = positions


func _request_island_generation(island_id: int) -> void:
	"""Queue an island for background thread generation."""
	_gen_mutex.lock()
	if _gen_pending.has(island_id):
		_gen_mutex.unlock()
		return
	# Si los datos ya existen pero los visuales no, recargar visuales directamente
	if _island_tree_data.has(island_id):
		_gen_mutex.unlock()
		if not _loaded_islands.has(island_id):
			_load_island_visuals(island_id)
		return
	_gen_pending[island_id] = true
	_gen_mutex.unlock()

	# If thread is busy, wait for it to finish first
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()

	_gen_thread = Thread.new()
	_gen_thread.start(_thread_generate.bind(island_id))

func _thread_generate(island_id: int) -> void:
	"""Runs on background thread. Only accesses cached/read-only data."""
	var island_center := _get_island_center_threadsafe(island_id)
	var island_seed: int = _base_seed_cache + island_id * 6271
	var positions: Array[Dictionary]

	if _cay_data.has(island_id):
		# Cayo: solo unos pocos árboles — rápido y ligero
		var r_cells: int = _cay_data[island_id]["radius_cells"]
		positions = _generate_cay_trees_pure(island_seed, island_center, r_cells)
	else:
		# Isla principal / AI: generación completa
		positions = _generate_positions_pure(island_seed, island_center)
		var groves := _generate_groves_pure(island_seed + 100, island_center)
		positions.append_array(groves)

	_gen_mutex.lock()
	_island_tree_data[island_id] = positions
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()



func _get_island_center_threadsafe(island_id: int) -> Vector2:
	var island_gen = _terrain.get("_island_gen")
	if island_gen:
		# Buscar en all_land (thread-safe: solo lectura de datos inmutables post-generación)
		for land in island_gen.all_land:
			if land.get("id", -1) == island_id:
				return land.center
	return Vector2(0.5, 0.5)

## ============================================================
## Pure generation (no Node access — thread safe)
## Uses _heightmap_ref and cached values instead of _terrain
## ============================================================

func _get_h(x: int, z: int) -> float:
	"""Thread-safe heightmap read."""
	if _hw_cache <= 0: return -10.0
	var idx: int = z * _hw_cache + x
	if idx < 0 or idx >= _heightmap_ref.size(): return -10.0
	return _heightmap_ref[idx]

func _generate_cay_trees_pure(island_seed: int, island_center: Vector2, radius_cells: int) -> Array[Dictionary]:
	"""Genera un puñado de árboles proporcional al tamaño real del cayo.
	Thread-safe: usa solo caché read-only. Sin groves, sin filtro de cluster."""
	var positions: Array[Dictionary] = []
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed

	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var r: int = mini(radius_cells, 35)  # cap: nunca superar 35 celdas

	var min_gx: int = maxi(2, cx_grid - r)
	var max_gx: int = mini(gs - 2, cx_grid + r)
	var min_gz: int = maxi(2, cz_grid - r)
	var max_gz: int = mini(gs - 2, cz_grid + r)

	var target_count: int = rng.randi_range(20, 50)
	var max_attempts: int = target_count * 25

	while positions.size() < target_count and max_attempts > 0:
		max_attempts -= 1
		var gx: int = rng.randi_range(min_gx, max_gx)
		var gz: int = rng.randi_range(min_gz, max_gz)

		# Solo en tierra firme
		var h: float = _get_h(gx, gz)
		if h < sea + min_height_above_sea:
			continue

		# Dentro del círculo real del cayo (no el bounding box)
		var dx_c: float = float(gx - cx_grid)
		var dz_c: float = float(gz - cz_grid)
		if dx_c * dx_c + dz_c * dz_c > float(r * r):
			continue

		# Separación mínima entre árboles
		var wx: float = float(gx) * cs
		var wz: float = float(gz) * cs
		var too_close: bool = false
		for i in range(positions.size()):
			var op: Vector3 = positions[i]["pos"]
			var ddx: float = wx - op.x
			var ddz: float = wz - op.z
			if ddx * ddx + ddz * ddz < min_spacing * min_spacing:
				too_close = true
				break
		if too_close:
			continue

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(1.8, 3.0),
			"size": rng.randi_range(0, 2),
		})

	return positions

func _generate_positions_pure(island_seed: int, island_center: Vector2) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var mh: float = _max_height_cache
	var rs: float = _relief_scale_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed

	# Cluster noise local to this thread (FastNoiseLite is NOT thread safe -> create local copy)
	var cluster := FastNoiseLite.new()
	cluster.seed = _base_seed_cache + 777
	cluster.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cluster.frequency = cluster_frequency
	cluster.fractal_octaves = 3

	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half_range: int = 175

	var min_gx: int = maxi(2, cx_grid - half_range)
	var max_gx: int = mini(gs - 2, cx_grid + half_range)
	var min_gz: int = maxi(2, cz_grid - half_range)
	var max_gz: int = mini(gs - 2, cz_grid + half_range)

	var attempts := 0
	var max_attempts := tree_count * 8

	while positions.size() < tree_count and attempts < max_attempts:
		attempts += 1

		var gx := rng.randi_range(min_gx, max_gx)
		var gz := rng.randi_range(min_gz, max_gz)
		var h: float = _get_h(gx, gz)
		if h < sea + min_height_above_sea:
			continue
		var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
		if h_norm > max_height_norm:
			continue

		var h_left := _get_h(gx - 1, gz)
		var h_right := _get_h(gx + 1, gz)
		var h_up := _get_h(gx, gz - 1)
		var h_down := _get_h(gx, gz + 1)
		var slope_x := absf(h_right - h_left) / (2.0 * cs)
		var slope_z := absf(h_down - h_up) / (2.0 * cs)
		var slope := sqrt(slope_x * slope_x + slope_z * slope_z)
		if slope > max_slope:
			continue

		var local_cx := (float(gx) - float(cx_grid)) / 350.0
		var local_cz := (float(gz) - float(cz_grid)) / 350.0
		var city_dist := Vector2(local_cx, local_cz).length() * 2.0
		if city_dist < city_clear_radius:
			continue

		var cv1 := (cluster.get_noise_2d(float(gx), float(gz)) + 1.0) * 0.5
		var cv2 := (cluster.get_noise_2d(float(gx) * 2.3 + 500.0, float(gz) * 2.3 + 500.0) + 1.0) * 0.5
		var cluster_val := cv1 * 0.7 + cv2 * 0.3
		var threshold := lerpf(0.15, 0.55, cluster_factor)
		if cluster_val < threshold:
			continue

		var wx := float(gx) * cs
		var wz := float(gz) * cs

		var too_close := false
		var check_start := maxi(0, positions.size() - 30)
		for i in range(check_start, positions.size()):
			var other: Vector3 = positions[i]["pos"]
			var dx := wx - other.x
			var dz := wz - other.z
			if dx * dx + dz * dz < min_spacing * min_spacing:
				too_close = true
				break
		if too_close:
			continue

		var size_roll := rng.randf()
		var size_idx: int
		if size_roll < 0.25:
			size_idx = 0
		elif size_roll < 0.75:
			size_idx = 1
		else:
			size_idx = 2

		var rot_y := rng.randf() * TAU
		var scale_var := rng.randf_range(2.1, 3.4)

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rot_y,
			"scale": scale_var,
			"size": size_idx
		})

	return positions

func _generate_groves_pure(island_seed: int, island_center: Vector2) -> Array[Dictionary]:
	var grove_trees: Array[Dictionary] = []
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var mh: float = _max_height_cache
	var rs: float = _relief_scale_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed

	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half_range: int = 160

	var min_gx: int = maxi(5, cx_grid - half_range)
	var max_gx: int = mini(gs - 5, cx_grid + half_range)
	var min_gz: int = maxi(5, cz_grid - half_range)
	var max_gz: int = mini(gs - 5, cz_grid + half_range)

	for _g in range(grove_count):
		var center_gx := 0
		var center_gz := 0
		var found_center := false

		for _attempt in range(80):
			var gx := rng.randi_range(min_gx, max_gx)
			var gz := rng.randi_range(min_gz, max_gz)
			var h: float = _get_h(gx, gz)
			var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
			if h < sea + min_height_above_sea:
				continue
			if h_norm > max_height_norm:
				continue
			var local_cx := (float(gx) - float(cx_grid)) / 350.0
			var local_cz := (float(gz) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 < city_clear_radius:
				continue
			center_gx = gx
			center_gz = gz
			found_center = true
			break

		if not found_center:
			continue

		var count := rng.randi_range(grove_trees_min, grove_trees_max)
		var grove_local: Array[Dictionary] = []

		for _t in range(count * 3):
			if grove_local.size() >= count:
				break
			var angle := rng.randf() * TAU
			var dist := rng.randf() * grove_radius
			dist = dist * dist / grove_radius
			var offset_x := cos(angle) * dist
			var offset_z := sin(angle) * dist
			var gx := center_gx + int(offset_x / cs)
			var gz := center_gz + int(offset_z / cs)
			if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2:
				continue
			var h: float = _get_h(gx, gz)
			if h < sea + 0.5:
				continue
			var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
			if h_norm > max_height_norm + 0.05:
				continue

			var h_left := _get_h(gx - 1, gz)
			var h_right := _get_h(gx + 1, gz)
			var h_up := _get_h(gx, gz - 1)
			var h_down := _get_h(gx, gz + 1)
			var slope_x := absf(h_right - h_left) / (2.0 * cs)
			var slope_z := absf(h_down - h_up) / (2.0 * cs)
			var slope := sqrt(slope_x * slope_x + slope_z * slope_z)
			if slope > max_slope:
				continue

			var wx := float(gx) * cs
			var wz := float(gz) * cs
			var too_close := false
			for other in grove_local:
				var op: Vector3 = other["pos"]
				var dx := wx - op.x
				var dz := wz - op.z
				if dx * dx + dz * dz < grove_spacing * grove_spacing:
					too_close = true
					break
			if too_close:
				continue

			var size_roll := rng.randf()
			var size_idx: int
			if size_roll < 0.2:
				size_idx = 0
			elif size_roll < 0.7:
				size_idx = 1
			else:
				size_idx = 2
			var rot_y := rng.randf() * TAU
			var scale_var := rng.randf_range(1.6, 2.9)
			grove_local.append({
				"pos": Vector3(wx, h, wz),
				"rot_y": rot_y,
				"scale": scale_var,
				"size": size_idx
			})

		grove_trees.append_array(grove_local)

	return grove_trees

## ============================================================
## Streaming
## ============================================================

func _update_streaming() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cam_pos := cam.global_position
	var island_gen = _terrain.get("_island_gen")
	if island_gen == null:
		return

	for island in island_gen.all_land:
		## Streaming para islas principales y cayos
		var island_id: int = island.id
		var gs: float = float(_terrain.grid_size)
		var cs: float = _cell_size_cache
		var world_center := Vector3(island.center.x * gs * cs, 0, island.center.y * gs * cs)
		var dist: float = Vector2(cam_pos.x - world_center.x, cam_pos.z - world_center.z).length()

		if dist < stream_distance and not _loaded_islands.has(island_id):
			_request_island_generation(island_id)
		elif dist > stream_distance * 1.3 and _loaded_islands.has(island_id):
			if island_id != 0:
				_unload_island_visuals(island_id)

func _load_island_visuals(island_id: int) -> void:
	if _loaded_islands.has(island_id):
		return
	if not _island_tree_data.has(island_id):
		return

	var positions: Array = _island_tree_data[island_id]
	if positions.is_empty():
		_loaded_islands[island_id] = true
		return

	var pine_positions: Array[Dictionary] = []
	var tree_positions: Array[Dictionary] = []
	var birch_positions: Array[Dictionary] = []

	# Use deterministic split (not _rng which changes state)
	var split_rng := RandomNumberGenerator.new()
	split_rng.seed = _base_seed_cache + island_id * 1111

	for pos_data in positions:
		if split_rng.randf() < pine_ratio:
			pine_positions.append(pos_data)
		elif split_rng.randf() < birch_ratio:
			birch_positions.append(pos_data)
		else:
			tree_positions.append(pos_data)

	var visuals: Array[MultiMeshInstance3D] = []
	visuals.append_array(_create_chunked("I%d_P_S" % island_id, _pine_meshes[0], pine_positions, 0))
	visuals.append_array(_create_chunked("I%d_P_M" % island_id, _pine_meshes[1], pine_positions, 1))
	visuals.append_array(_create_chunked("I%d_P_L" % island_id, _pine_meshes[2], pine_positions, 2))
	visuals.append_array(_create_chunked("I%d_T_S" % island_id, _tree_meshes[0], tree_positions, 0))
	visuals.append_array(_create_chunked("I%d_T_M" % island_id, _tree_meshes[1], tree_positions, 1))
	visuals.append_array(_create_chunked("I%d_T_L" % island_id, _tree_meshes[2], tree_positions, 2))
	visuals.append_array(_create_chunked("I%d_B_S" % island_id, _birch_meshes[0], birch_positions, 0))
	visuals.append_array(_create_chunked("I%d_B_M" % island_id, _birch_meshes[1], birch_positions, 1))
	visuals.append_array(_create_chunked("I%d_B_L" % island_id, _birch_meshes[2], birch_positions, 2))

	var valid: Array[MultiMeshInstance3D] = []
	for v in visuals:
		if v != null:
			valid.append(v)

	_island_visuals[island_id] = valid
	_loaded_islands[island_id] = true



func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id):
		return
	for node in _island_visuals[island_id]:
		if is_instance_valid(node):
			node.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

## El bosque va en trozos de TREE_CHUNK metros: Godot elige el LOD de un MultiMesh por
## la caja de TODAS sus instancias, y con un MultiMesh por especie para toda la isla
## esa caja siempre estaba "cerca" y los ~3.900 árboles se dibujaban completos. Por
## trozo, lo lejano baja a su LOD (un pino a 23 triángulos). El nombre conserva _P_ /
## _T_ / _B_, que es lo que leen TreeManager y SeasonVisuals.
const TREE_CHUNK: float = 96.0

func _create_chunked(group_name: String, mesh: Mesh, all_positions: Array[Dictionary], size_filter: int) -> Array[MultiMeshInstance3D]:
	var by_chunk := {}
	for p in all_positions:
		if p["size"] != size_filter: continue
		var pos: Vector3 = p["pos"]
		var key := Vector2i(floori(pos.x / TREE_CHUNK), floori(pos.z / TREE_CHUNK))
		if not by_chunk.has(key):
			by_chunk[key] = [] as Array[Dictionary]
		by_chunk[key].append(p)
	var out: Array[MultiMeshInstance3D] = []
	for key in by_chunk:
		var mmi := _create_multimesh("%s_%d_%d" % [group_name, key.x, key.y], mesh, by_chunk[key], size_filter)
		if mmi: out.append(mmi)
	return out

func _create_multimesh(group_name: String, mesh: Mesh,
		all_positions: Array[Dictionary], size_filter: int) -> MultiMeshInstance3D:
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		if p["size"] == size_filter:
			filtered.append(p)
	if filtered.is_empty():
		return null

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = filtered.size()

	for i in range(filtered.size()):
		var data: Dictionary = filtered[i]
		var pos: Vector3 = data["pos"]
		var rot_y: float = data["rot_y"]
		var s: float = data["scale"]
		var t := Transform3D()
		t = t.scaled(Vector3(s, s, s))
		t = t.rotated(Vector3.UP, rot_y)
		t.origin = pos
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	add_child(mmi)
	return mmi

func _extract_mesh(scene_path: String) -> Mesh:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("TreeDecoration: No se pudo cargar: " + scene_path)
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

func _clear_all() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	for island_id in _island_visuals:
		for node in _island_visuals[island_id]:
			if is_instance_valid(node):
				node.queue_free()
	_island_visuals.clear()
	_island_tree_data.clear()
	_loaded_islands.clear()
	_gen_pending.clear()
	_gen_ready.clear()
	_spawned = false

func _clear_trees() -> void:
	_clear_all()
	for child in get_children():
		child.queue_free()
