extends CharacterBody3D

enum DeerState {
	IDLE, GRAZING, WALKING, FLEEING, DEAD
}

## Lo pone DeerManager3D según la distancia a la cámara (ver _physics_process).
var far_lod: bool = false
var deer_type: String = "doe"

var state: DeerState = DeerState.IDLE
var speed: float = 2.0
var health: float = 40.0
var _max_health: float = 40.0
var is_alive: bool = true
var _wound_speed_mult: float = 1.0  # reducir velocidad proporcional al daño recibido
var _blood_timer: float = 0.0       # timer para gotas de sangre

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
var home_pos: Vector3 = Vector3.ZERO          # posición de origen — nunca cambia
const WANDER_MAX_DIST: float = 60.0           # si supera esto, regresa a home_pos
var _detect_timer: float = 0.0
var _cached_threat: Node = null
var _tracker: Node = null
var _accumulated_delta: float = 0.0
var _herd_leader: Node = null
const HERD_FOLLOW_DIST: float = 8.0
const HERD_MAX_DIST: float = 20.0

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
	if not is_inside_tree(): return
	_build_visual()
	_state_timer = randf_range(1.0, 3.0)
	spawn_pos = global_position
	home_pos = global_position

func _apply_type_stats() -> void:
	match deer_type:
		"fawn":
			speed = 1.6
			health = 20.0
			_max_health = 20.0
			DETECTION_RANGE = 5.0
			FLEE_SPEED_MULT = 1.8
		"doe":
			speed = 2.2
			health = 35.0
			_max_health = 35.0
			DETECTION_RANGE = 7.0
			FLEE_SPEED_MULT = 1.636
		"buck":
			speed = 2.8
			health = 55.0
			_max_health = 55.0
			DETECTION_RANGE = 8.0
			FLEE_SPEED_MULT = 1.786

func _build_visual() -> void:
	if not _model:
		# Arte nuevo (tools/blender/salmar_animales.py): el ciervo con astas, la cierva sin.
		var nuevo: String = "res://assets/animales/%s.glb" % ("ciervo" if deer_type == "buck" else "cierva")
		var es_nuevo := ResourceLoader.exists(nuevo)
		var scene_path: String = nuevo if es_nuevo else "res://assets/characters/deer.glb"
		var packed = load(scene_path) if ResourceLoader.exists(scene_path) else null
		if packed:
			# El ciervo .glb que estás usando tiene los ejes intercambiados y su tamaño de exportación es gigantesco
			# Debemos aislar su arreglo gráfico detrás de un "Pivote".
			var pivot = Node3D.new()
			pivot.name = "ModelPivot"
			add_child(pivot)
			
			var inner_model = packed.instantiate()
			pivot.add_child(inner_model)
			
			# Escala del modelo re-exportado desde Blender
			inner_model.scale = Vector3.ONE * (1.0 if es_nuevo else 0.5)   # el nuevo ya está en metros
			
			_anim_player = _find_anim_player(inner_model)
			if _anim_player:
				# Configurar animaciones para loop
				for lib_name in _anim_player.get_animation_library_list():
					var lib: AnimationLibrary = _anim_player.get_animation_library(lib_name)
					if lib:
						for anim_name in lib.get_animation_list():
							var anim: Animation = lib.get_animation(anim_name)
							if anim_name in ["Walk", "Run", "Bark", "quieto", "caminar", "correr", "comer"]:
								anim.loop_mode = Animation.LOOP_LINEAR
							else:
								anim.loop_mode = Animation.LOOP_NONE
				_play_anim("Idle")
			
			# Engañamos a Deer3D.gd para que piense que _model es el pivote, así la lógica original operará feliz sobre el pivote
			_model = pivot
		else:
			# Fallback: cubo marrón si no carga el .glb
			_model = Node3D.new()
			add_child(_model)
			var mesh_inst := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.2, 0.3, 0.5)
			mesh_inst.mesh = mesh
			mesh_inst.position.y = 0.25
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.55, 0.38, 0.22)
			mesh_inst.material_override = mat
			_model.add_child(mesh_inst)
	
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
	
	# Mapeo de nombres de animación del modelo
	# Los animales de bloques nombran en castellano: primero el nombre exacto.
	var es: String = {"Idle": "quieto", "Walk": "caminar", "Run": "correr", "Eat": "comer", "Death": "morir"}.get(anim_name, "")
	if es != "" and _anim_player.has_animation(es):
		if _current_anim != es:
			_anim_player.play(es, 0.2)
			_current_anim = es
		return
	var dict: Dictionary = {
		"Idle": ["idle", "bark", "reposo", "comer", "eat"],
		"Eat": ["eat", "comer", "pastar", "bark"],
		"Walk": ["walk", "caminar", "andar"],
		"Run": ["run", "correr", "caminar"],
		"Death": ["death", "die", "morir", "muerte"]
	}
	
	var possible_names: Array = dict.get(anim_name, [anim_name.to_lower()])
	var target_anim: String = ""
	
	for a in _anim_player.get_animation_list():
		var l: String = a.to_lower()
		for p in possible_names:
			if l.contains(p):
				target_anim = a
				break
		if target_anim != "": break
		
	if target_anim == "":
		var lst := _anim_player.get_animation_list()
		if lst.size() > 0: target_anim = lst[0]
		else: return
		
	if _current_anim != target_anim:
		_anim_player.play(target_anim)
		_current_anim = target_anim

func reset(new_type: String) -> void:
	deer_type = new_type
	_apply_type_stats()
	
	if _model:
		match deer_type:
			"fawn": _model.scale = Vector3.ONE * 0.45
			"doe": _model.scale = Vector3.ONE * 0.70
			"buck": _model.scale = Vector3.ONE * 0.90
	
	for child in get_children():
		if child is Label3D:
			match deer_type:
				"fawn": child.text = "🦌"; child.position.y = 0.45
				"doe": child.text = "🦌"; child.position.y = 0.65
				"buck": child.text = "🦌👑"; child.position.y = 0.9
	
	is_alive = true
	state = DeerState.IDLE
	visible = true
	# Un ciervo reciclado del pool no hereda la herida ni la manada del anterior.
	_wound_speed_mult = 1.0
	_herd_leader = null
	if "pending_damage" in self:
		set("pending_damage", 0.0)
	scale = Vector3.ONE
	collision_layer = 8
	set_physics_process(true)
	set_process(true)
	velocity = Vector3.ZERO
	_state_timer = randf_range(1.0, 3.0)
	_cached_threat = null
	_detect_timer = 0.0
	_flee_from = null
	_zigzag_timer = 0.0
	spawn_pos = global_position
	home_pos = global_position

func _physics_process(delta: float) -> void:
	if not is_alive: return
	if state == DeerState.DEAD: return
	if _gm and _gm.game_speed <= 0.0: return
	
	var frame: int = Engine.get_physics_frames()
	# Lejos de la cámara (DeerManager3D marca far_lod) la IA corre cada 8 cuadros con
	# el tiempo acumulado; cerca, cada 2.
	var every: int = 8 if far_lod else 2
	var is_ai_frame: bool = (frame % every) == (get_instance_id() % every)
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
	
	if _world:
		var ty: float = _world.get_height_cached(global_position.x, global_position.z)
		if is_finite(ty):
			global_position.y = lerp(global_position.y, ty, 10.0 * delta)
		if not global_position.is_finite() or global_position.y < -50.0:
			global_position = Vector3(spawn_pos.x, 0.0, spawn_pos.z)
			velocity = Vector3.ZERO
	
	_update_animation(delta)
	
	var spd: float = Vector2(velocity.x, velocity.z).length()
	if spd < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	if _world and spd > 0.1:
		velocity = MovementUtils.avoid_water(_world, global_position, velocity, 2.5)
	
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	
	# La velocidad que decidió la IA vale también en los cuadros intermedios: antes se
	# ponía en cero y todos los ciervos andaban a media velocidad.
	if is_ai_frame or not far_lod:
		move_and_slide()
	else:
		# Lejos e invisible: se desliza sin colisiones; la altura la corrige el cuadro de IA.
		global_position += Vector3(velocity.x, 0.0, velocity.z) * delta

func _run_state(delta: float) -> void:
	match state:
		DeerState.IDLE: _state_idle(delta)
		DeerState.GRAZING: _state_grazing(delta)
		DeerState.WALKING: _state_walking(delta)
		DeerState.FLEEING: _state_fleeing(delta)

func _state_idle(_delta: float) -> void:
	velocity = Vector3.ZERO
	if _state_timer <= 0.0:
		# Si se alejó demasiado del hogar, regresa
		if home_pos != Vector3.ZERO and global_position.distance_to(home_pos) > WANDER_MAX_DIST:
			_start_return_home()
			return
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
		_move_toward(delta, speed * 0.4)
	if _arrived_at_target() or _state_timer <= 0.0:
		state = DeerState.IDLE
		_state_timer = randf_range(IDLE_DURATION_MIN, IDLE_DURATION_MAX)

func _state_fleeing(delta: float) -> void:
	_zigzag_timer -= delta
	
	var current_threat = _detect_threat_throttled(delta)
	if current_threat:
		_flee_from = current_threat
	
	if _flee_from and is_instance_valid(_flee_from):
		if not _flee_from.global_position.is_finite():
			_flee_from = null
			state = DeerState.IDLE
			_state_timer = randf_range(2.0, 4.0)
			return
		var away: Vector3 = (global_position - _flee_from.global_position).normalized()
		if not away.is_finite():
			away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		away.y = 0
		
		if _zigzag_timer <= 0.0:
			_zigzag_timer = randf_range(1.0, 2.0)
			var zigzag_angle: float = randf_range(-0.6, 0.6)
			away = away.rotated(Vector3.UP, zigzag_angle)
		
		if _world and _world.has_method("is_water_at"):
			var test_x: float = global_position.x + away.x * 3.0
			var test_z: float = global_position.z + away.z * 3.0
			if _world.is_water_at(test_x, test_z):
				away = away.rotated(Vector3.UP, PI * 0.5)
		
		velocity = away * speed * FLEE_SPEED_MULT * _wound_speed_mult
		
		# Rastro de sangre si está herido
		if _wound_speed_mult < 1.0:
			_blood_timer -= delta
			if _blood_timer <= 0.0:
				_blood_timer = randf_range(1.0, 2.0)
				_spawn_blood_drop()
		
		var threat_dist: float = global_position.distance_to(_flee_from.global_position)
		if threat_dist > SAFE_DISTANCE:
			_flee_from = null
			state = DeerState.IDLE
			_state_timer = randf_range(2.0, 4.0)
			spawn_pos = global_position
			return
	else:
		_flee_from = null
		state = DeerState.IDLE
		_state_timer = randf_range(2.0, 5.0)
		spawn_pos = global_position
		return
	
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
		_target_pos = spawn_pos
	
	state = DeerState.WALKING
	_state_timer = randf_range(6.0, 15.0)

func _start_flee() -> void:
	state = DeerState.FLEEING
	_state_timer = randf_range(8.0, 12.0)
	_zigzag_timer = 0.0

func _start_return_home() -> void:
	"""Fuerza al venado a caminar de regreso a su zona de origen."""
	_target_pos = home_pos + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	if _world:
		_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
	state = DeerState.WALKING
	_state_timer = randf_range(15.0, 25.0)
	spawn_pos = home_pos  # restaurar spawn_pos también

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
		var wolf = tracker.get_nearest(global_position, DETECTION_RANGE, "wolves", self )
		if wolf and is_instance_valid(wolf) and wolf.is_alive: return wolf
		# Cazadores detectados a 8u, otros aldeanos solo a 3u
		var villager = tracker.get_nearest(global_position, 8.0, "villagers", self)
		if villager and is_instance_valid(villager) and villager.is_alive:
			var v_job: String = str(villager.get("job")) if villager.get("job") != null else ""
			if v_job == "hunter":
				return villager  # cazador detectado a 8u
			# aldeano normal — solo a 3u
			var vdist: float = global_position.distance_to(villager.global_position)
			if vdist <= 3.0:
				return villager
	return null

func _move_toward(delta: float, spd: float) -> void:
	var dir: Vector3 = _target_pos - global_position
	dir.y = 0
	if dir.length() > 1.5:
		dir = dir.normalized()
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

func take_damage(amount: float, attacker: Node = null) -> void:
	health = maxf(health - amount, 0.0)
	var pending: float = get_meta("pending_damage", 0.0)
	set_meta("pending_damage", maxf(pending - amount, 0.0))
	# Velocidad reducida proporcional al daño: a 50% HP corre al 70%, a 25% HP al 55%
	var hp_ratio: float = health / _max_health if _max_health > 0.0 else 0.0
	_wound_speed_mult = lerpf(0.4, 1.0, hp_ratio)  # 100% HP = 1.0, 0% HP = 0.4
	if health <= 0:
		_die()
	else:
		# Huye del atacante si sobrevive al daño
		if attacker and is_instance_valid(attacker) and state != DeerState.FLEEING:
			_flee_from = attacker
			_start_flee()

func _spawn_blood_drop() -> void:
	"""Crear una gota de sangre procedural en el suelo."""
	if not is_inside_tree(): return
	if not is_alive: return
	var main_node = get_node_or_null("/root/Main")
	if not main_node: return
	
	var drop := MeshInstance3D.new()
	var mesh := PlaneMesh.new()
	var drop_size: float = randf_range(0.08, 0.18)
	mesh.size = Vector2(drop_size, drop_size)
	drop.mesh = mesh
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.02, 0.02, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material_override = mat
	
	var pos := global_position + Vector3(randf_range(-0.2, 0.2), 0.02, randf_range(-0.2, 0.2))
	if _world and _world.has_method("get_height"):
		pos.y = _world.get_height(pos.x, pos.z) + 0.02
	
	# Agregar al árbol ANTES de setear global_position
	main_node.add_child(drop)
	drop.global_position = pos
	drop.rotation.y = randf() * TAU
	
	# Desvanecer y eliminar después de 30 segundos
	var tween := drop.create_tween()
	tween.tween_interval(25.0)
	tween.tween_property(mat, "albedo_color:a", 0.0, 5.0)
	tween.tween_callback(drop.queue_free)

func _die() -> void:
	if not is_alive: return
	if not is_inside_tree(): return
	is_alive = false
	state = DeerState.DEAD
	velocity = Vector3.ZERO
	collision_layer = 0
	
	var meat_amount: int = 1
	var hide_amount: int = 1
	match deer_type:
		"fawn": meat_amount = 1; hide_amount = 1
		"doe":  meat_amount = 2; hide_amount = 1
		"buck": meat_amount = 3; hide_amount = 2
	
	var main = get_node_or_null("/root/Main")
	if main:
		_spawn_loot_pile(main, global_position, "raw_meat", meat_amount, "🥩", Color(0.65, 0.2, 0.2))
		_spawn_loot_pile(main, global_position + Vector3(0.4, 0, 0.2), "hide", hide_amount, "🐚", Color(0.72, 0.58, 0.38))
	
	if _gm:
		_gm.game_notification.emit("🦌💀 Un ciervo cayó (+%d 🍖 +%d 🐚 en el suelo)" % [meat_amount, hide_amount], "info")
	
	_play_anim("Death")
	
	var tween := create_tween()
	tween.tween_interval(2.5) # dar tiempo a la animación de morir
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 1.0).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_on_death_tween_done)

func _on_death_tween_done() -> void:
	visible = false
	set_physics_process(false)
	set_process(false)

func _spawn_loot_pile(main_node: Node, pos: Vector3, res_type: String, amount: int, icon: String, color: Color) -> void:
	"""Crear una pila de loot en el suelo (carne o cuero)."""
	var pile := Node3D.new()
	pile.name = "Pile_%s" % res_type
	pile.position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	pile.set_meta("hunter_only", true)
	
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.22, 0.10, 0.18)
	mesh_inst.mesh = mesh
	mesh_inst.position.y = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_inst.material_override = mat
	pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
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
