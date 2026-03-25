extends Node3D

@export_group("Nubes")
@export_range(8, 50) var cloud_count: int = 22
@export var cloud_altitude_min: float = 40.0
@export var cloud_altitude_max: float = 58.0
@export var cloud_area: float = 300.0
@export_range(0.5, 8.0) var drift_speed: float = 2.5

@export_group("Forma")
@export_range(2, 8) var puffs_min: int = 3
@export_range(4, 14) var puffs_max: int = 8
@export_range(1.0, 15.0) var puff_radius_min: float = 3.0
@export_range(5.0, 25.0) var puff_radius_max: float = 10.0
@export_range(0.15, 0.5) var puff_flatness: float = 0.28

@export_group("Visual")
@export var cloud_color_day: Color = Color(0.95, 0.96, 0.98, 0.85)
@export var cloud_color_dawn: Color = Color(1.0, 0.70, 0.42, 0.88)
@export var cloud_color_sunset: Color = Color(1.0, 0.55, 0.30, 0.90)
@export var cloud_color_night: Color = Color(0.18, 0.20, 0.32, 0.50)

var _clouds: Array[Dictionary] = []
var _cloud_material: StandardMaterial3D
var _rng: RandomNumberGenerator
var _world_center: Vector3
var _wind_direction: Vector2
var _gm: Node = null

var _puff_mesh_small: SphereMesh
var _puff_mesh_medium: SphereMesh
var _puff_mesh_large: SphereMesh

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")

	var world = get_tree().get_first_node_in_group("world")
	if world and "grid_size" in world:
		var gs: float = float(world.grid_size)
		# Centrar nubes en la isla del jugador
		var island_gen = world.get("_island_gen")
		if island_gen and not island_gen.islands.is_empty():
			var pc = island_gen.islands[0].center
			_world_center = Vector3(pc.x * gs, 0, pc.y * gs)
		else:
			_world_center = Vector3(gs * 0.5, 0, gs * 0.5)
	else:
		_world_center = Vector3(175, 0, 175)

	_rng = RandomNumberGenerator.new()
	_rng.seed = randi()

	var wind_angle: float = _rng.randf_range(0.3, 1.2)
	_wind_direction = Vector2(cos(wind_angle), sin(wind_angle)).normalized()

	_create_shared_resources()
	_generate_clouds()

	if OS.is_debug_build():
		var total_puffs: int = 0
		for c in _clouds:
			total_puffs += c["node"].get_child_count()
		print("[☁️ Nubes] %d nubes, %d puffs totales" % [_clouds.size(), total_puffs])

func _create_shared_resources() -> void:
	_cloud_material = StandardMaterial3D.new()
	_cloud_material.albedo_color = cloud_color_day
	_cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloud_material.no_depth_test = false
	_cloud_material.render_priority = 10

	_puff_mesh_small = _make_puff_mesh(2.5, 6, 3)
	_puff_mesh_medium = _make_puff_mesh(4.0, 8, 4)
	_puff_mesh_large = _make_puff_mesh(6.5, 8, 4)

func _make_puff_mesh(radius: float, segments: int, rings: int) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * puff_flatness
	mesh.radial_segments = segments
	mesh.rings = rings
	mesh.material = _cloud_material
	return mesh

func _generate_clouds() -> void:
	for i in range(cloud_count):
		var cloud_node := Node3D.new()
		cloud_node.name = "Cloud_%d" % i

		var angle: float = _rng.randf() * TAU
		var dist: float = _rng.randf() * cloud_area
		var altitude: float = _rng.randf_range(cloud_altitude_min, cloud_altitude_max)
		var pos := Vector3(
			_world_center.x + cos(angle) * dist,
			altitude,
			_world_center.z + sin(angle) * dist
		)
		cloud_node.position = pos

		var num_puffs: int = _rng.randi_range(puffs_min, puffs_max)
		var cloud_spread: float = _rng.randf_range(puff_radius_min, puff_radius_max)

		for _p in range(num_puffs):
			var puff := MeshInstance3D.new()
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

			var size_roll: float = _rng.randf()
			if size_roll < 0.3:
				puff.mesh = _puff_mesh_small
			elif size_roll < 0.75:
				puff.mesh = _puff_mesh_medium
			else:
				puff.mesh = _puff_mesh_large

			var px: float = _rng.randf_range(-cloud_spread, cloud_spread) * 0.8
			var pz: float = _rng.randf_range(-cloud_spread, cloud_spread) * 0.8
			var py: float = _rng.randf_range(-cloud_spread * 0.15, cloud_spread * 0.25)
			puff.position = Vector3(px, py, pz)

			var s: float = _rng.randf_range(0.6, 1.4)
			puff.scale = Vector3(s, s * _rng.randf_range(0.7, 1.0), s)

			puff.rotation.y = _rng.randf() * TAU

			cloud_node.add_child(puff)

		add_child(cloud_node)

		var speed_var: float = _rng.randf_range(0.7, 1.3)

		_clouds.append({
			"node": cloud_node,
			"speed": drift_speed * speed_var,
			"base_altitude": altitude,
			"bob_phase": _rng.randf() * TAU,
			"bob_speed": _rng.randf_range(0.15, 0.35),
			"bob_amplitude": _rng.randf_range(0.3, 1.0),
		})

func _process(delta: float) -> void:
	if _clouds.is_empty(): return

	var wind_3d := Vector3(_wind_direction.x, 0, _wind_direction.y)
	var time: float = Time.get_ticks_msec() / 1000.0

	for cloud in _clouds:
		var node: Node3D = cloud["node"]
		if not is_instance_valid(node): continue

		node.position += wind_3d * cloud["speed"] * delta

		var bob: float = sin(time * cloud["bob_speed"] + cloud["bob_phase"]) * cloud["bob_amplitude"]
		node.position.y = cloud["base_altitude"] + bob

		var rel := Vector2(node.position.x - _world_center.x, node.position.z - _world_center.z)
		if rel.length() > cloud_area * 1.3:
			var new_angle: float = atan2(-_wind_direction.y, -_wind_direction.x) + _rng.randf_range(-0.8, 0.8)
			var new_dist: float = cloud_area * _rng.randf_range(0.8, 1.2)
			node.position.x = _world_center.x + cos(new_angle) * new_dist
			node.position.z = _world_center.z + sin(new_angle) * new_dist
			cloud["base_altitude"] = _rng.randf_range(cloud_altitude_min, cloud_altitude_max)

	if Engine.get_frames_drawn() % 10 == 0:
		_update_cloud_color()

func _update_cloud_color() -> void:
	if not _gm: return
	if not _gm.has_method("get_precise_hour"): return

	var h: float = _gm.get_precise_hour()
	var target_color: Color

	if h >= 5.5 and h < 7.0:
		var t: float = (h - 5.5) / 1.5
		target_color = cloud_color_night.lerp(cloud_color_dawn, t)
	elif h >= 7.0 and h < 9.0:
		var t: float = (h - 7.0) / 2.0
		target_color = cloud_color_dawn.lerp(cloud_color_day, t)
	elif h >= 9.0 and h < 17.0:
		target_color = cloud_color_day
	elif h >= 17.0 and h < 19.0:
		var t: float = (h - 17.0) / 2.0
		target_color = cloud_color_day.lerp(cloud_color_sunset, t)
	elif h >= 19.0 and h < 20.5:
		var t: float = (h - 19.0) / 1.5
		target_color = cloud_color_sunset.lerp(cloud_color_night, t)
	else:
		target_color = cloud_color_night

	_cloud_material.albedo_color = _cloud_material.albedo_color.lerp(target_color, 0.1)
