extends Node3D

# ==============================================================================
#  BeachDecoration — Palmeras, piedras y troncos en las playas/costas
#  Adaptado de devgame para mg
# ==============================================================================

@export_group("General")
@export var terrain_path: NodePath
@export var decoration_seed: int = 0

@export_group("Palmeras")
@export_range(10, 500) var palm_count: int = 120
@export var palm_spacing: float = 4.0
@export var max_beach_height: float = 4.0
@export var max_slope: float = 1.2

@export_group("Piedras y Troncos")
@export_range(0, 400) var rock_count: int = 200
@export var rock_spacing: float = 2.5
@export_range(0, 200) var log_count: int = 80
@export var log_spacing: float = 5.0

const PALM_A := "res://assets/kenney/tree_palmTall.glb"
const PALM_B := "res://assets/kenney/tree_palmDetailedTall.glb"
const BEACH_ROCK_A := "res://assets/kenney/stone_smallA.glb"
const BEACH_ROCK_B := "res://assets/kenney/stone_smallB.glb"
const BEACH_LOG := "res://assets/kenney/log.glb"

var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false
var _beach_cells: Array[Vector2i] = []


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_spawn_decorations()


func _spawn_decorations() -> void:
	if _spawned:
		_clear()

	_terrain = get_node_or_null(terrain_path)
	if _terrain == null:
		push_warning("BeachDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("BeachDecoration: El terreno no tiene get_cell_height()")
		return

	var actual_seed := decoration_seed if decoration_seed != 0 else randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	_find_beach_cells()
	if _beach_cells.is_empty():
		push_warning("BeachDecoration: No se encontraron playas")
		return

	# print("BeachDecoration: %d celdas de playa encontradas" % _beach_cells.size())

	var palm_mesh_a: Mesh = _extract_mesh(PALM_A)
	var palm_mesh_b: Mesh = _extract_mesh(PALM_B)
	var rock_mesh_a: Mesh = _extract_mesh(BEACH_ROCK_A)
	var rock_mesh_b: Mesh = _extract_mesh(BEACH_ROCK_B)
	var log_mesh: Mesh = _extract_mesh(BEACH_LOG)

	if palm_mesh_a == null or palm_mesh_b == null:
		push_warning("BeachDecoration: No se pudo cargar mesh de palmera")
		return

	var palm_positions := _generate_beach_positions(palm_count, palm_spacing)
	if palm_mesh_a:
		_create_multimesh("Palms_A", palm_mesh_a, palm_positions, 0, 2)
	if palm_mesh_b:
		_create_multimesh("Palms_B", palm_mesh_b, palm_positions, 1, 2)

	if rock_mesh_a and rock_mesh_b:
		var rock_positions := _generate_beach_positions(rock_count, rock_spacing)
		_create_multimesh("BeachRocks_A", rock_mesh_a, rock_positions, 0, 2)
		_create_multimesh("BeachRocks_B", rock_mesh_b, rock_positions, 1, 2)

	if log_mesh:
		var log_positions := _generate_beach_positions(log_count, log_spacing)
		_create_multimesh("BeachLogs", log_mesh, log_positions, 0, 1)

	_spawned = true
	# print("BeachDecoration: %d palmeras, %d piedras, %d troncos" %
	# 	[palm_positions.size(), rock_count, log_count])


func _find_beach_cells() -> void:
	_beach_cells.clear()
	var gs: int = _terrain.grid_size
	var sea: float = _terrain.sea_level

	for z in range(3, gs - 3):
		for x in range(3, gs - 3):
			var h: float = _terrain.get_cell_height(x, z)
			if h < sea or h > sea + max_beach_height:
				continue

			var nx := float(x) / float(gs) - 0.5
			var nz := float(z) / float(gs) - 0.5
			var dist_from_center := Vector2(nx, nz).length() * 2.0
			if dist_from_center < 0.55:
				continue

			var has_water := false
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					if dx == 0 and dz == 0:
						continue
					var check_x := x + dx
					var check_z := z + dz
					if check_x < 0 or check_x > gs or check_z < 0 or check_z > gs:
						continue
					var nh: float = _terrain.get_cell_height(check_x, check_z)
					if nh < sea:
						has_water = true
						break
				if has_water:
					break

			if has_water:
				_beach_cells.append(Vector2i(x, z))


func _generate_beach_positions(count: int, spacing: float) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level

	var attempts := 0
	var max_attempts := count * 12

	while positions.size() < count and attempts < max_attempts:
		attempts += 1
		var beach_idx := _rng.randi_range(0, _beach_cells.size() - 1)
		var beach_cell: Vector2i = _beach_cells[beach_idx]
		var offset_x := _rng.randi_range(-3, 3)
		var offset_z := _rng.randi_range(-3, 3)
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

		var type_idx := _rng.randi_range(0, 99)
		var rot_y := _rng.randf() * TAU
		var scale_var := _rng.randf_range(0.8, 1.4)

		positions.append({
			"pos": Vector3(wx, h, wz),
			"rot_y": rot_y,
			"scale": scale_var,
			"type": type_idx
		})

	return positions


func _create_multimesh(group_name: String, mesh: Mesh,
		all_positions: Array[Dictionary], mesh_idx: int, total_types: int) -> void:
	var filtered: Array[Dictionary] = []
	for p in all_positions:
		var t: int = p["type"] % total_types
		if t == mesh_idx:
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
	for child in get_children():
		child.queue_free()
	_spawned = false
