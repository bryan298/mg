extends Node3D

# ==============================================================================
#  VegetationSpawner — Coloca pinos y árboles redondos en el terreno
#  Adaptado de devgame para mg — usa MultiMeshInstance3D
# ==============================================================================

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

@export_group("Bosquecillos Densos")
@export_range(0, 40) var grove_count: int = 20
@export_range(5, 80) var grove_trees_min: int = 30
@export_range(10, 120) var grove_trees_max: int = 65
@export var grove_radius: float = 12.0
@export var grove_spacing: float = 1.2

# ── Modelos (rutas de mg) ─────────────────────────────────────
const PINE_SMALL := "res://assets/kenney/tree_pineSmallA.glb"
const PINE_MEDIUM := "res://assets/kenney/tree_pineDefaultA.glb"
const PINE_LARGE := "res://assets/kenney/tree_pineTallA_detailed.glb"
const TREE_SMALL := "res://assets/kenney/tree_small.glb"
const TREE_MEDIUM := "res://assets/kenney/tree_default.glb"
const TREE_LARGE := "res://assets/kenney/tree_oak.glb"

var _terrain: Node
var _cluster_noise: FastNoiseLite
var _rng: RandomNumberGenerator
var _spawned := false


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_spawn_vegetation()


func respawn() -> void:
	_clear_trees()
	_spawn_vegetation()


func _spawn_vegetation() -> void:
	if _spawned:
		_clear_trees()

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("VegetationSpawner: No se encontró el terreno en terrain_path")
		return

	if not _terrain.has_method("get_cell_height"):
		push_warning("VegetationSpawner: El nodo terreno no tiene get_cell_height()")
		return

	var actual_seed := vegetation_seed if vegetation_seed != 0 else randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	_cluster_noise = FastNoiseLite.new()
	_cluster_noise.seed = actual_seed + 777
	_cluster_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cluster_noise.frequency = cluster_frequency
	_cluster_noise.fractal_octaves = 3

	var pine_meshes: Array[Mesh] = []
	var tree_meshes: Array[Mesh] = []
	pine_meshes.append(_extract_mesh(PINE_SMALL))
	pine_meshes.append(_extract_mesh(PINE_MEDIUM))
	pine_meshes.append(_extract_mesh(PINE_LARGE))
	tree_meshes.append(_extract_mesh(TREE_SMALL))
	tree_meshes.append(_extract_mesh(TREE_MEDIUM))
	tree_meshes.append(_extract_mesh(TREE_LARGE))

	for m in pine_meshes:
		if m == null:
			push_warning("VegetationSpawner: No se pudo cargar algún mesh de pino")
			return
	for m in tree_meshes:
		if m == null:
			push_warning("VegetationSpawner: No se pudo cargar algún mesh de árbol")
			return

	var positions := _generate_positions()
	var grove_positions := _generate_groves()
	positions.append_array(grove_positions)

	var pine_positions: Array[Dictionary] = []
	var tree_positions: Array[Dictionary] = []

	for pos_data in positions:
		if _rng.randf() < pine_ratio:
			pine_positions.append(pos_data)
		else:
			tree_positions.append(pos_data)

	_create_multimesh_group("Pines_Small", pine_meshes[0], pine_positions, 0)
	_create_multimesh_group("Pines_Medium", pine_meshes[1], pine_positions, 1)
	_create_multimesh_group("Pines_Large", pine_meshes[2], pine_positions, 2)
	_create_multimesh_group("Trees_Small", tree_meshes[0], tree_positions, 0)
	_create_multimesh_group("Trees_Medium", tree_meshes[1], tree_positions, 1)
	_create_multimesh_group("Trees_Large", tree_meshes[2], tree_positions, 2)

	_spawned = true
	print("VegetationSpawner: %d árboles colocados (%d pinos, %d redondos)" %
		[positions.size(), pine_positions.size(), tree_positions.size()])


func _generate_positions() -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level
	var mh: float = _terrain.max_height
	var rs: float = _terrain.relief_scale

	var attempts := 0
	var max_attempts := tree_count * 8

	while positions.size() < tree_count and attempts < max_attempts:
		attempts += 1
		var gx := _rng.randi_range(2, gs - 2)
		var gz := _rng.randi_range(2, gs - 2)
		var h: float = _terrain.get_cell_height(gx, gz)
		if h < sea + min_height_above_sea:
			continue
		var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
		if h_norm > max_height_norm:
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

		var nx := float(gx) / float(gs)
		var nz := float(gz) / float(gs)
		var cx := nx - 0.5
		var cz := nz - 0.5
		var city_dist := Vector2(cx, cz).length() * 2.0
		if city_dist < city_clear_radius:
			continue

		var cv1 := (_cluster_noise.get_noise_2d(float(gx), float(gz)) + 1.0) * 0.5
		var cv2 := (_cluster_noise.get_noise_2d(float(gx) * 2.3 + 500.0, float(gz) * 2.3 + 500.0) + 1.0) * 0.5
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

		var size_roll := _rng.randf()
		var size_idx: int
		if size_roll < 0.25:
			size_idx = 0
		elif size_roll < 0.75:
			size_idx = 1
		else:
			size_idx = 2

		var rot_y := _rng.randf() * TAU
		var scale_var := _rng.randf_range(0.8, 1.2)

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rot_y,
			"scale": scale_var,
			"size": size_idx
		})

	return positions


func _generate_groves() -> Array[Dictionary]:
	var grove_trees: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level
	var mh: float = _terrain.max_height
	var rs: float = _terrain.relief_scale

	for _g in range(grove_count):
		var center_gx := 0
		var center_gz := 0
		var found_center := false

		for _attempt in range(80):
			var gx := _rng.randi_range(5, gs - 5)
			var gz := _rng.randi_range(5, gs - 5)
			var h: float = _terrain.get_cell_height(gx, gz)
			var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
			if h < sea + min_height_above_sea:
				continue
			if h_norm > max_height_norm:
				continue
			var nx := float(gx) / float(gs)
			var nz := float(gz) / float(gs)
			var city_dist := Vector2(nx - 0.5, nz - 0.5).length() * 2.0
			if city_dist < city_clear_radius:
				continue
			center_gx = gx
			center_gz = gz
			found_center = true
			break

		if not found_center:
			continue

		var count := _rng.randi_range(grove_trees_min, grove_trees_max)
		var grove_local: Array[Dictionary] = []

		for _t in range(count * 3):
			if grove_local.size() >= count:
				break
			var angle := _rng.randf() * TAU
			var dist := _rng.randf() * grove_radius
			dist = dist * dist / grove_radius
			var offset_x := cos(angle) * dist
			var offset_z := sin(angle) * dist
			var gx := center_gx + int(offset_x / cs)
			var gz := center_gz + int(offset_z / cs)
			if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2:
				continue
			var h: float = _terrain.get_cell_height(gx, gz)
			if h < sea + 0.5:
				continue
			var h_norm := clampf(h / (mh * rs), 0.0, 1.0)
			if h_norm > max_height_norm + 0.05:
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
			for other in grove_local:
				var op: Vector3 = other["pos"]
				var dx := wx - op.x
				var dz := wz - op.z
				if dx * dx + dz * dz < grove_spacing * grove_spacing:
					too_close = true
					break
			if too_close:
				continue

			var size_roll := _rng.randf()
			var size_idx: int
			if size_roll < 0.2:
				size_idx = 0
			elif size_roll < 0.7:
				size_idx = 1
			else:
				size_idx = 2
			var rot_y := _rng.randf() * TAU
			var scale_var := _rng.randf_range(0.75, 1.15)
			grove_local.append({
				"pos": Vector3(wx, h, wz),
				"rot_y": rot_y,
				"scale": scale_var,
				"size": size_idx
			})

		grove_trees.append_array(grove_local)

	print("VegetationSpawner: %d árboles en %d bosquecillos densos" %
		[grove_trees.size(), grove_count])
	return grove_trees


func _create_multimesh_group(group_name: String, mesh: Mesh,
		all_positions: Array[Dictionary], size_filter: int) -> void:
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		if p["size"] == size_filter:
			filtered.append(p)

	if filtered.is_empty():
		return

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


func _extract_mesh(scene_path: String) -> Mesh:
	var packed := load(scene_path) as PackedScene
	if packed == null:
		push_warning("VegetationSpawner: No se pudo cargar: " + scene_path)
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


func _clear_trees() -> void:
	for child in get_children():
		child.queue_free()
	_spawned = false
