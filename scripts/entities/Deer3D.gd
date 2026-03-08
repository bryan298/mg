extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Deer3D.gd — IA del ciervo: merodea, pasta, huye
##  Presa de lobos, huye de aldeanos y lobos.
## ═══════════════════════════════════════════════════════════

enum DeerState {
	IDLE, GRAZING, WALKING, FLEEING, DEAD
}

var state: DeerState = DeerState.IDLE
var speed: float = 2.0
var health: float = 40.0
var is_alive: bool = true

var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _graze_timer: float = 0.0
var _flee_from: Node = null

var _world: Node3D = null
var _gm: Node = null
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""

const DETECTION_RANGE: float = 18.0    # Ve lobos/aldeanos a esta distancia
const FLEE_SPEED_MULT: float = 2.2     # Huye muy rápido
const ROAM_RADIUS: float = 20.0
const GRAZE_DURATION: float = 5.0
const IDLE_DURATION_MIN: float = 2.0
const IDLE_DURATION_MAX: float = 6.0

var spawn_pos: Vector3 = Vector3.ZERO  # Posición de spawn original


func _ready() -> void:
	_gm = get_node_or_null("/root/GameManager3D")
	var main = get_node_or_null("/root/Main")
	if main:
		_world = main.get_node_or_null("WorldGenerator")
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	
	add_to_group("deer")
	
	collision_layer = 8   # Capa propia
	collision_mask = 1    # Solo terreno
	
	await get_tree().process_frame
	_build_visual()
	_state_timer = randf_range(1.0, 3.0)
	spawn_pos = global_position


func _build_visual() -> void:
	var model_path: String = "res://assets/characters/deer.glb"
	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			_model = packed.instantiate()
			_model.scale = Vector3.ONE * 0.85
			add_child(_model)
			_anim_player = _find_anim_player(_model)
	
	if not _model:
		# Fallback visual mínimo
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.2, 0.3, 0.5)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.25
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.38, 0.22)
		mesh_inst.material_override = mat
		add_child(mesh_inst)
	
	# Emoji label
	var lbl := Label3D.new()
	lbl.text = "🦌"
	lbl.position.y = 0.9
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	add_child(lbl)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer: return node
	for child in node.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found: return found
	return null


func _play_anim(anim_name: String) -> void:
	if not _anim_player: return
	if _current_anim == anim_name: return
	if _anim_player.has_animation(anim_name):
		_anim_player.play(anim_name)
		_current_anim = anim_name


func _physics_process(delta: float) -> void:
	if not is_alive: return
	if _gm and _gm.game_speed <= 0.0: return
	
	_state_timer -= delta
	
	# Siempre verificar amenazas
	var threat = _detect_threat()
	if threat and state != DeerState.FLEEING:
		_flee_from = threat
		_start_flee()
	
	_run_state(delta)
	
	# Altura del terreno
	if _world:
		var ty: float = _world.get_height(global_position.x, global_position.z)
		global_position.y = ty
	
	_update_animation(delta)
	
	# Anti-deslizamiento
	var spd: float = Vector2(velocity.x, velocity.z).length()
	if spd < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	move_and_slide()


func _run_state(delta: float) -> void:
	match state:
		DeerState.IDLE:
			velocity = Vector3.ZERO
			if _state_timer <= 0.0:
				# Decidir: pastar o caminar
				if randf() < 0.4:
					state = DeerState.GRAZING
					_state_timer = GRAZE_DURATION + randf_range(-1.0, 2.0)
				else:
					_start_walking()
		
		DeerState.GRAZING:
			velocity = Vector3.ZERO
			if _state_timer <= 0.0:
				state = DeerState.IDLE
				_state_timer = randf_range(IDLE_DURATION_MIN, IDLE_DURATION_MAX)
		
		DeerState.WALKING:
			_move_toward(delta, speed * 0.4)  # Caminar lento
			if _arrived_at_target() or _state_timer <= 0.0:
				state = DeerState.IDLE
				_state_timer = randf_range(IDLE_DURATION_MIN, IDLE_DURATION_MAX)
		
		DeerState.FLEEING:
			if _flee_from and is_instance_valid(_flee_from):
				# Huir en dirección opuesta al peligro
				var away: Vector3 = (global_position - _flee_from.global_position).normalized()
				away.y = 0
				velocity = away * speed * FLEE_SPEED_MULT
			else:
				_move_toward(delta, speed * FLEE_SPEED_MULT)
			
			if _state_timer <= 0.0:
				_flee_from = null
				state = DeerState.IDLE
				_state_timer = randf_range(3.0, 6.0)


func _start_walking() -> void:
	# Elegir destino que no sea agua
	for _attempt in range(8):
		var angle: float = randf() * TAU
		var dist: float = randf_range(5.0, ROAM_RADIUS)
		_target_pos = spawn_pos + Vector3(cos(angle), 0, sin(angle)) * dist
		if _world:
			if _world.has_method("is_water_at") and _world.is_water_at(_target_pos.x, _target_pos.z):
				continue
			_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
		break
	state = DeerState.WALKING
	_state_timer = randf_range(6.0, 15.0)


func _start_flee() -> void:
	state = DeerState.FLEEING
	_state_timer = randf_range(4.0, 7.0)
	# Punto lejos de la amenaza
	if _flee_from and is_instance_valid(_flee_from):
		var away: Vector3 = (global_position - _flee_from.global_position).normalized()
		away.y = 0
		_target_pos = global_position + away * 25.0
		if _world:
			_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)


func _detect_threat() -> Node:
	"""Detectar lobos o aldeanos cercanos."""
	var best: Node = null
	var best_dist: float = DETECTION_RANGE
	
	# Lobos
	var wolves = get_tree().get_nodes_in_group("wolves")
	for w in wolves:
		if not is_instance_valid(w): continue
		if not w.is_alive: continue
		var d: float = global_position.distance_to(w.global_position)
		if d < best_dist:
			best = w
			best_dist = d
	
	# Aldeanos (solo si están muy cerca — 10u)
	var villagers = get_tree().get_nodes_in_group("villagers")
	for v in villagers:
		if not is_instance_valid(v): continue
		var d: float = global_position.distance_to(v.global_position)
		if d < best_dist * 0.5:  # Más tolerante con humanos
			best = v
			best_dist = d
	
	return best


func _move_toward(delta: float, spd: float) -> void:
	var dir: Vector3 = _target_pos - global_position
	dir.y = 0
	if dir.length() > 1.5:
		dir = dir.normalized()
		# Evitar agua
		if _world and _world.has_method("is_water_at"):
			var next_x: float = global_position.x + dir.x * spd * delta * 3.0
			var next_z: float = global_position.z + dir.z * spd * delta * 3.0
			if _world.is_water_at(next_x, next_z):
				velocity.x = -dir.z * spd * 0.6
				velocity.z = dir.x * spd * 0.6
				return
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
	else:
		velocity.x = 0
		velocity.z = 0


func _arrived_at_target() -> bool:
	var flat := Vector2(global_position.x, global_position.z)
	var flat_t := Vector2(_target_pos.x, _target_pos.z)
	return flat.distance_to(flat_t) < 2.0


func _update_animation(delta: float) -> void:
	if not _model: return
	var spd: float = Vector2(velocity.x, velocity.z).length()
	
	# Rotar hacia dirección de movimiento
	if spd > 0.1:
		var dir: Vector3 = velocity.normalized()
		if dir.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	
	match state:
		DeerState.IDLE:
			_play_anim("Idle")
		DeerState.GRAZING:
			_play_anim("Eat")
		DeerState.WALKING:
			_play_anim("Walk")
		DeerState.FLEEING:
			_play_anim("Run")


func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0:
		_die()


func _die() -> void:
	if not is_alive: return
	is_alive = false
	state = DeerState.DEAD
	velocity = Vector3.ZERO
	
	# Drop meat
	if _gm:
		_gm.emit_signal("notification", "🦌💀 Un ciervo fue cazado (+🥩)", "info")
	
	# Animación de muerte
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func(): queue_free())
