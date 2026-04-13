extends Node3D

@export_group("General")
@export var terrain_path: NodePath
@export_range(5000, 120000) var grass_count: int = 50000
@export var grass_seed: int = 0

@export_group("Distribución")
@export var min_height_above_sea: float = 1.0
@export var max_height_norm: float = 0.32
@export var max_slope: float = 1.2
@export var city_clear_radius: float = 0.15
@export var cluster_frequency: float = 0.018
@export_range(0.0, 1.0) var cluster_density: float = 0.55

@export_group("Forma")
@export var tuft_width: float = 0.10
@export var tuft_height_min: float = 0.06
@export var tuft_height_max: float = 0.18

@export_group("Parches Densos")
@export_range(0, 50) var patch_count: int = 25
@export_range(80, 400) var patch_grass_min: int = 120
@export_range(150, 600) var patch_grass_max: int = 280
@export var patch_radius: float = 15.0

@export_group("Streaming")
@export var stream_distance: float = 400.0

var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false
var _grass_material: ShaderMaterial
var _grass_mesh: ArrayMesh

var _island_grass_data: Dictionary = {}
var _island_visuals: Dictionary = {}
var _loaded_islands: Dictionary = {}

var _stream_timer: float = 0.0
const STREAM_CHECK_INTERVAL: float = 1.0

# Thread-based generation
var _gen_thread: Thread = null
var _gen_pending: Dictionary = {}
var _gen_ready: Array[int] = []
var _gen_mutex: Mutex = Mutex.new()
var _heightmap_ref: PackedFloat32Array = PackedFloat32Array()
var _hw_cache: int = 0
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
	await get_tree().process_frame
	_initialize()

func _initialize() -> void:
	if _spawned: return

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("GrassDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("GrassDecoration: El terreno no tiene get_cell_height()")
		return

	var actual_seed := grass_seed
	if actual_seed == 0:
		if _terrain and "master_seed" in _terrain:
			actual_seed = _terrain.master_seed + 22222
		else:
			actual_seed = randi()
	_base_seed_cache = actual_seed
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	_create_grass_material()
	_grass_mesh = _build_tuft_mesh()

	_heightmap_ref = _terrain._heights
	_hw_cache = _terrain._hw
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level
	_max_height_cache = _terrain.max_height
	_relief_scale_cache = _terrain.relief_scale

	var _t_grass := Time.get_ticks_msec()
	_generate_island_data_sync(0)
	_load_island_visuals(0)
	print("[PERF] GrassDecoration island0: %d ms" % (Time.get_ticks_msec() - _t_grass))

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

## ============================================================
## Generation
## ============================================================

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

	var island_seed: int = _base_seed_cache + island_id * 8123
	var positions := _generate_positions_pure(island_seed, island_center)
	var patches := _generate_patches_pure(island_seed + 100, island_center)
	positions.append_array(patches)
	_island_grass_data[island_id] = positions


func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id):
		_gen_mutex.unlock()
		return
	if _island_grass_data.has(island_id):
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

	var island_seed: int = _base_seed_cache + island_id * 8123
	var positions := _generate_positions_pure(island_seed, island_center)
	var patches := _generate_patches_pure(island_seed + 100, island_center)
	positions.append_array(patches)

	_gen_mutex.lock()
	_island_grass_data[island_id] = positions
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()



func _generate_positions_pure(island_seed: int, island_center: Vector2) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var mh: float = _max_height_cache
	var rs: float = _relief_scale_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed

	var cluster := FastNoiseLite.new()
	cluster.seed = _base_seed_cache + 555
	cluster.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cluster.frequency = cluster_frequency
	cluster.fractal_octaves = 3

	var density := FastNoiseLite.new()
	density.seed = _base_seed_cache + 999
	density.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	density.frequency = 0.04

	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half: int = 175
	var min_gx: int = maxi(2, cx_grid - half)
	var max_gx: int = mini(gs - 2, cx_grid + half)
	var min_gz: int = maxi(2, cz_grid - half)
	var max_gz: int = mini(gs - 2, cz_grid + half)

	var attempts := 0
	var max_attempts := grass_count * 5

	while positions.size() < grass_count and attempts < max_attempts:
		attempts += 1

		var gx := rng.randi_range(min_gx, max_gx)
		var gz := rng.randi_range(min_gz, max_gz)
		var wx: float = float(gx) * cs
		var wz: float = float(gz) * cs
		var h: float = _get_h(gx, gz)
		if h < sea + min_height_above_sea: continue
		var h_norm: float = clampf(h / (mh * rs), 0.0, 1.0)
		if h_norm > max_height_norm: continue

		var h_l := _get_h(gx - 1, gz)
		var h_r := _get_h(gx + 1, gz)
		var h_u := _get_h(gx, gz - 1)
		var h_d := _get_h(gx, gz + 1)
		var slope: float = sqrt(pow((h_r - h_l) / (2.0 * cs), 2) + pow((h_d - h_u) / (2.0 * cs), 2))
		if slope > max_slope: continue

		var local_cx := (float(gx) - float(cx_grid)) / 350.0
		var local_cz := (float(gz) - float(cz_grid)) / 350.0
		if Vector2(local_cx, local_cz).length() * 2.0 < city_clear_radius: continue

		var cv: float = (cluster.get_noise_2d(wx, wz) + 1.0) * 0.5
		if cv < cluster_density: continue

		var local_density: float = (density.get_noise_2d(wx, wz) + 1.0) * 0.5
		if rng.randf() > local_density * 0.8 + 0.2: continue

		var height_scale: float = rng.randf_range(tuft_height_min, tuft_height_max)
		height_scale *= lerpf(1.2, 0.6, h_norm / max_height_norm)

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"height": height_scale,
			"scale": rng.randf_range(0.8, 1.2),
		})

	return positions

func _generate_patches_pure(island_seed: int, island_center: Vector2) -> Array[Dictionary]:
	var patch_grass: Array[Dictionary] = []
	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var mh: float = _max_height_cache
	var rs: float = _relief_scale_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = island_seed

	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half: int = 160
	var min_gx: int = maxi(8, cx_grid - half)
	var max_gx: int = mini(gs - 8, cx_grid + half)
	var min_gz: int = maxi(8, cz_grid - half)
	var max_gz: int = mini(gs - 8, cz_grid + half)

	for _p in range(patch_count):
		var center_wx: float = 0.0
		var center_wz: float = 0.0
		var _found: bool = false

		for _attempt in range(60):
			var gx := rng.randi_range(min_gx, max_gx)
			var gz := rng.randi_range(min_gz, max_gz)
			var h: float = _get_h(gx, gz)
			var h_norm: float = clampf(h / (mh * rs), 0.0, 1.0)
			if h < sea + min_height_above_sea or h_norm > max_height_norm: continue
			var local_cx := (float(gx) - float(cx_grid)) / 350.0
			var local_cz := (float(gz) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 < city_clear_radius: continue
			var h_l := _get_h(gx - 1, gz)
			var h_r := _get_h(gx + 1, gz)
			if absf(h_r - h_l) / (2.0 * cs) > 0.8: continue
			center_wx = float(gx) * cs
			center_wz = float(gz) * cs
			_found = true
			break

		if not _found: continue

		var count: int = rng.randi_range(patch_grass_min, patch_grass_max)
		for _g in range(count):
			var angle: float = rng.randf() * TAU
			var dist: float = sqrt(rng.randf()) * patch_radius
			var wx: float = center_wx + cos(angle) * dist
			var wz: float = center_wz + sin(angle) * dist
			var gx: int = clampi(int(wx / cs), 1, gs - 1)
			var gz: int = clampi(int(wz / cs), 1, gs - 1)
			var h: float = _get_h(gx, gz)
			if h < sea + 0.5: continue

			patch_grass.append({
				"pos": Vector3(wx, h, wz),
				"rot_y": rng.randf() * TAU,
				"height": rng.randf_range(tuft_height_min * 0.9, tuft_height_max * 0.85),
				"scale": rng.randf_range(0.7, 1.1),
			})

	return patch_grass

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
	if not _island_grass_data.has(island_id): return

	var positions: Array = _island_grass_data[island_id]
	if positions.is_empty():
		_loaded_islands[island_id] = true
		return

	var mmi := _create_grass_multimesh(positions, "I%d_Grass" % island_id)
	if mmi != null:
		_island_visuals[island_id] = [mmi]
	_loaded_islands[island_id] = true



func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id): return
	for node in _island_visuals[island_id]:
		if is_instance_valid(node): node.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

## ============================================================
## Visual creation
## ============================================================

func _create_grass_material() -> void:
	_grass_material = ShaderMaterial.new()
	if ResourceLoader.exists("res://assets/shaders/grass_blade.gdshader"):
		_grass_material.shader = load("res://assets/shaders/grass_blade.gdshader")

func _create_grass_multimesh(positions: Array, group_name: String) -> MultiMeshInstance3D:
	if _grass_mesh == null: return null

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_mesh
	mm.instance_count = positions.size()

	for i in range(positions.size()):
		var data: Dictionary = positions[i]
		var pos: Vector3 = data["pos"]
		var rot_y: float = data["rot_y"]
		var s: float = data["scale"]
		var bh: float = data["height"]
		var t := Transform3D()
		t = t.scaled(Vector3(s, bh / tuft_height_min * s, s))
		t = t.rotated(Vector3.UP, rot_y)
		t.origin = pos
		mm.set_instance_transform(i, t)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _grass_material:
		_grass_mesh.surface_set_material(0, _grass_material)
	add_child(mmi)
	return mmi

func _build_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = tuft_width * 0.5
	var h: float = tuft_height_min
	var tip_w: float = w * 0.15

	for blade_idx in range(3):
		var angle: float = float(blade_idx) * PI / 3.0
		var ca: float = cos(angle)
		var sa: float = sin(angle)
		var b0 := Vector3(-w * ca, 0.0, -w * sa)
		var b1 := Vector3( w * ca, 0.0,  w * sa)
		var m0 := Vector3(-w * 0.6 * ca, h * 0.5, -w * 0.6 * sa)
		var m1 := Vector3( w * 0.6 * ca, h * 0.5,  w * 0.6 * sa)
		_add_quad(st, b0, b1, m1, m0, 0.0, 0.5)
		var t0 := Vector3(-tip_w * ca, h, -tip_w * sa)
		var t1 := Vector3( tip_w * ca, h,  tip_w * sa)
		_add_quad(st, m0, m1, t1, t0, 0.5, 1.0)

	return st.commit()

func _add_quad(st: SurfaceTool, bl: Vector3, br: Vector3, top_r: Vector3, tl: Vector3,
		uv_y_bottom: float, uv_y_top: float) -> void:
	var n := Vector3(0.0, 1.0, 0.0)
	st.set_uv(Vector2(0.0, uv_y_bottom)); st.set_normal(n); st.add_vertex(bl)
	st.set_uv(Vector2(0.0, uv_y_top)); st.set_normal(n); st.add_vertex(tl)
	st.set_uv(Vector2(1.0, uv_y_bottom)); st.set_normal(n); st.add_vertex(br)
	st.set_uv(Vector2(1.0, uv_y_bottom)); st.set_normal(n); st.add_vertex(br)
	st.set_uv(Vector2(0.0, uv_y_top)); st.set_normal(n); st.add_vertex(tl)
	st.set_uv(Vector2(1.0, uv_y_top)); st.set_normal(n); st.add_vertex(top_r)

func _clear_all() -> void:
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	for island_id in _island_visuals:
		for node in _island_visuals[island_id]:
			if is_instance_valid(node): node.queue_free()
	_island_visuals.clear()
	_island_grass_data.clear()
	_loaded_islands.clear()
	_gen_pending.clear()
	_gen_ready.clear()
	_spawned = false
