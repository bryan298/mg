extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Wolf3D.gd — IA del lobo adaptada a 3D
##  Merodea, detecta, acecha, persigue, ataca, huye
## ═══════════════════════════════════════════════════════════

enum WolfState {
	IDLE_AT_DEN, ROAMING, STALKING, CHASING,
	ATTACKING, EATING, FLEEING, RETURNING_TO_DEN
}

# Modelos GLB por tipo
const WOLF_MODELS: Dictionary = {
	"pup": "res://assets/characters/wolf_pup.glb",
	"normal": "res://assets/characters/wolf_normal.glb",
	"alpha": "res://assets/characters/wolf_alpha.glb",
}

var wolf_type: String = "normal"  # Se asigna desde WolfManager3D

var state: WolfState = WolfState.IDLE_AT_DEN
var health: float = 60.0
const MAX_HEALTH: float = 60.0
var speed: float = 2.5
var damage: float = 8.0

var den_pos: Vector3 = Vector3.ZERO
var _target: Node = null
var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _roam_timer: float = 0.0
var _anim_timer: float = 0.0
var is_alive: bool = true

var _world: Node3D = null
var _model: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""

const DETECTION_RANGE: float = 20.0
const DETECTION_RANGE_NIGHT: float = 30.0
const ATTACK_RANGE: float = 2.0
const ROAM_RADIUS: float = 25.0
const DEN_RETURN_DIST: float = 40.0
const FLEE_THRESHOLD: float = 0.3
const GROUP_SCARE_COUNT: int = 3
const GROUP_SCARE_RANGE: float = 12.0


func _ready() -> void:
	add_to_group("wolves")
	
	# Colisiones: Layer 4 (lobos), solo detectar Layer 1 (terreno)
	collision_layer = 4
	collision_mask = 1
	
	# Stats según tipo
	match wolf_type:
		"pup":
			health = 30.0
			speed = 2.0
			damage = 4.0
		"normal":
			health = 60.0
			speed = 2.5
			damage = 8.0
		"alpha":
			health = 100.0
			speed = 3.0
			damage = 14.0
	
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	_build_visual()
	_state_timer = randf_range(2.0, 5.0)
	_roam_timer = randf_range(3.0, 8.0)


func _build_visual() -> void:
	var model_path: String = WOLF_MODELS.get(wolf_type, WOLF_MODELS["normal"])
	var packed = load(model_path)
	if packed:
		_model = packed.instantiate()
		_model.scale = Vector3.ONE * 0.8
		add_child(_model)
		_anim_player = _find_anim_player(_model)
		if _anim_player:
			# Configurar animaciones como loop
			for lib_name in _anim_player.get_animation_library_list():
				var anim_lib: AnimationLibrary = _anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						anim.loop_mode = Animation.LOOP_LINEAR
			print("[Wolf] 🐺 %s — anims: %s" % [wolf_type, _anim_player.get_animation_list()])
	else:
		# Fallback simple
		_model = Node3D.new()
		add_child(_model)
		var body := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.15
		mesh.height = 0.5
		body.mesh = mesh
		body.rotation.z = PI * 0.5
		body.position.y = 0.2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.4, 0.4)
		body.material_override = mat
		_model.add_child(body)
	
	# Etiqueta
	var emoji: String = "🐺" if wolf_type != "pup" else "🐕"
	if wolf_type == "alpha": emoji = "🐺👑"
	var lbl := Label3D.new()
	lbl.text = emoji
	lbl.position.y = 0.5
	lbl.font_size = 32
	lbl.pixel_size = 0.005
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	add_child(lbl)
	
	# Colisión
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.15 if wolf_type == "pup" else 0.2
	shape.height = 0.4 if wolf_type == "pup" else 0.5
	col.shape = shape
	col.position.y = 0.20
	add_child(col)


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
	_anim_timer += delta
	_state_timer -= delta
	_attack_cooldown -= delta
	
	if state != WolfState.FLEEING and _should_flee_from_group():
		_flee_to_den()
		return
	
	_run_state(delta)
	
	if _world:
		var ty: float = _world.get_height(global_position.x, global_position.z)
		global_position.y = ty
	
	# Animaciones y rotación
	_update_wolf_animation(delta)
	
	# Anti-deslizamiento
	var spd_check: float = Vector2(velocity.x, velocity.z).length()
	if spd_check < 0.05:
		velocity.x = 0
		velocity.z = 0
	
	move_and_slide()


func _update_wolf_animation(delta: float) -> void:
	if not _model: return
	var spd: float = Vector2(velocity.x, velocity.z).length()
	
	# Rotar hacia dirección de movimiento
	if spd > 0.1:
		var dir: Vector3 = velocity.normalized()
		if dir.length_squared() > 0.01:
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), delta * 5.0)
	
	match state:
		WolfState.EATING:
			_play_anim("Eat")
		WolfState.IDLE_AT_DEN:
			if _state_timer > 5.0:
				_play_anim("Sleep")
			else:
				_play_anim("Walk")  # Idle = walk lento
		WolfState.CHASING, WolfState.FLEEING:
			_play_anim("Run")
		WolfState.STALKING:
			_play_anim("Walk")
		_:
			if spd > 2.0:
				_play_anim("Run")
			elif spd > 0.1:
				_play_anim("Walk")
			else:
				_play_anim("Walk")


func _run_state(delta: float) -> void:
	match state:
		WolfState.IDLE_AT_DEN:
			velocity = Vector3.ZERO
			health = minf(health + delta * 2.0, MAX_HEALTH)
			if _state_timer <= 0.0:
				if randf() < _get_aggression():
					_start_roaming()
				else:
					_state_timer = randf_range(3.0, 8.0)
		
		WolfState.ROAMING:
			_move_toward(delta, speed)
			_roam_timer -= delta
			var prey = _detect_prey()
			if prey != null:
				_target = prey
				state = WolfState.STALKING
				return
			if _arrived_at_target() or _roam_timer <= 0.0:
				if global_position.distance_to(den_pos) > DEN_RETURN_DIST:
					_target_pos = den_pos
					state = WolfState.RETURNING_TO_DEN
				else:
					_start_roaming()
		
		WolfState.STALKING:
			if not _is_target_valid():
				_start_roaming(); return
			var dir: Vector3 = (_target.global_position - global_position).normalized()
			dir.y = 0
			velocity = dir * speed * 0.5
			move_and_slide()
			if global_position.distance_to(_target.global_position) < ATTACK_RANGE * 3:
				state = WolfState.CHASING
		
		WolfState.CHASING:
			if not _is_target_valid():
				_start_roaming(); return
			var dir: Vector3 = (_target.global_position - global_position).normalized()
			dir.y = 0
			velocity = dir * speed * 1.3
			move_and_slide()
			var dist: float = global_position.distance_to(_target.global_position)
			if dist < ATTACK_RANGE:
				state = WolfState.ATTACKING
				_attack_cooldown = 0.0
			elif dist > DETECTION_RANGE_NIGHT * 2:
				_target = null
				_start_roaming()
		
		WolfState.ATTACKING:
			velocity = Vector3.ZERO
			if not _is_target_valid():
				_start_roaming(); return
			if global_position.distance_to(_target.global_position) > ATTACK_RANGE * 2:
				state = WolfState.CHASING; return
			if _attack_cooldown <= 0.0:
				_do_attack()
				_attack_cooldown = 1.5
		
		WolfState.EATING:
			velocity = Vector3.ZERO
			if _state_timer <= 0.0:
				_target_pos = den_pos
				state = WolfState.RETURNING_TO_DEN
		
		WolfState.FLEEING:
			_move_toward(delta, speed * 1.5)
			if _arrived_at_target() or global_position.distance_to(den_pos) < 3.0:
				state = WolfState.IDLE_AT_DEN
				_state_timer = randf_range(10.0, 20.0)
		
		WolfState.RETURNING_TO_DEN:
			_move_toward(delta, speed)
			if _arrived_at_target() or global_position.distance_to(den_pos) < 3.0:
				state = WolfState.IDLE_AT_DEN
				_state_timer = randf_range(5.0, 10.0)


func _detect_prey() -> Node:
	var vm = get_node_or_null("/root/Main/VillagerManager")
	if vm == null: return null
	var gm = get_node_or_null("/root/GameManager3D")
	var detect_range: float = DETECTION_RANGE
	if gm and (gm.is_night() or gm.season == 3):
		detect_range = DETECTION_RANGE_NIGHT
	var best: Node = null
	var best_dist: float = detect_range
	for v in vm.villagers:
		if not is_instance_valid(v): continue
		if not v.needs.is_alive: continue
		var d: float = global_position.distance_to(v.global_position)
		if d < best_dist:
			if _count_nearby_villagers(v.global_position) >= GROUP_SCARE_COUNT:
				continue
			best = v
			best_dist = d
	return best


func _count_nearby_villagers(pos: Vector3) -> int:
	var vm = get_node_or_null("/root/Main/VillagerManager")
	if vm == null: return 0
	var count: int = 0
	for v in vm.villagers:
		if is_instance_valid(v) and v.needs.is_alive:
			if pos.distance_to(v.global_position) < GROUP_SCARE_RANGE:
				count += 1
	return count


func _should_flee_from_group() -> bool:
	return _count_nearby_villagers(global_position) >= GROUP_SCARE_COUNT


func _do_attack() -> void:
	if not _is_target_valid(): return
	var v = _target
	var gm = get_node_or_null("/root/GameManager3D")
	var actual_damage: float = damage
	if gm and gm.season == 3: actual_damage *= 1.3
	v.needs.health -= actual_damage
	if randf() < 0.05 and not v.needs.is_sick:
		v.needs.is_sick = true
		v.needs.sickness_type = "rabies"
		v.needs.sickness_timer = randf_range(5.0, 10.0)
		if gm: gm.emit_signal("notification",
			"🦠 ¡%s fue infectado con rabia!" % v.villager_name, "danger")
	if _attack_cooldown <= 0.1 and gm:
		gm.emit_signal("notification",
			"🐺 ¡Un lobo está atacando a %s!" % v.villager_name, "danger")
	if v.needs.health <= 0.0:
		v.needs.is_alive = false
		v.needs.cause_of_death = "lobo"
		_target = null
		state = WolfState.EATING
		_state_timer = randf_range(3.0, 5.0)


func take_damage(amount: float) -> void:
	health -= amount
	if health <= 0.0:
		_die()
	elif health / MAX_HEALTH < FLEE_THRESHOLD:
		_flee_to_den()


func _die() -> void:
	is_alive = false
	var fm = get_node_or_null("/root/Main/FoodManager")
	if fm and fm.has_method("add_wolf_meat_drop"):
		fm.add_wolf_meat_drop()
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.emit_signal("notification", "🐺☠️ Lobo eliminado (+🥩)", "success")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.8)
	tween.tween_callback(func(): queue_free())


func _flee_to_den() -> void:
	_target = null
	_target_pos = den_pos
	state = WolfState.FLEEING


func _get_aggression() -> float:
	var base: float = 0.3
	var gm = get_node_or_null("/root/GameManager3D")
	if not gm: return base
	if gm.is_night(): base += 0.25
	if gm.season == 3: base += 0.3
	elif gm.season == 2: base += 0.1
	if gm.season == 1: base -= 0.15
	return clampf(base, 0.1, 0.9)


func _start_roaming() -> void:
	var angle: float = randf() * TAU
	var dist: float = randf_range(5.0, ROAM_RADIUS)
	_target_pos = den_pos + Vector3(cos(angle), 0, sin(angle)) * dist
	if _world:
		_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
	state = WolfState.ROAMING
	_roam_timer = randf_range(5.0, 12.0)


func _move_toward(delta: float, spd: float) -> void:
	var dir: Vector3 = _target_pos - global_position
	dir.y = 0
	if dir.length() > 1.5:
		dir = dir.normalized()
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
	else:
		velocity.x = 0
		velocity.z = 0


func _arrived_at_target() -> bool:
	var flat := Vector2(global_position.x, global_position.z)
	var flat_t := Vector2(_target_pos.x, _target_pos.z)
	return flat.distance_to(flat_t) < 2.0


func _is_target_valid() -> bool:
	return _target != null and is_instance_valid(_target) and _target.needs.is_alive
