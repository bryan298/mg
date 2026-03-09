extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Deer3D.gd — IA del ciervo: merodea, pasta, huye
##  Presa de lobos, huye de aldeanos y lobos.
## ═══════════════════════════════════════════════════════════

enum DeerState {
	IDLE, GRAZING, WALKING, FLEEING, DEAD
}

var deer_type: String = "doe"  # Se asigna desde DeerManager: fawn, doe, buck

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


func _ready() -> void:
	_gm = get_node_or_null("/root/GameManager3D")
	var main = get_node_or_null("/root/Main")
	if main:
		_world = main.get_node_or_null("WorldGenerator")
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	
	add_to_group("deer")
	
	# Stats según tipo
	match deer_type:
		"fawn":  # Cervatillo — lento, frágil, presa fácil
			speed = 1.6
			health = 20.0
			DETECTION_RANGE = 14.0
			FLEE_SPEED_MULT = 1.8
		"doe":   # Cierva — moderada, cazable por manada
			speed = 2.2
			health = 35.0
			DETECTION_RANGE = 18.0
			FLEE_SPEED_MULT = 1.636
		"buck":  # Ciervo macho — rápido, resistente
			speed = 2.8
			health = 55.0
			DETECTION_RANGE = 22.0
			FLEE_SPEED_MULT = 1.786
	
	collision_layer = 8
	collision_mask = 1
	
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
			match deer_type:
				"fawn": _model.scale = Vector3.ONE * 0.45
				"doe":  _model.scale = Vector3.ONE * 0.70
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
			"doe":  lbl.text = "🦌"; lbl_y = 0.65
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
	# Stats según tipo
	match deer_type:
		"fawn":
			speed = 1.6
			health = 20.0
			DETECTION_RANGE = 14.0
			FLEE_SPEED_MULT = 1.8
		"doe":
			speed = 2.2
			health = 35.0
			DETECTION_RANGE = 18.0
			FLEE_SPEED_MULT = 1.636
		"buck":
			speed = 2.8
			health = 55.0
			DETECTION_RANGE = 22.0
			FLEE_SPEED_MULT = 1.786
	
	if _model:
		match deer_type:
			"fawn": _model.scale = Vector3.ONE * 0.45
			"doe":  _model.scale = Vector3.ONE * 0.70
			"buck": _model.scale = Vector3.ONE * 0.90
	
	# Restablecer Label (si existe)
	for child in get_children():
		if child is Label3D:
			match deer_type:
				"fawn": child.text = "🦌"; child.position.y = 0.45
				"doe":  child.text = "🦌"; child.position.y = 0.65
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
	
	if is_ai_frame:
		_state_timer -= delta * 2.0
		var threat = _detect_threat_throttled(delta * 2.0)
		if threat and state != DeerState.FLEEING:
			_flee_from = threat
			_start_flee()
		_run_state(delta * 2.0)
	
	# Terreno — lerp suave + safety
	if _world:
		var ty: float = _world.get_height(global_position.x, global_position.z)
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
	
	# ── Water avoidance centralizado (aplica a TODOS los estados) ──
	if _world and spd > 0.1 and _world.has_method("is_water_at"):
		var look_ahead: float = 2.5
		var next_x: float = global_position.x + velocity.x / spd * look_ahead
		var next_z: float = global_position.z + velocity.z / spd * look_ahead
		if _world.is_water_at(next_x, next_z):
			var old_vx: float = velocity.x
			velocity.x = -velocity.z
			velocity.z = old_vx
			var alt_x: float = global_position.x + velocity.x / spd * look_ahead
			var alt_z: float = global_position.z + velocity.z / spd * look_ahead
			if _world.is_water_at(alt_x, alt_z):
				velocity.x = velocity.z
				velocity.z = -old_vx
				var fin_x: float = global_position.x + velocity.x / spd * look_ahead
				var fin_z: float = global_position.z + velocity.z / spd * look_ahead
				if _world.is_water_at(fin_x, fin_z):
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
			_zigzag_timer -= delta
			
			# Re-evaluar: ¿quién es la amenaza más cercana AHORA?
			var current_threat = _detect_threat_throttled(delta)
			if current_threat:
				_flee_from = current_threat
			
			if _flee_from and is_instance_valid(_flee_from):
				var away: Vector3 = (global_position - _flee_from.global_position).normalized()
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
					spawn_pos = global_position  # Nueva zona de merodeo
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
	_state_timer = randf_range(8.0, 12.0)  # Máximo de huida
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
	var tracker = get_node_or_null("/root/EntityTracker")
	if tracker:
		# Primero buscar lobos (amenaza principal)
		var wolf = tracker.get_nearest(global_position, DETECTION_RANGE, "wolves", self)
		if wolf: return wolf
		# Luego aldeanos muy cercanos
		var villager = tracker.get_nearest(global_position, 10.0, "villagers", self)
		if villager: return villager
		return null
	
	# Fallback sin tracker
	var best: Node = null
	var best_dist: float = DETECTION_RANGE
	var wolves = get_tree().get_nodes_in_group("wolves")
	for w in wolves:
		if not is_instance_valid(w) or not w.is_alive: continue
		var d: float = global_position.distance_to(w.global_position)
		if d < best_dist:
			best = w
			best_dist = d
	var villagers = get_tree().get_nodes_in_group("villagers")
	for v in villagers:
		if not is_instance_valid(v): continue
		var d: float = global_position.distance_to(v.global_position)
		if d < 10.0 and d < best_dist:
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
	# is_alive sigue siendo true durante el tween para evitar race condition
	state = DeerState.DEAD
	velocity = Vector3.ZERO
	collision_layer = 0
	
	# Drop meat al FoodManager (con protección contra pérdida de datos)
	var main = get_node_or_null("/root/Main")
	var fm = main.get_node_or_null("FoodManager") if main else null
	var meat_amount: int = 1
	match deer_type:
		"fawn": meat_amount = 1
		"doe": meat_amount = 2
		"buck": meat_amount = 3
	
	var added: int = 0
	if fm and fm.has_method("add_food_to_village"):
		added = fm.add_food_to_village("raw_meat", meat_amount)
	
	var leftover: int = meat_amount - added
	if leftover > 0 and main:
		# Almacén lleno — spawnear carne en el suelo para que la recojan después
		_spawn_meat_pile(main, global_position, leftover)
		if _gm:
			_gm.emit_signal("notification",
				"⚠️ Almacén lleno: %d 🥩 quedaron en el suelo" % leftover, "warning")
	
	if _gm:
		_gm.emit_signal("notification", "🦌💀 Un ciervo fue cazado (+%d 🥩)" % meat_amount, "info")
	
	# Animación de muerte y desactivación
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():
		is_alive = false
		visible = false
		set_physics_process(false)
		set_process(false)
	)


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
