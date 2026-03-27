extends Node3D

## ═══════════════════════════════════════════════════════════════════
##  SeabedDecoration — Fondo submarino del arrecife costero
##
##  Genera corales, rocas submarinas y algas en la zona del shelf
##  (plataforma costera somera) alrededor de cada isla.
##
##  Sigue el mismo patrón que BeachDecoration / LakeDecoration:
##   - Heightmap sampling para colocar objetos en el fondo
##   - MultiMesh para eficiencia máxima
##   - Thread para generación async
##   - Streaming por distancia de cámara
## ═══════════════════════════════════════════════════════════════════

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Corales")
@export_range(50, 1500) var coral_count: int = 600
@export var coral_spacing: float = 2.0

@export_group("Rocas Submarinas")
@export_range(30, 800) var rock_count: int = 350
@export var rock_spacing: float = 3.5

@export_group("Algas / Plantas")
@export_range(50, 1500) var seaweed_count: int = 500
@export var seaweed_spacing: float = 1.5

@export_group("Zona del Shelf")
## Profundidad mínima bajo el nivel del mar para colocar objetos
@export var min_depth: float = 0.1
## Profundidad máxima (después del drop-off ya no hay shelf)
@export var max_depth: float = 4.0

@export_group("Streaming")
@export var stream_distance: float = 250.0

# ── State ─────────────────────────────────────────────────────────
var _terrain: Node
var _rng: RandomNumberGenerator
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
var _heightmap_ref: Array = []
var _grid_size_cache: int = 0
var _cell_size_cache: float = 1.0
var _sea_level_cache: float = 0.0

# ── Meshes (generadas proceduralmente) ───────────────────────────
var _coral_meshes: Array[Mesh] = []
var _rock_meshes: Array[Mesh] = []
var _seaweed_meshes: Array[Mesh] = []

const CORAL_COLORS := [
	Color(1.0, 0.35, 0.20),   # coral naranja
	Color(1.0, 0.55, 0.10),   # coral amarillo-naranja
	Color(0.80, 0.20, 0.60),  # coral rosa-fucsia
	Color(0.95, 0.80, 0.20),  # coral amarillo
]
const SEAWEED_COLORS := [
	Color(0.10, 0.65, 0.25),  # verde mar
	Color(0.15, 0.55, 0.35),  # verde oscuro
	Color(0.25, 0.80, 0.50),  # verde brillante
	Color(0.08, 0.45, 0.55),  # verde teal
]
const ROCK_COLORS := [
	Color(0.55, 0.52, 0.45),
	Color(0.46, 0.43, 0.38),
	Color(0.63, 0.60, 0.52),
]

# ══════════════════════════════════════════════════════════════════
#  Ready / Init
# ══════════════════════════════════════════════════════════════════

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_initialize()

func _initialize() -> void:
	if _spawned: return

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("[🪸 Seabed] No se encontró el terreno en: %s" % str(terrain_path))
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("[🪸 Seabed] El terreno no tiene get_cell_height()")
		return

	_base_seed = decoration_seed
	if _base_seed == 0:
		if _terrain and "master_seed" in _terrain:
			_base_seed = _terrain.master_seed + 77777
		else:
			_base_seed = randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = _base_seed

	_heightmap_ref = _terrain._heights
	_grid_size_cache = _terrain.grid_size
	_cell_size_cache = _terrain.cell_size
	_sea_level_cache = _terrain.sea_level

	_build_procedural_meshes()

	_generate_island_data_sync(0)
	_load_island_visuals(0)
	_spawned = true

	if OS.is_debug_build():
		print("[🪸 Seabed] Inicializado: sea_level=%.1f" % _sea_level_cache)

# ══════════════════════════════════════════════════════════════════
#  Procedural Mesh Generation (low-poly, estilo Kenney)
# ══════════════════════════════════════════════════════════════════

func _make_material(col: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = 0.0
	return mat

func _build_procedural_meshes() -> void:
	# ── Corales: 4 tipos ─────────────────────────────────────────
	# Tipo A: coral tubular (cilindro que se estrecha arriba)
	var cyl_a := CylinderMesh.new()
	cyl_a.top_radius = 0.06; cyl_a.bottom_radius = 0.15
	cyl_a.height = 0.7; cyl_a.radial_segments = 5; cyl_a.rings = 1
	_coral_meshes.append(cyl_a)

	# Tipo B: coral tipo abanico (cono invertido ancho)
	var cyl_b := CylinderMesh.new()
	cyl_b.top_radius = 0.30; cyl_b.bottom_radius = 0.06
	cyl_b.height = 0.35; cyl_b.radial_segments = 6; cyl_b.rings = 1
	_coral_meshes.append(cyl_b)

	# Tipo C: coral puntudo (pirámide)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0; cone.bottom_radius = 0.18
	cone.height = 0.85; cone.radial_segments = 4; cone.rings = 1
	_coral_meshes.append(cone)

	# Tipo D: coral esférico / bola de coral
	var sphere := SphereMesh.new()
	sphere.radius = 0.25; sphere.height = 0.38
	sphere.radial_segments = 6; sphere.rings = 4
	_coral_meshes.append(sphere)

	# ── Rocas submarinas: 2 tamaños ──────────────────────────────
	var rock_s := SphereMesh.new()
	rock_s.radius = 0.22; rock_s.height = 0.32
	rock_s.radial_segments = 5; rock_s.rings = 3
	_rock_meshes.append(rock_s)

	var rock_m := SphereMesh.new()
	rock_m.radius = 0.42; rock_m.height = 0.55
	rock_m.radial_segments = 5; rock_m.rings = 3
	_rock_meshes.append(rock_m)

	var rock_l := SphereMesh.new()
	rock_l.radius = 0.70; rock_l.height = 0.80
	rock_l.radial_segments = 5; rock_l.rings = 3
	_rock_meshes.append(rock_l)

	# ── Algas: cilindros delgados y altos ────────────────────────
	var sg_a := CylinderMesh.new()
	sg_a.top_radius = 0.025; sg_a.bottom_radius = 0.05
	sg_a.height = 0.65; sg_a.radial_segments = 4; sg_a.rings = 1
	_seaweed_meshes.append(sg_a)

	var sg_b := CylinderMesh.new()
	sg_b.top_radius = 0.04; sg_b.bottom_radius = 0.06
	sg_b.height = 1.1; sg_b.radial_segments = 3; sg_b.rings = 1
	_seaweed_meshes.append(sg_b)

# ══════════════════════════════════════════════════════════════════
#  Process
# ══════════════════════════════════════════════════════════════════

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

# ══════════════════════════════════════════════════════════════════
#  Heightmap helpers
# ══════════════════════════════════════════════════════════════════

func _get_h(x: int, z: int) -> float:
	if z < 0 or z >= _heightmap_ref.size(): return -20.0
	var row: Array = _heightmap_ref[z]
	if x < 0 or x >= row.size(): return -20.0
	return row[x]

# ══════════════════════════════════════════════════════════════════
#  Data Generation
# ══════════════════════════════════════════════════════════════════

func _generate_island_data_sync(island_id: int) -> void:
	var shelf_cells := _find_shelf_cells(island_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 9871
	_island_data[island_id] = {
		"corals":  _generate_positions(rng, shelf_cells, coral_count,   coral_spacing,   false),
		"rocks":   _generate_positions(rng, shelf_cells, rock_count,    rock_spacing,    false),
		"seaweed": _generate_positions(rng, shelf_cells, seaweed_count, seaweed_spacing, true),
	}

func _request_island_generation(island_id: int) -> void:
	_gen_mutex.lock()
	if _gen_pending.has(island_id) or _island_data.has(island_id):
		_gen_mutex.unlock(); return
	_gen_pending[island_id] = true
	_gen_mutex.unlock()
	if _gen_thread and _gen_thread.is_started():
		_gen_thread.wait_to_finish()
	_gen_thread = Thread.new()
	_gen_thread.start(_thread_generate.bind(island_id))

func _thread_generate(island_id: int) -> void:
	var shelf_cells := _find_shelf_cells(island_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = _base_seed + island_id * 9871
	var data := {
		"corals":  _generate_positions(rng, shelf_cells, coral_count,   coral_spacing,   false),
		"rocks":   _generate_positions(rng, shelf_cells, rock_count,    rock_spacing,    false),
		"seaweed": _generate_positions(rng, shelf_cells, seaweed_count, seaweed_spacing, true),
	}
	_gen_mutex.lock()
	_island_data[island_id] = data
	_gen_pending.erase(island_id)
	_gen_ready.append(island_id)
	_gen_mutex.unlock()
	if OS.is_debug_build():
		print("[🪸 Seabed] Isla %d: %d corales, %d rocas, %d algas" % [
			island_id, data["corals"].size(), data["rocks"].size(), data["seaweed"].size()])

func _find_shelf_cells(island_id: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var island_gen = _terrain.get("_island_gen")
	var island_center := Vector2(0.5, 0.5)
	if island_gen and island_id < island_gen.islands.size():
		island_center = island_gen.islands[island_id].center

	var gs: int = _grid_size_cache
	var sea: float = _sea_level_cache
	var cx_grid: int = int(island_center.x * float(gs))
	var cz_grid: int = int(island_center.y * float(gs))
	var half: int = 220

	for z in range(maxi(2, cz_grid - half), mini(gs - 2, cz_grid + half)):
		for x in range(maxi(2, cx_grid - half), mini(gs - 2, cx_grid + half)):
			var h: float = _get_h(x, z)
			var depth: float = sea - h
			if depth < min_depth or depth > max_depth: continue
			# Not too far from island
			var local_cx := (float(x) - float(cx_grid)) / 350.0
			var local_cz := (float(z) - float(cz_grid)) / 350.0
			if Vector2(local_cx, local_cz).length() * 2.0 > 1.6: continue
			# Must have land nearby (shelf, not open sea)
			var has_land := false
			for dz in range(-8, 9):
				for dx in range(-8, 9):
					if _get_h(x + dx, z + dz) >= sea:
						has_land = true; break
				if has_land: break
			if has_land:
				cells.append(Vector2i(x, z))
	return cells

func _generate_positions(rng: RandomNumberGenerator, shelf_cells: Array[Vector2i],
		count: int, spacing: float, is_seaweed: bool) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	if shelf_cells.is_empty(): return positions

	var gs: int = _grid_size_cache
	var cs: float = _cell_size_cache
	var sea: float = _sea_level_cache
	var attempts := 0

	while positions.size() < count and attempts < count * 15:
		attempts += 1
		var idx := rng.randi_range(0, shelf_cells.size() - 1)
		var cell: Vector2i = shelf_cells[idx]
		var gx := cell.x + rng.randi_range(-2, 2)
		var gz := cell.y + rng.randi_range(-2, 2)
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2: continue

		var h: float = _terrain.get_cell_height(gx, gz)
		var depth: float = sea - h
		if depth < min_depth or depth > max_depth: continue

		if not is_seaweed:
			var sx := absf(_terrain.get_cell_height(gx+1, gz) - _terrain.get_cell_height(gx-1, gz)) / (2.0 * cs)
			var sz := absf(_terrain.get_cell_height(gx, gz+1) - _terrain.get_cell_height(gx, gz-1)) / (2.0 * cs)
			if sqrt(sx*sx + sz*sz) > 0.8: continue

		var wx := float(gx) * cs
		var wz := float(gz) * cs

		var too_close := false
		for i in range(maxi(0, positions.size() - 50), positions.size()):
			var op: Vector3 = positions[i]["pos"]
			if (wx-op.x)*(wx-op.x) + (wz-op.z)*(wz-op.z) < spacing * spacing:
				too_close = true; break
		if too_close: continue

		positions.append({
			"pos":   Vector3(wx, h, wz),
			"rot_y": rng.randf() * TAU,
			"scale": rng.randf_range(0.55, 1.6),
			"type":  rng.randi_range(0, 999),
			"depth": depth,
		})
	return positions

# ══════════════════════════════════════════════════════════════════
#  Visuals / MultiMesh
# ══════════════════════════════════════════════════════════════════

func _load_island_visuals(island_id: int) -> void:
	if _loaded_islands.has(island_id): return
	if not _island_data.has(island_id): return
	var data: Dictionary = _island_data[island_id]
	var visuals: Array[Node] = []

	for m_idx in range(_coral_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Coral_%d" % [island_id, m_idx],
			_coral_meshes[m_idx], data["corals"],
			m_idx, _coral_meshes.size(), CORAL_COLORS, false
		)
		if mmi: visuals.append(mmi)

	for m_idx in range(_rock_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_SubRock_%d" % [island_id, m_idx],
			_rock_meshes[m_idx], data["rocks"],
			m_idx, _rock_meshes.size(), ROCK_COLORS, false
		)
		if mmi: visuals.append(mmi)

	for m_idx in range(_seaweed_meshes.size()):
		var mmi := _create_multimesh(
			"I%d_Seaweed_%d" % [island_id, m_idx],
			_seaweed_meshes[m_idx], data["seaweed"],
			m_idx, _seaweed_meshes.size(), SEAWEED_COLORS, true
		)
		if mmi: visuals.append(mmi)

	_island_visuals[island_id] = visuals
	_loaded_islands[island_id] = true

func _unload_island_visuals(island_id: int) -> void:
	if not _island_visuals.has(island_id): return
	for node in _island_visuals[island_id]:
		if is_instance_valid(node): node.queue_free()
	_island_visuals.erase(island_id)
	_loaded_islands.erase(island_id)

func _create_multimesh(group_name: String, mesh: Mesh,
		all_positions: Array, mesh_idx: int, total_types: int,
		colors: Array, is_seaweed: bool) -> MultiMeshInstance3D:
	if mesh == null: return null
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		if int(p["type"]) % total_types == mesh_idx:
			filtered.append(p)
	if filtered.is_empty(): return null

	var mat := _make_material(colors[mesh_idx % colors.size()])

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = filtered.size()

	for i in range(filtered.size()):
		var d: Dictionary = filtered[i]
		var sy: float = d["scale"]
		if is_seaweed:
			sy *= lerpf(0.7, 1.5, clampf(d.get("depth", 0.5) / max_depth, 0.0, 1.0))
		var t := Transform3D()
		t = t.scaled(Vector3(d["scale"], sy, d["scale"]))
		t = t.rotated(Vector3.UP, d["rot_y"])
		t.origin = d["pos"]
		mm.set_instance_transform(i, t)

	# Assign unique material per multimesh
	var mesh_copy := mesh.duplicate() as Mesh
	mesh_copy.surface_set_material(0, mat)
	mm.mesh = mesh_copy

	var mmi := MultiMeshInstance3D.new()
	mmi.name = group_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

# ══════════════════════════════════════════════════════════════════
#  Streaming
# ══════════════════════════════════════════════════════════════════

func _update_streaming() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var island_gen = _terrain.get("_island_gen")
	if island_gen == null: return
	var cam_pos := cam.global_position
	for island in island_gen.islands:
		var island_id: int = island.id
		var gs: float = float(_terrain.grid_size)
		var cs: float = _cell_size_cache
		var wc := Vector3(island.center.x * gs * cs, 0, island.center.y * gs * cs)
		var dist: float = Vector2(cam_pos.x - wc.x, cam_pos.z - wc.z).length()
		if dist < stream_distance and not _loaded_islands.has(island_id):
			_request_island_generation(island_id)
		elif dist > stream_distance * 1.35 and _loaded_islands.has(island_id):
			if island_id != 0:
				_unload_island_visuals(island_id)

# ══════════════════════════════════════════════════════════════════
#  Clear
# ══════════════════════════════════════════════════════════════════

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
