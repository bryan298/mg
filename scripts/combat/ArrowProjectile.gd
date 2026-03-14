extends Node3D
## ═══════════════════════════════════════════════════════════
##  ArrowProjectile.gd — Flecha con trayectoria parabólica
##  Se dispara desde una posición hacia un objetivo.
##  Viaja en arco, rota para seguir la trayectoria, y al
##  impactar aplica daño y se destruye con efecto.
## ═══════════════════════════════════════════════════════════

var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _target_node: Node3D = null  # Referencia al objetivo (puede moverse)
var _damage: float = 15.0
var _time: float = 0.0
var _flight_duration: float = 0.0
var _arc_height: float = 0.0
var _active: bool = false

## Configuración
const MIN_FLIGHT_TIME: float = 0.4   # Mínimo tiempo de vuelo
const MAX_FLIGHT_TIME: float = 1.2   # Máximo tiempo de vuelo
const ARC_PER_DIST: float = 0.15     # Altura del arco por unidad de distancia
const MIN_ARC: float = 2.0           # Arco mínimo
const MAX_ARC: float = 8.0           # Arco máximo


func _ready() -> void:
	# Crear la mesh de la flecha
	_build_arrow_mesh()
	# VISUAL: Agregar trail de partículas para mayor visibilidad
	_build_trail_particles()


func launch(from: Vector3, target, damage: float) -> void:
	"""Lanzar la flecha desde 'from' hacia 'target'."""
	_start_pos = from
	_damage = damage
	global_position = from
	
	if target is Node3D and is_instance_valid(target):
		_target_node = target
		_target_pos = target.global_position
	elif target is Vector3:
		_target_pos = target
	else:
		queue_free()
		return
	
	# Calcular duración de vuelo según distancia
	var dist: float = _start_pos.distance_to(_target_pos)
	_flight_duration = clampf(dist * 0.04, MIN_FLIGHT_TIME, MAX_FLIGHT_TIME)
	
	# Altura del arco proporcional a la distancia
	_arc_height = clampf(dist * ARC_PER_DIST, MIN_ARC, MAX_ARC)
	
	_time = 0.0
	_active = true
	
	# Auto-destruir si algo sale mal
	get_tree().create_timer(_flight_duration + 2.0).timeout.connect(func():
		if is_instance_valid(self):
			queue_free()
	)


func _process(delta: float) -> void:
	if not _active: return
	
	_time += delta
	var t: float = clampf(_time / _flight_duration, 0.0, 1.0)
	
	# Actualizar posición del objetivo si se mueve
	if _target_node and is_instance_valid(_target_node):
		_target_pos = _target_node.global_position
	
	# Interpolación lineal horizontal + arco parabólico vertical
	var prev_pos: Vector3 = global_position
	var lerped: Vector3 = _start_pos.lerp(_target_pos, t)
	
	# Parábola: 4 * h * t * (1 - t) da una curva suave que toca 0 en t=0 y t=1
	var arc_offset: float = 4.0 * _arc_height * t * (1.0 - t)
	lerped.y += arc_offset
	
	global_position = lerped
	
	# Rotar la flecha para que siga la trayectoria (nariz primero)
	var velocity: Vector3 = global_position - prev_pos
	if velocity.length_squared() > 0.001:
		# look_at en la dirección del movimiento
		var forward: Vector3 = velocity.normalized()
		var up: Vector3 = Vector3.UP
		# Evitar que forward sea paralelo a up
		if absf(forward.dot(up)) > 0.99:
			up = Vector3.FORWARD
		look_at(global_position + forward, up)
		# Compensar que el mesh de la flecha apunta en +Y (cilindro)
		rotation.x -= PI * 0.5
	
	# ¿Llegó al destino?
	if t >= 1.0:
		_on_impact()


func _on_impact() -> void:
	"""Impactar al objetivo."""
	_active = false
	
	# Desactivar trail al impactar
	var trail = get_node_or_null("TrailParticles")
	if trail:
		trail.emitting = false
	
	# Aplicar daño
	if _target_node and is_instance_valid(_target_node):
		if _target_node.has_method("take_damage"):
			_target_node.take_damage(_damage)
	
	# Efecto visual de impacto
	if is_inside_tree():
		_spawn_impact_effect()
	
	# La flecha se queda clavada un momento y luego desaparece
	var fade_tween = create_tween()
	if fade_tween:
		fade_tween.tween_interval(1.5)  # Quedarse clavada 1.5s
		fade_tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3)
		fade_tween.tween_callback(queue_free)
	else:
		queue_free()


func _spawn_impact_effect() -> void:
	"""Crear efecto visual de impacto (partículas simples)."""
	if not is_inside_tree(): return
	var parent_node = get_parent()
	if not parent_node: return
	
	var impact_pos: Vector3 = global_position
	
	# Pequeñas astillas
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
		
		# Animación de dispersión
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
	# Eje principal (cilindro largo de madera)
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
	
	# Punta de flecha (cono metálico)
	var head := MeshInstance3D.new()
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 0.0
	h_mesh.bottom_radius = 0.03
	h_mesh.height = 0.08
	h_mesh.radial_segments = 4
	head.mesh = h_mesh
	head.position.y = 0.34  # Punta de la flecha
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.5, 0.5, 0.55)
	h_mat.metallic = 0.7
	head.material_override = h_mat
	add_child(head)
	
	# Plumas (3 rectángulos en la cola)
	for i in range(3):
		var feather := MeshInstance3D.new()
		var f_mesh := BoxMesh.new()
		f_mesh.size = Vector3(0.04, 0.06, 0.005)
		feather.mesh = f_mesh
		feather.position.y = -0.25  # Cola
		feather.rotation.y = i * (PI * 2.0 / 3.0)  # 120° apart
		feather.position.x = sin(feather.rotation.y) * 0.015
		feather.position.z = cos(feather.rotation.y) * 0.015
		var f_mat := StandardMaterial3D.new()
		f_mat.albedo_color = Color(0.85, 0.25, 0.15)  # Rojo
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
	
	# Material de proceso
	var process_mat := ParticleProcessMaterial.new()
	process_mat.direction = Vector3(0, -1, 0)  # Hacia abajo (trail trasero)
	process_mat.spread = 15.0
	process_mat.initial_velocity_min = 0.2
	process_mat.initial_velocity_max = 0.5
	process_mat.gravity = Vector3(0, -1, 0)
	process_mat.scale_min = 0.03
	process_mat.scale_max = 0.06
	process_mat.damping_min = 2.0
	process_mat.damping_max = 4.0
	# Fade de color: naranja brillante → transparente
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.7, 0.2, 0.8))  # Naranja brillante
	gradient.add_point(0.5, Color(0.9, 0.4, 0.1, 0.4))  # Naranja oscuro
	gradient.set_color(gradient.get_point_count() - 1, Color(0.5, 0.2, 0.0, 0.0))  # Fade out
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = gradient
	process_mat.color_ramp = color_ramp
	particles.process_material = process_mat
	
	# Mesh de las partículas (esferas pequeñas)
	var draw_mesh := SphereMesh.new()
	draw_mesh.radius = 0.015
	draw_mesh.height = 0.03
	draw_mesh.radial_segments = 4
	draw_mesh.rings = 2
	particles.draw_pass_1 = draw_mesh
	
	# Material de renderizado con emisión
	var draw_mat := StandardMaterial3D.new()
	draw_mat.albedo_color = Color(1.0, 0.8, 0.3)
	draw_mat.emission_enabled = true
	draw_mat.emission = Color(1.0, 0.6, 0.1)
	draw_mat.emission_energy_multiplier = 2.0
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mesh.material = draw_mat
	
	add_child(particles)
