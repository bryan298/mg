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
var _chase_timer: float = 0.0  # Tiempo persiguiendo — se cansa
var is_alive: bool = true

var _world: Node3D = null
var _main: Node = null
var _gm: Node = null
var _vm: Node = null
var _fm: Node = null
var _tm: Node = null
var _bm: Node = null
var _bpm: Node = null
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
const PACK_CALL_RANGE: float = 35.0  # Rango del aullido para llamar a la manada
const MAX_CHASE_TIME: float = 6.0     # Segundos antes de cansarse (alfa=9)
const MAX_CHASE_DIST_FROM_DEN: float = 40.0  # No alejarse más de esto de la guarida

var _howl_cooldown: float = 0.0  # Evitar spam de aullidos


func _ready() -> void:

	_main = get_node_or_null("/root/Main")
	_gm = get_node_or_null("/root/GameManager3D")
	if _main:
		_vm = _main.get_node_or_null("VillagerManager")
		_fm = _main.get_node_or_null("FoodManager")
		_tm = _main.get_node_or_null("TreeManager")
		_bm = _main.get_node_or_null("BuildingManager")
		_bpm = _main.get_node_or_null("BerryPatchManager")
		if not _world:
			_world = _main.get_node_or_null("WorldGenerator")

	add_to_group("wolves")
	
	# Colisiones: Layer 4 (lobos), solo detectar Layer 1 (terreno)
	collision_layer = 4
	collision_mask = 1
	
	# Stats según tipo (velocidades reducidas — lobos dependen de acecho)
	match wolf_type:
		"pup":
			health = 30.0
			speed = 1.5
			damage = 4.0
		"normal":
			health = 60.0
			speed = 2.0
			damage = 8.0
		"alpha":
			health = 100.0
			speed = 2.5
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
	
	# Pausa check (Engine.time_scale maneja la aceleración)
	if _gm and _gm.game_speed <= 0.0: return
	
	_anim_timer += delta
	_state_timer -= delta
	_attack_cooldown -= delta
	_howl_cooldown -= delta
	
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
	
	# Animación basada en ESTADO, no solo en velocidad
	match state:
		WolfState.EATING:
			_play_anim("Eat")
		WolfState.IDLE_AT_DEN:
			if _state_timer > 5.0:
				_play_anim("Sleep")
			else:
				# Quieto en la guarida = Idle (no Walk)
				if _anim_player and _anim_player.has_animation("Idle"):
					_play_anim("Idle")
				else:
					_play_anim("Walk")
		WolfState.ATTACKING:
			if _anim_player and _anim_player.has_animation("Attack"):
				_play_anim("Attack")
			else:
				_play_anim("Walk")
		WolfState.CHASING, WolfState.FLEEING:
			# Solo correr cuando persigue o huye
			_play_anim("Run")
		WolfState.STALKING:
			# Acecho = caminar muy lento
			_play_anim("Walk")
		WolfState.ROAMING, WolfState.RETURNING_TO_DEN:
			# Merodear y regresar = caminar tranquilo
			if spd > 0.1:
				_play_anim("Walk")
			else:
				if _anim_player and _anim_player.has_animation("Idle"):
					_play_anim("Idle")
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
			# Merodear = caminar tranquilo (45% de velocidad)
			_move_toward(delta, speed * 0.45)
			_roam_timer -= delta
			var prey = _detect_prey()
			if prey != null:
				_target = prey
				state = WolfState.STALKING
				# 🐺 MANADA: Avisar a los demás lobos cercanos
				_howl_pack_attack(prey)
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
			var stalk_dir: Vector3 = (_target.global_position - global_position).normalized()
			stalk_dir.y = 0
			velocity = stalk_dir * speed * 0.35
			move_and_slide()
			var stalk_dist: float = global_position.distance_to(_target.global_position)
			if stalk_dist < ATTACK_RANGE * 2.5:
				state = WolfState.CHASING
				_chase_timer = 0.0
			elif stalk_dist > 35.0:
				_target = null
				_start_roaming()
		
		WolfState.CHASING:
			if not _is_target_valid():
				_start_roaming(); return
			
			# Cansancio progresivo
			_chase_timer += delta
			var max_chase: float = MAX_CHASE_TIME
			if wolf_type == "alpha": max_chase *= 1.5
			if wolf_type == "pup": max_chase *= 0.5
			
			if _chase_timer > max_chase:
				_target = null
				_target_pos = den_pos
				state = WolfState.RETURNING_TO_DEN
				return
			
			if global_position.distance_to(den_pos) > MAX_CHASE_DIST_FROM_DEN:
				_target = null
				_target_pos = den_pos
				state = WolfState.RETURNING_TO_DEN
				return
			
			# Velocidad decae con cansancio: empieza a 1.2x, baja a 0.7x
			var fatigue: float = clampf(_chase_timer / max_chase, 0.0, 1.0)
			var chase_speed_mult: float = lerpf(1.2, 0.7, fatigue)
			
			# Flanqueo
			var chase_dir: Vector3 = (_target.global_position - global_position).normalized()
			chase_dir.y = 0
			var flank_offset: float = sin(_anim_timer * 0.8 + global_position.x * 0.5) * 0.3
			var flank: Vector3 = Vector3(-chase_dir.z, 0, chase_dir.x) * flank_offset
			velocity = (chase_dir + flank).normalized() * speed * chase_speed_mult
			move_and_slide()
			var dist: float = global_position.distance_to(_target.global_position)
			if dist < ATTACK_RANGE:
				state = WolfState.ATTACKING
				_attack_cooldown = 0.0
			elif dist > 35.0:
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
			# Regresar caminando tranquilo (50% de velocidad)
			_move_toward(delta, speed * 0.5)
			if _arrived_at_target() or global_position.distance_to(den_pos) < 3.0:
				state = WolfState.IDLE_AT_DEN
				_state_timer = randf_range(5.0, 10.0)


func _detect_prey() -> Node:
	var vm = _vm
	var gm = _gm
	var detect_range: float = DETECTION_RANGE
	if gm and (gm.is_night() or gm.season == 3):
		detect_range = DETECTION_RANGE_NIGHT
	# Alfas tienen mejor detección
	if wolf_type == "alpha":
		detect_range *= 1.5
	var best: Node = null
	var best_score: float = -1.0
	
	# Buscar aldeanos
	if vm:
		for v in vm.villagers:
			if not is_instance_valid(v): continue
			if not v.needs.is_alive: continue
			var d: float = global_position.distance_to(v.global_position)
			if d >= detect_range: continue
			if _count_nearby_villagers(v.global_position) >= GROUP_SCARE_COUNT:
				continue
			var score: float = (detect_range - d) / detect_range
			var health_pct: float = v.needs.health / 100.0
			score += (1.0 - health_pct) * 0.5
			if score > best_score:
				best = v
				best_score = score
	
	# Buscar ciervos (presa más fácil — bonus de score)
	var deer_list = get_tree().get_nodes_in_group("deer")
	for deer in deer_list:
		if not is_instance_valid(deer): continue
		if not deer.is_alive: continue
		var d: float = global_position.distance_to(deer.global_position)
		if d >= detect_range: continue
		var score: float = (detect_range - d) / detect_range
		score += 0.3  # Ciervos son presa más fácil
		if deer.health < 20.0: score += 0.4  # Herido = presa fácil
		if score > best_score:
			best = deer
			best_score = score
	
	return best


func _count_nearby_villagers(pos: Vector3) -> int:
	var vm = _vm
	if vm == null: return 0
	var count: int = 0
	for v in vm.villagers:
		if is_instance_valid(v) and v.needs.is_alive:
			if pos.distance_to(v.global_position) < GROUP_SCARE_RANGE:
				count += 1
	return count


func _should_flee_from_group() -> bool:
	return _count_nearby_villagers(global_position) >= GROUP_SCARE_COUNT


# ════════════════════════════════════════════════════════════
#  INTELIGENCIA DE MANADA
# ════════════════════════════════════════════════════════════

func _howl_pack_attack(prey: Node) -> void:
	"""Aullido de caza: alertar lobos cercanos de la misma guarida."""
	# Los cachorros no lideran ataques
	if wolf_type == "pup": return
	if _howl_cooldown > 0.0: return
	_howl_cooldown = 15.0  # No aullar más de 1 vez cada 15s
	
	var call_range: float = PACK_CALL_RANGE
	if wolf_type == "alpha": call_range *= 1.5  # Alpha aulla más lejos
	
	# Buscar lobos cercanos del mismo grupo
	var wolves_in_group = get_tree().get_nodes_in_group("wolves")
	var recruited: int = 0
	for other_wolf in wolves_in_group:
		if other_wolf == self: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		# Solo reclutar lobos que estén idle o merodeando (no los que ya cazan)
		if other_wolf.state != WolfState.ROAMING and other_wolf.state != WolfState.IDLE_AT_DEN:
			continue
		if global_position.distance_to(other_wolf.global_position) > call_range:
			continue
		# ¡Únete a la caza!
		other_wolf._join_pack_hunt(prey)
		recruited += 1
	
	if recruited > 0 and _gm:
		_gm.emit_signal("notification", "🐺🌙 Manada de lobos aullando (%d lobos cazando)" % (recruited + 1), "danger")


func _join_pack_hunt(prey: Node) -> void:
	"""Llamado por otro lobo: unirse a caza en manada."""
	if not is_instance_valid(prey): return
	if not prey.is_alive: return
	_target = prey
	state = WolfState.CHASING


func _notify_alpha_fleeing() -> void:
	"""Si un alfa huye, toda la manada huye."""
	if wolf_type != "alpha": return
	var wolves_in_group = get_tree().get_nodes_in_group("wolves")
	for other_wolf in wolves_in_group:
		if other_wolf == self: continue
		if not is_instance_valid(other_wolf): continue
		if not other_wolf.is_alive: continue
		if global_position.distance_to(other_wolf.global_position) > PACK_CALL_RANGE:
			continue
		if other_wolf.state in [WolfState.CHASING, WolfState.ATTACKING, WolfState.STALKING]:
			other_wolf._flee_to_den()


func _do_attack() -> void:
	if not _is_target_valid(): return
	var v = _target
	var gm = _gm
	var actual_damage: float = damage
	if gm and gm.season == 3: actual_damage *= 1.3
	
	# Atacar ciervo (tiene .health y take_damage)
	if v.has_method("take_damage"):
		v.take_damage(actual_damage)
		if _attack_cooldown <= 0.1 and gm:
			gm.emit_signal("notification", "🐺 ¡Lobos cazando un ciervo!", "warning")
		if not v.is_alive:
			_target = null
			state = WolfState.EATING
			_state_timer = randf_range(3.0, 5.0)
		return
	
	# Atacar aldeano (tiene .needs)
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
	var fm = _fm
	if fm and fm.has_method("add_wolf_meat_drop"):
		fm.add_wolf_meat_drop()
	var gm = _gm
	if gm:
		gm.emit_signal("notification", "🐺☠️ Lobo eliminado (+🥩)", "success")
	var tween := create_tween()
	# modulate no funciona en 3D (es de CanvasItem) -> escalamos a 0
	tween.tween_property(self, "scale", Vector3.ZERO, 0.8).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func(): queue_free())


func _flee_to_den() -> void:
	_target = null
	_target_pos = den_pos
	state = WolfState.FLEEING
	# Si es alfa, toda la manada huye
	_notify_alpha_fleeing()


func _get_aggression() -> float:
	var base: float = 0.3
	var gm = _gm
	if not gm: return base
	if gm.is_night(): base += 0.25
	if gm.season == 3: base += 0.3
	elif gm.season == 2: base += 0.1
	if gm.season == 1: base -= 0.15
	return clampf(base, 0.1, 0.9)


func _start_roaming() -> void:
	# Intentar encontrar un destino que NO esté en agua
	for _attempt in range(8):
		var angle: float = randf() * TAU
		var dist: float = randf_range(5.0, ROAM_RADIUS)
		_target_pos = den_pos + Vector3(cos(angle), 0, sin(angle)) * dist
		if _world:
			# Rechazar posiciones en agua
			if _world.has_method("is_water_at") and _world.is_water_at(_target_pos.x, _target_pos.z):
				continue
			_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
		break
	state = WolfState.ROAMING
	_roam_timer = randf_range(5.0, 12.0)


func _move_toward(delta: float, spd: float) -> void:
	var dir: Vector3 = _target_pos - global_position
	dir.y = 0
	if dir.length() > 1.5:
		dir = dir.normalized()
		# Evitar agua: verificar próxima posición
		if _world and _world.has_method("is_water_at"):
			var next_x: float = global_position.x + dir.x * spd * delta * 3.0
			var next_z: float = global_position.z + dir.z * spd * delta * 3.0
			if _world.is_water_at(next_x, next_z):
				# Deflectar perpendicular al agua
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


func _is_target_valid() -> bool:
	if _target == null or not is_instance_valid(_target): return false
	# Ciervo
	if _target.has_method("take_damage"): return _target.is_alive
	# Aldeano
	return _target.needs.is_alive
