extends Node3D

var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _target_node: Node3D = null
var _damage: float = 15.0
var _attacker: Node = null    # quién disparó — se pasa a take_damage()
var _time: float = 0.0
var _flight_duration: float = 0.0
var _arc_height: float = 0.0
var _active: bool = false

const MIN_FLIGHT_TIME: float = 0.4
const MAX_FLIGHT_TIME: float = 1.2
const ARC_PER_DIST: float = 0.15
const MIN_ARC: float = 2.0
const MAX_ARC: float = 8.0

func _ready() -> void:
	_build_arrow_mesh()
	_build_trail_particles()

func launch(from: Vector3, target, damage: float, attacker: Node = null) -> void:
	"""Lanzar la flecha desde 'from' hacia 'target'."""
	_start_pos = from
	_damage = damage
	_attacker = attacker
	global_position = from
	
	if target is Node3D and is_instance_valid(target):
		_target_node = target
		_target_pos = target.global_position
	elif target is Vector3:
		_target_pos = target
	else:
		queue_free()
		return
	
	var dist: float = _start_pos.distance_to(_target_pos)
	_flight_duration = clampf(dist * 0.04, MIN_FLIGHT_TIME, MAX_FLIGHT_TIME)
	
	_arc_height = clampf(dist * ARC_PER_DIST, MIN_ARC, MAX_ARC)
	
	_time = 0.0
	_active = true
	
	get_tree().create_timer(_flight_duration + 2.0).timeout.connect(func():
		if is_instance_valid(self):
			queue_free()
	)

func _process(delta: float) -> void:
	if not _active: return
	
	_time += delta
	var t: float = clampf(_time / _flight_duration, 0.0, 1.0)
	
	if _target_node and is_instance_valid(_target_node):
		_target_pos = _target_node.global_position
	
	var prev_pos: Vector3 = global_position
	var lerped: Vector3 = _start_pos.lerp(_target_pos, t)
	
	var arc_offset: float = 4.0 * _arc_height * t * (1.0 - t)
	lerped.y += arc_offset
	
	global_position = lerped
	
	var velocity: Vector3 = global_position - prev_pos
	if velocity.length_squared() > 0.001:
		var forward: Vector3 = velocity.normalized()
		var up: Vector3 = Vector3.UP
		if absf(forward.dot(up)) > 0.99:
			up = Vector3.FORWARD
		look_at(global_position + forward, up)
		rotation.x -= PI * 0.5
	
	if t >= 1.0:
		_on_impact()

func _on_impact() -> void:
	"""Impactar al objetivo o buscar entidades cercanas (flechas desviadas)."""
	_active = false
	
	var trail = get_node_or_null("TrailParticles")
	if trail:
		trail.emitting = false
	
	if _target_node and is_instance_valid(_target_node):
		# Tiro certero — dañar al target directo
		if _target_node.has_method("take_damage"):
			var method_info: Array = _target_node.get_method_list().filter(
				func(m): return m["name"] == "take_damage")
			if method_info.size() > 0 and method_info[0].get("args", []).size() >= 2:
				_target_node.take_damage(_damage, _attacker)
			else:
				_target_node.take_damage(_damage)
	else:
		# Flecha desviada — buscar entidades cercanas al punto de impacto
		_check_area_damage()
	
	if is_inside_tree():
		_spawn_impact_effect()
	
	var fade_tween = create_tween()
	if fade_tween:
		fade_tween.tween_interval(1.5)
		fade_tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3)
		fade_tween.tween_callback(queue_free)
	else:
		queue_free()

func _check_area_damage() -> void:
	"""Buscar entidades en radio 1.0m del punto de impacto (para flechas desviadas)."""
	if not is_inside_tree(): return
	const HIT_RADIUS: float = 1.0
	var impact_pos: Vector3 = global_position
	
	# Buscar en grupos de entidades dañables
	for group_name in ["deer", "wolves", "bandits"]:
		for entity in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(entity): continue
			if not entity.has_method("take_damage"): continue
			if entity.has_method("is_alive") and not entity.is_alive: continue
			if "is_alive" in entity and not entity.is_alive: continue
			
			var dist: float = entity.global_position.distance_to(impact_pos)
			if dist <= HIT_RADIUS:
				var method_info: Array = entity.get_method_list().filter(
					func(m): return m["name"] == "take_damage")
				if method_info.size() > 0 and method_info[0].get("args", []).size() >= 2:
					entity.take_damage(_damage, _attacker)
				else:
					entity.take_damage(_damage)
				break  # solo dañar a UNA entidad por flecha

func _spawn_impact_effect() -> void:
	"""Crear efecto visual de impacto (partículas simples)."""
	if not is_inside_tree(): return
	var parent_node = get_parent()
	if not parent_node: return
	
	var impact_pos: Vector3 = global_position
	
	for i in range(3):
		var chip := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.03, 0.03, 0.08)
		chip.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.35, 0.18)
		chip.material_override = mat
		parent_node.add_child(chip)
		chip.global_position = impact_pos
		
		var dir := Vector3(
			randf_range(-1, 1),
			randf_range(0.5, 1.5),
			randf_range(-1, 1)
		).normalized() * randf_range(0.3, 0.8)
		
		var chip_tween = chip.create_tween()
		chip_tween.set_parallel(true)
		chip_tween.tween_property(chip, "position",
			chip.position + dir, 0.4).set_ease(Tween.EASE_OUT)
		chip_tween.tween_property(chip, "scale",
			Vector3.ZERO, 0.5).set_ease(Tween.EASE_IN).set_delay(0.2)
		chip_tween.set_parallel(false)
		chip_tween.tween_callback(chip.queue_free)

func _build_arrow_mesh() -> void:
	"""Construir la flecha proceduralmente."""
	var shaft := MeshInstance3D.new()
	var s_mesh := CylinderMesh.new()
	s_mesh.top_radius = 0.012
	s_mesh.bottom_radius = 0.012
	s_mesh.height = 0.6
	s_mesh.radial_segments = 4
	shaft.mesh = s_mesh
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.55, 0.4, 0.2)
	shaft.material_override = s_mat
	add_child(shaft)
	
	var head := MeshInstance3D.new()
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 0.0
	h_mesh.bottom_radius = 0.03
	h_mesh.height = 0.08
	h_mesh.radial_segments = 4
	head.mesh = h_mesh
	head.position.y = 0.34
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.5, 0.5, 0.55)
	h_mat.metallic = 0.7
	head.material_override = h_mat
	add_child(head)
	
	for i in range(3):
		var feather := MeshInstance3D.new()
		var f_mesh := BoxMesh.new()
		f_mesh.size = Vector3(0.04, 0.06, 0.005)
		feather.mesh = f_mesh
		feather.position.y = -0.25
		feather.rotation.y = i * (PI * 2.0 / 3.0)
		feather.position.x = sin(feather.rotation.y) * 0.015
		feather.position.z = cos(feather.rotation.y) * 0.015
		var f_mat := StandardMaterial3D.new()
		f_mat.albedo_color = Color(0.85, 0.25, 0.15)
		feather.material_override = f_mat
		add_child(feather)

func _build_trail_particles() -> void:
	"""VISUAL: Crear trail de partículas para mayor visibilidad de las flechas."""
	var particles := GPUParticles3D.new()
	particles.name = "TrailParticles"
	particles.amount = 12
	particles.lifetime = 0.4
	particles.explosiveness = 0.0
	particles.fixed_fps = 30
	particles.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	
	var process_mat := ParticleProcessMaterial.new()
	process_mat.direction = Vector3(0, -1, 0)
	process_mat.spread = 15.0
	process_mat.initial_velocity_min = 0.2
	process_mat.initial_velocity_max = 0.5
	process_mat.gravity = Vector3(0, -1, 0)
	process_mat.scale_min = 0.03
	process_mat.scale_max = 0.06
	process_mat.damping_min = 2.0
	process_mat.damping_max = 4.0
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.7, 0.2, 0.8))
	gradient.add_point(0.5, Color(0.9, 0.4, 0.1, 0.4))
	gradient.set_color(gradient.get_point_count() - 1, Color(0.5, 0.2, 0.0, 0.0))
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = gradient
	process_mat.color_ramp = color_ramp
	particles.process_material = process_mat
	
	var draw_mesh := SphereMesh.new()
	draw_mesh.radius = 0.015
	draw_mesh.height = 0.03
	draw_mesh.radial_segments = 4
	draw_mesh.rings = 2
	particles.draw_pass_1 = draw_mesh
	
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(1.0, 0.8, 0.3)
	draw_mat.emission_enabled = true
	draw_mat.emission = Color(1.0, 0.6, 0.1)
	draw_mat.emission_energy_multiplier = 2.0
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mesh.material = draw_mat
	
	add_child(particles)
