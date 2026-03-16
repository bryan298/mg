extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Deer3D.gd — IA del ciervo: merodea, pasta, huye
##  Presa de lobos, huye de aldeanos y lobos.
## ═══════════════════════════════════════════════════════════

enum DeerState {
	IDLE, GRAZING, WALKING, FLEEING, DEAD
}

var deer_type: String = "doe" # Se asigna desde DeerManager: fawn, doe, buck

var state: DeerState = DeerState.IDLE
var speed: float = 2.0
var health: float = 40.0
var is_alive: bool = true

var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _flee_from: Node = null
var _zigzag_timer: float = 0.0

var _world: Node3D = null
var _gm: Node = null
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""

var DETECTION_RANGE: float = 18.0
var FLEE_SPEED_MULT: float = 2.0
const SAFE_DISTANCE: float = 30.0
const ROAM_RADIUS: float = 20.0
const GRAZE_DURATION: float = 5.0
const IDLE_DURATION_MIN: float = 2.0
const IDLE_DURATION_MAX: float = 6.0

var spawn_pos: Vector3 = Vector3.ZERO
var _detect_timer: float = 0.0
var _cached_threat: Node = null
var _tracker: Node = null  # Cache EntityTracker
var _accumulated_delta: float = 0.0  # Acumulador para staggered AI (cada 2 frames)
var _herd_leader: Node = null  # Referencia al líder de manada (buck)
const HERD_FOLLOW_DIST: float = 8.0  # Distancia ideal al líder
const HERD_MAX_DIST: float = 20.0    # Si más lejos, correr hacia líder


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_gm": "game_manager", "_world": "world_generator",
			"_tracker": "entity_tracker"})
	else:
		_gm = get_node_or_null("/root/GameManager3D")
		_tracker = get_node_or_null("/root/EntityTracker")
		_world = get_tree().get_first_node_in_group("world")
	
	add_to_group("deer")
	
	if not _tracker:
		_tracker = get_node_or_null("/root/EntityTracker")
	
	_apply_type_stats()
	
	collision_layer = 8
	collision_mask = 1
	
	await get_tree().process_frame
	if not is_inside_tree(): return  # Guard post-await
	_build_visual()
	_state_timer = randf_range(1.0, 3.0)
	spawn_pos = global_position


func _apply_type_stats() -> void:
	match deer_type:
		"fawn":
			speed = 1.6
			health = 20.0
			DETECTION_RANGE = 5.0
			FLEE_SPEED_MULT = 1.8
		"doe":
			speed = 2.2
			health = 35.0
			DETECTION_RANGE = 7.0
			FLEE_SPEED_MULT = 1.636
		"buck":
			speed = 2.8
			health = 55.0
			DETECTION_RANGE = 8.0
			FLEE_SPEED_MULT = 1.786


# Preload en vez de load() dinámico en build_visual
static var _deer_model_cache: PackedScene = null

func _build_visual() -> void:
	if _deer_model_cache == null:
		var model_path: String = "res://assets/characters/deer.glb"
		if ResourceLoader.exists(model_path):
			_deer_model_cache = load(model_path)
	if _deer_model_cache:
		_model = _deer_model_cache.instantiate()
		match deer_type:
			"fawn": _model.scale = Vector3.ONE * 0.45
			"doe": _model.scale = Vector3.ONE * 0.70
			"buck": _model.scale = Vector3.ONE * 0.90
		add_child(_model)
		_anim_player = _find_anim_player(_model)
	
	if not _model:
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.2, 0.3, 0.5)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.25
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.38, 0.22)
		mesh_inst.material_override = mat
		add_child(mesh_inst)
	
	# Label3D solo en debug (ahorra draw calls en producción)
	if OS.is_debug_build():
		var lbl := Label3D.new()
		var lbl_y: float = 0.7
		match deer_type:
			"fawn": lbl.text = "🦌"; lbl_y = 0.45
			"doe": lbl.text = "🦌"; lbl_y = 0.65
			"buck": lbl.text = "🦌👑"; lbl_y = 0.9
		lbl.position.y = lbl_y
		lbl.font_size = 20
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


func reset(new_type: String) -> void:
	deer_type = new_type
	_apply_type_stats()
	
	if _model:
		match deer_type:
			"fawn": _model.scale = Vector3.ONE * 0.45
			"doe": _model.scale = Vector3.ONE * 0.70
			"buck": _model.scale = Vector3.ONE * 0.90
	
	# Restablecer Label (si existe)
	for child in get_children():
		if child is Label3D:
			match deer_type:
				"fawn": child.text = "🦌"; child.position.y = 0.45
				"doe": child.text = "🦌"; child.position.y = 0.65
				"buck": child.text = "🦌👑"; child.position.y = 0.9
	
	is_alive = true
	state = DeerState.IDLE
	visible = true
	scale = Vector3.ONE
	collision_layer = 8
	set_physics_process(true)
	set_process(true)
	# Reiniciar estado interno de AI
	velocity = Vector3.ZERO
	_state_timer = randf_range(1.0, 3.0)
	_cached_threat = null
	_detect_timer = 0.0
	_flee_from = null
	_zigzag_timer = 0.0
	spawn_pos = global_position


func _physics_process(delta: float) -> void:
	if not is_alive: return
	if state == DeerState.DEAD: return
	if _gm and _gm.game_speed <= 0.0: return
	
	# ══ STAGGERED AI: cada 2 frames ══
	var frame: int = Engine.get_physics_frames()
	var is_ai_frame: bool = (frame % 2) == (get_instance_id() % 2)
	_accumulated_delta += delta
	
	if is_ai_frame:
		var ai_delta: float = _accumulated_delta
		_accumulated_delta = 0.0
		_state_timer -= ai_delta
		var threat = _detect_threat_throttled(ai_delta)
		if threat and state != DeerState.FLEEING:
			_flee_from = threat
			_start_flee()
		_run_state(ai_delta)
	
	# Terreno — lerp suave + safety
	if _world:
		var ty: float = _world.get_height_cached(global_position.x, global_position.z)
		if is_finite(ty):
			global_position.y = lerp(global_position.y, ty, 10.0 * delta)
		# Safety: si la posición no es finita o cayó muy bajo, resetear
		if not global_position.is_finite() or global_position.y < -50.0:
			global_position = Vector3(spawn_pos.x, 0.0, spawn_pos.z)
			velocity = Vector3.ZERO
	
	_update_animation(delta)
	
	var spd: float = Vector2(velocity.x, velocity.z).length()
	if spd < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	# ── Water avoidance centralizado ──
	if _world and spd > 0.1:
		velocity = MovementUtils.avoid_water(_world, global_position, velocity, 2.5)
	
	# Safety final antes de físicas
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	
	# Solo mover horizontalmente en frames de AI
	if is_ai_frame:
		move_and_slide()
	else:
		velocity.x = 0
		velocity.z = 0
		move_and_slide()


func _run_state(delta: float) -> void:
	match state:
		DeerState.IDLE: _state_idle(delta)
		DeerState.GRAZING: _state_grazing(delta)
		DeerState.WALKING: _state_walking(delta)
		DeerState.FLEEING: _state_fleeing(delta)


func _state_idle(_delta: float) -> void:
	velocity = Vector3.ZERO
	if _state_timer <= 0.0:
		if randf() < 0.4:
			state = DeerState.GRAZING
			_state_timer = GRAZE_DURATION + randf_range(-1.0, 2.0)
		else:
			_start_walking()


func _state_grazing(_delta: float) -> void:
	velocity = Vector3.ZERO
	if _state_timer <= 0.0:
		state = DeerState.IDLE
		_state_timer = randf_range(IDLE_DURATION_MIN, IDLE_DURATION_MAX)


func _state_walking(delta: float) -> void:
	# Si tiene líder, seguirlo en vez de caminar aleatorio
	if _herd_leader and is_instance_valid(_herd_leader) and _herd_leader.is_alive:
		var dist_to_leader: float = global_position.distance_to(_herd_leader.global_position)
		if dist_to_leader > HERD_FOLLOW_DIST:
			var leader_dir: Vector3 = (_herd_leader.global_position - global_position).normalized()
			var offset: Vector3 = Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
			_target_pos = _herd_leader.global_position - leader_dir * HERD_FOLLOW_DIST * 0.5 + offset
			if _world:
				_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
			var follow_speed: float = speed * 0.5 if dist_to_leader < HERD_MAX_DIST else speed * 0.9
			_move_toward(delta, follow_speed)
		else:
			_move_toward(delta, speed * 0.4)
	else:
		_move_toward(delta, speed * 0.4) # Caminar lento
	if _arrived_at_target() or _state_timer <= 0.0:
		state = DeerState.IDLE
		_state_timer = randf_range(IDLE_DURATION_MIN, IDLE_DURATION_MAX)


func _state_fleeing(delta: float) -> void:
	_zigzag_timer -= delta
	
	# Re-evaluar: ¿quién es la amenaza más cercana AHORA?
	var current_threat = _detect_threat_throttled(delta)
	if current_threat:
		_flee_from = current_threat
	
	if _flee_from and is_instance_valid(_flee_from):
		# Verificar posición finita del agresor
		if not _flee_from.global_position.is_finite():
			_flee_from = null
			state = DeerState.IDLE
			_state_timer = randf_range(2.0, 4.0)
			return
		var away: Vector3 = (global_position - _flee_from.global_position).normalized()
		if not away.is_finite():
			away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		away.y = 0
		
		# Zigzag: cambiar dirección cada ~1.5s para despistar
		if _zigzag_timer <= 0.0:
			_zigzag_timer = randf_range(1.0, 2.0)
			var zigzag_angle: float = randf_range(-0.6, 0.6)
			away = away.rotated(Vector3.UP, zigzag_angle)
		
		# Evitar agua
		if _world and _world.has_method("is_water_at"):
			var test_x: float = global_position.x + away.x * 3.0
			var test_z: float = global_position.z + away.z * 3.0
			if _world.is_water_at(test_x, test_z):
				away = away.rotated(Vector3.UP, PI * 0.5)
		
		velocity = away * speed * FLEE_SPEED_MULT
		
		# ¿Ya estamos a salvo?
		var threat_dist: float = global_position.distance_to(_flee_from.global_position)
		if threat_dist > SAFE_DISTANCE:
			_flee_from = null
			state = DeerState.IDLE
			_state_timer = randf_range(2.0, 4.0)
			spawn_pos = global_position # Nueva zona de merodeo
			return
	else:
		# Ya no hay amenaza
		_flee_from = null
		state = DeerState.IDLE
		_state_timer = randf_range(2.0, 5.0)
		spawn_pos = global_position
		return
	
	# Timeout de seguridad (máx 10s huyendo)
	if _state_timer <= 0.0:
		_flee_from = null
		state = DeerState.IDLE
		_state_timer = randf_range(3.0, 6.0)
		spawn_pos = global_position


func _start_walking() -> void:
	var found_valid: bool = false
	for _attempt in range(8):
		var angle: float = randf() * TAU
		var dist: float = randf_range(5.0, ROAM_RADIUS)
		_target_pos = spawn_pos + Vector3(cos(angle), 0, sin(angle)) * dist
		if _world:
			if _world.has_method("is_water_at") and _world.is_water_at(_target_pos.x, _target_pos.z):
				continue
			_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
		found_valid = true
		break
	
	if not found_valid:
		_target_pos = spawn_pos # Fallback seguro
	
	state = DeerState.WALKING
	_state_timer = randf_range(6.0, 15.0)


func _start_flee() -> void:
	state = DeerState.FLEEING
	_state_timer = randf_range(8.0, 12.0) # Máximo de huida
	_zigzag_timer = 0.0


func _detect_threat_throttled(delta: float) -> Node:
	_detect_timer -= delta
	if _detect_timer > 0.0 and is_instance_valid(_cached_threat):
		return _cached_threat
	_detect_timer = 0.3
	_cached_threat = _detect_threat()
	return _cached_threat


func _detect_threat() -> Node:
	"""Detectar lobos o aldeanos cercanos usando spatial hash."""
	var tracker = _tracker
	if not tracker:
		_tracker = get_node_or_null("/root/EntityTracker")
		tracker = _tracker
	if tracker:
		# Primero buscar lobos (amenaza principal)
		var wolf = tracker.get_nearest(global_position, DETECTION_RANGE, "wolves", self )
		# Verificar is_alive
		if wolf and is_instance_valid(wolf) and wolf.is_alive: return wolf
		# Luego aldeanos muy cercanos
		var villager = tracker.get_nearest(global_position, 10.0, "villagers", self )
		# verificar is_alive
		if villager and is_instance_valid(villager) and villager.is_alive: return villager
	return null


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
				velocity.x = - dir.z * spd * 0.6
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
	health = maxf(health - amount, 0.0)
	if health <= 0:
		_die()


func _die() -> void:
	if not is_alive: return
	if not is_inside_tree(): return  # H-03: evitar crash si fue removido del tree
	is_alive = false # Marcar inmediatamente para evitar doble muerte
	state = DeerState.DEAD
	velocity = Vector3.ZERO
	collision_layer = 0
	
	# Cantidad de carne según tipo
	var meat_amount: int = 1
	match deer_type:
		"fawn": meat_amount = 1
		"doe": meat_amount = 2
		"buck": meat_amount = 3
	
	# Spawnear pila de carne en el suelo (NO teletransportar al almacén)
	var main = get_node_or_null("/root/Main")
	if main:
		_spawn_meat_pile(main, global_position, meat_amount)
	
	if _gm:
		_gm.game_notification.emit("🦌💀 Un ciervo fue cazado (+%d 🍖 en el suelo)" % meat_amount, "info")
	
	# Animación de muerte y desactivación
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_on_death_tween_done)


func _on_death_tween_done() -> void:
	# is_alive ya fue marcado false en _die()
	visible = false
	set_physics_process(false)
	set_process(false)


func _spawn_meat_pile(main_node: Node, pos: Vector3, amount: int) -> void:
	"""Crear una pila de carne en el suelo cuando el almacén está lleno."""
	var pile := Node3D.new()
	pile.name = "Pile_food_raw_meat"
	pile.position = pos + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", "raw_meat")
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", "🥩")
	
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.25, 0.12, 0.2)
	mesh_inst.mesh = mesh
	mesh_inst.position.y = 0.06
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.2, 0.2)
	mesh_inst.material_override = mat
	pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🥩 ×%d" % amount
	lbl.position.y = 0.4
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)
	pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
	VillagerWork.pile_version += 1
