extends Node3D

# ==============================================================================
#  LakeDecoration — Coloca rocas y césped alrededor de lagos interiores
#  Adaptado de devgame para mg
# ==============================================================================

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

const ROCK_A := "res://assets/kenney/stone_smallA.glb"
const ROCK_B := "res://assets/kenney/stone_smallB.glb"
const ROCK_C := "res://assets/kenney/stone_largeA.glb"
const GRASS_SMALL := "res://assets/kenney/grass.glb"
const GRASS_LARGE := "res://assets/kenney/grass_leafsLarge.glb"
const GRASS_LEAFS := "res://assets/kenney/plant_flatTall.glb"

var _terrain: Node
var _rng: RandomNumberGenerator
var _spawned := false
var _shore_cells: Array[Vector2i] = []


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
		push_warning("LakeDecoration: No se encontró el terreno")
		return
	if not _terrain.has_method("get_cell_height"):
		push_warning("LakeDecoration: El terreno no tiene get_cell_height()")
		return

	var actual_seed := decoration_seed if decoration_seed != 0 else randi()
	_rng = RandomNumberGenerator.new()
	_rng.seed = actual_seed

	_find_shore_cells()
	if _shore_cells.is_empty():
		push_warning("LakeDecoration: No se encontraron orillas")
		return

	# print("LakeDecoration: %d celdas de orilla encontradas" % _shore_cells.size())

	var rock_meshes: Array[Mesh] = []
	rock_meshes.append(_extract_mesh(ROCK_A))
	rock_meshes.append(_extract_mesh(ROCK_B))
	rock_meshes.append(_extract_mesh(ROCK_C))

	var grass_meshes: Array[Mesh] = []
	grass_meshes.append(_extract_mesh(GRASS_SMALL))
	grass_meshes.append(_extract_mesh(GRASS_LARGE))
	grass_meshes.append(_extract_mesh(GRASS_LEAFS))

	for m in rock_meshes:
		if m == null:
			push_warning("LakeDecoration: No se pudo cargar algún mesh de roca")
			return
	for m in grass_meshes:
		if m == null:
			push_warning("LakeDecoration: No se pudo cargar algún mesh de césped")
			return

	var rock_positions := _generate_shore_positions(rock_count, rock_water_range, rock_spacing)
	for i in range(rock_meshes.size()):
		_create_multimesh("Rocks_%d" % i, rock_meshes[i], rock_positions, i, rock_meshes.size())

	var grass_positions := _generate_shore_positions(grass_count, grass_water_range, grass_spacing)
	for i in range(grass_meshes.size()):
		_create_multimesh("Grass_%d" % i, grass_meshes[i], grass_positions, i, grass_meshes.size())

	_spawned = true
	# print("LakeDecoration: %d rocas + %d hierbas colocadas" %
	# 	[rock_positions.size(), grass_positions.size()])


func _find_shore_cells() -> void:
	_shore_cells.clear()
	var gs: int = _terrain.grid_size
	var sea: float = _terrain.sea_level

	for z in range(3, gs - 3):
		for x in range(3, gs - 3):
			var h: float = _terrain.get_cell_height(x, z)
			if h < sea or h > sea + 6.0:
				continue

			var nx := float(x) / float(gs) - 0.5
			var nz := float(z) / float(gs) - 0.5
			var dist_from_center := Vector2(nx, nz).length() * 2.0
			if dist_from_center > 0.70:
				continue

			var water_neighbors := 0
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if dx == 0 and dz == 0:
						continue
					var nh: float = _terrain.get_cell_height(x + dx, z + dz)
					if nh < sea:
						water_neighbors += 1

			if water_neighbors >= 3:
				_shore_cells.append(Vector2i(x, z))


func _generate_shore_positions(count: int, max_range: float,
		min_dist: float) -> Array[Dictionary]:
	var positions: Array[Dictionary] = []
	var gs: int = _terrain.grid_size
	var cs: float = _terrain.cell_size
	var sea: float = _terrain.sea_level

	var attempts := 0
	var max_attempts := count * 10

	while positions.size() < count and attempts < max_attempts:
		attempts += 1
		var shore_idx := _rng.randi_range(0, _shore_cells.size() - 1)
		var shore_cell: Vector2i = _shore_cells[shore_idx]
		var offset_x := _rng.randf_range(-max_range, max_range)
		var offset_z := _rng.randf_range(-max_range, max_range)
		var gx := shore_cell.x + int(offset_x)
		var gz := shore_cell.y + int(offset_z)
		if gx < 2 or gx >= gs - 2 or gz < 2 or gz >= gs - 2:
			continue
		var h: float = _terrain.get_cell_height(gx, gz)
		if h < sea + 0.2:
			continue
		if h > sea + 5.0:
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

		var type_idx := _rng.randi_range(0, 99)
		var rot_y := _rng.randf() * TAU
		var scale_var := _rng.randf_range(1.2, 2.8)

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
	for child in get_children():
		child.queue_free()
	_spawned = false
