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
@export var daily_color_gradient: Gradient

var _clouds: Array[Dictionary] = []
var _cloud_material: StandardMaterial3D
var _rng: RandomNumberGenerator
var _world_center: Vector3
var _wind_direction: Vector2
var _gm: Node = null

var _puff_mesh_base: SphereMesh
var _cloud_area_sq: float = 0.0

func _ready() -> void:
	# Inicializamos el gradiente por defecto si el usuario no asignó uno en el Inspector
	if not daily_color_gradient:
		daily_color_gradient = Gradient.new()
		daily_color_gradient.add_point(0.00, Color(0.18, 0.20, 0.32, 0.50)) # Noche
		daily_color_gradient.add_point(0.25, Color(1.00, 0.70, 0.42, 0.88)) # Amanecer (6:00)
		daily_color_gradient.add_point(0.35, Color(0.95, 0.96, 0.98, 0.85)) # Día (8:24)
		daily_color_gradient.add_point(0.70, Color(0.95, 0.96, 0.98, 0.85)) # Día Tarde (16:48)
		daily_color_gradient.add_point(0.80, Color(1.00, 0.55, 0.30, 0.90)) # Atardecer (19:12)
		daily_color_gradient.add_point(0.85, Color(0.18, 0.20, 0.32, 0.50)) # Noche
		daily_color_gradient.add_point(1.00, Color(0.18, 0.20, 0.32, 0.50)) # Noche

func initialize(world: Node3D = null) -> void:
	# Ya no usamos `await get_tree().process_frame`. Se llama explícitamente desde Main o tras generar el mundo.
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")

	if world and "grid_size" in world:
		var gs: float = float(world.grid_size)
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
	_cloud_area_sq = pow(cloud_area * 1.3, 2.0)

	_create_shared_resources()
	_generate_clouds()

	if OS.is_debug_build():
		print("[☁️ Nubes] %d nubes generadas usando MultiMesh" % _clouds.size())

func _create_shared_resources() -> void:
	_cloud_material = StandardMaterial3D.new()
	if daily_color_gradient:
		_cloud_material.albedo_color = daily_color_gradient.sample(0.5) # Default a color de día
	_cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cloud_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloud_material.no_depth_test = false
	_cloud_material.render_priority = 10

	# Un solo mesh base para el MultiMesh. Variante media con segmentos intermedios.
	_puff_mesh_base = SphereMesh.new()
	_puff_mesh_base.radius = 4.0
	_puff_mesh_base.height = 4.0 * 2.0 * puff_flatness
	_puff_mesh_base.radial_segments = 8
	_puff_mesh_base.rings = 4
	_puff_mesh_base.material = _cloud_material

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

		# Usar MultiMesh para concentrar todos los puffs en un solo draw call
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = false
		multimesh.use_custom_data = false
		multimesh.mesh = _puff_mesh_base
		multimesh.instance_count = num_puffs
		
		var mm_instance := MultiMeshInstance3D.new()
		mm_instance.multimesh = multimesh
		mm_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

		for p in range(num_puffs):
			# En vez de asignar diferentes mallas (small, medium, large), logramos lo mismo
			# escalando aleatoriamente la malla base (que tiene radius 4.0)
			var size_roll: float = _rng.randf()
			# Escala base: de 0.6 a 1.6 veces el model original
			var base_scale: float = 1.0
			if size_roll < 0.3:
				base_scale = 0.625 # Equivale al small (2.5)
			elif size_roll < 0.75:
				base_scale = 1.0   # Equivale al medium (4.0)
			else:
				base_scale = 1.625 # Equivale al large (6.5)

			var px: float = _rng.randf_range(-cloud_spread, cloud_spread) * 0.8
			var pz: float = _rng.randf_range(-cloud_spread, cloud_spread) * 0.8
			var py: float = _rng.randf_range(-cloud_spread * 0.15, cloud_spread * 0.25)
			
			var s: float = base_scale * _rng.randf_range(0.6, 1.4)
			var sy: float = s * _rng.randf_range(0.7, 1.0)
			
			var t := Transform3D()
			t = t.scaled_local(Vector3(s, sy, s))
			t = t.rotated_local(Vector3.UP, _rng.randf() * TAU)
			t.origin = Vector3(px, py, pz)
			
			multimesh.set_instance_transform(p, t)

		cloud_node.add_child(mm_instance)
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
		
		# Optimización: usando length_squared
		if rel.length_squared() > _cloud_area_sq:
			var new_angle: float = atan2(-_wind_direction.y, -_wind_direction.x) + _rng.randf_range(-0.8, 0.8)
			var new_dist: float = cloud_area * _rng.randf_range(0.8, 1.2)
			node.position.x = _world_center.x + cos(new_angle) * new_dist
			node.position.z = _world_center.z + sin(new_angle) * new_dist
			cloud["base_altitude"] = _rng.randf_range(cloud_altitude_min, cloud_altitude_max)

	if Engine.get_frames_drawn() % 10 == 0:
		_update_cloud_color()

func _update_cloud_color() -> void:
	if not _gm or not daily_color_gradient: return
	if not _gm.has_method("get_precise_hour"): return

	var h: float = _gm.get_precise_hour()
	var time_normalized: float = clampf(h / 24.0, 0.0, 1.0)
	
	var target_color: Color = daily_color_gradient.sample(time_normalized)
	_cloud_material.albedo_color = _cloud_material.albedo_color.lerp(target_color, 0.1)
