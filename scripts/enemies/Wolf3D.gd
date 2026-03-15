extends CharacterBody3D
## ═══════════════════════════════════════════════════════════
##  Wolf3D.gd — IA del lobo mejorada
##  Merodea, detecta, acecha, persigue, ataca, huye
## ═══════════════════════════════════════════════════════════

enum WolfState {
	IDLE_AT_DEN, ROAMING, STALKING, CIRCLING,
	CHASING, ATTACKING, EATING, FLEEING, RETURNING_TO_DEN
}

# Modelos GLB por tipo
const WOLF_MODELS: Dictionary = {
	"pup": "res://assets/characters/wolf_pup.glb",
	"normal": "res://assets/characters/wolf_normal.glb",
	"alpha": "res://assets/characters/wolf_alpha.glb",
}

var wolf_type: String = "normal"

var state: WolfState = WolfState.IDLE_AT_DEN
var health: float = 60.0
var max_health: float = 60.0 # Bug #86 fix: era const, ahora var para variar por tipo
var speed: float = 2.5
var damage: float = 8.0

var den_pos: Vector3 = Vector3.ZERO
var _target: Node = null
var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _roam_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_check_pos: Vector3 = Vector3.ZERO
var _anim_timer: float = 0.0
var _chase_timer: float = 0.0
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

const DETECTION_RANGE: float = 18.0
const DETECTION_RANGE_NIGHT: float = 30.0
const ATTACK_RANGE: float = 2.0
const ROAM_RADIUS: float = 30.0
const DEN_RETURN_DIST: float = 50.0
const FLEE_THRESHOLD: float = 0.3
const GROUP_SCARE_COUNT: int = 4  # Solo huyen si 4+ aldeanos juntos
const GROUP_SCARE_RANGE: float = 12.0
const PACK_CALL_RANGE: float = 35.0
const MAX_CHASE_TIME: float = 6.0
const MAX_CHASE_DIST_FROM_DEN: float = 40.0
const VILLAGE_DETECT_RANGE: float = 30.0 # Rango para detectar aldea

var _howl_cooldown: float = 0.0
var _detect_timer: float = 0.0
var _cached_prey: Node = null
var _combat: WolfCombat = null

# ── Nuevas variables para IA mejorada ──
var _stalk_pause_timer: float = 0.0 # Pausas al acechar
var _circle_angle: float = 0.0 # Ángulo al rodear presa
var _circle_direction: float = 1.0 # Sentido de giro (1 o -1)
var _attack_lunge: bool = false # Si está en medio de un salto
var _lunge_timer: float = 0.0 # Timer del salto
var _bite_retreat_timer: float = 0.0 # Retroceder después de morder
var _village_center: Vector3 = Vector3.ZERO # Centro aproximado de la aldea
var _has_village_center: bool = false


func _ready() -> void:
	# Usar Services autoload
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
		_vm = svc.villager_manager
		_fm = svc.food_manager
		_tm = svc.tree_manager
		_bm = svc.building_manager
		_bpm = svc.build_placement
	# Fallback
	_main = get_node_or_null("/root/Main")
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _main:
		if not _vm: _vm = _main.get_node_or_null("VillagerManager")
		if not _fm: _fm = _main.get_node_or_null("FoodManager")
		if not _tm: _tm = _main.get_node_or_null("TreeManager")
		if not _bm: _bm = _main.get_node_or_null("BuildingManager")
		if not _bpm: _bpm = _main.get_node_or_null("BuildPlacement")
	
	_combat = WolfCombat.new(self )
	
	# ESC-E1 fix: stats centralizados en una función reutilizable
	apply_type_stats()
	
	collision_layer = 4
	collision_mask = 1
	add_to_group("wolves")
	
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	_build_visual()
	_state_timer = randf_range(2.0, 5.0)
	_roam_timer = randf_range(3.0, 8.0)
	_circle_direction = [-1.0, 1.0][randi() % 2]
	
	# Detectar centro de la aldea (donde están los edificios)
	_update_village_center()


func _build_visual() -> void:
	var model_path: String = WOLF_MODELS.get(wolf_type, WOLF_MODELS["normal"])
	var packed = load(model_path)
	if packed:
		_model = packed.instantiate()
		_model.scale = Vector3.ONE * 0.8
		add_child(_model)
		_anim_player = _find_anim_player(_model)
		if _anim_player:
			for lib_name in _anim_player.get_animation_library_list():
				var anim_lib: AnimationLibrary = _anim_player.get_animation_library(lib_name)
				if anim_lib:
					for anim_name in anim_lib.get_animation_list():
						var anim: Animation = anim_lib.get_animation(anim_name)
						if anim_name in ["Walk", "Idle", "Run"]:
							anim.loop_mode = Animation.LOOP_LINEAR
						else:
							anim.loop_mode = Animation.LOOP_NONE
	else:
		push_warning("[Wolf3D] No se encontró modelo: %s — fallback" % model_path)
		_model = Node3D.new()
		add_child(_model)
		var body := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.12
		mesh.bottom_radius = 0.15
		mesh.height = 0.5
		body.mesh = mesh
		body.rotation.z = PI * 0.5
		body.position.y = 0.2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.4, 0.4)
		body.material_override = mat
		_model.add_child(body)
	
	# Label3D solo en debug
	if OS.is_debug_build():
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


## ═══════════════════════════════════════════════════════════
##  PHYSICS PROCESS
## ═══════════════════════════════════════════════════════════

func _physics_process(delta: float) -> void:
	if not is_alive: return
	
	if _gm and _gm.game_speed <= 0.0: return
	
	_anim_timer += delta
	_attack_cooldown -= delta
	_howl_cooldown -= delta
	_state_timer -= delta
	_stalk_pause_timer -= delta
	_lunge_timer -= delta
	_bite_retreat_timer -= delta
	
	# Flee check
	if state != WolfState.FLEEING and _should_flee_from_group():
		_flee_to_den()
		return
	
	# AI establece velocity (solo X/Z)
	_run_state(delta)
	
	# ── Forzar velocity.y = 0 siempre (movimiento horizontal puro) ──
	velocity.y = 0.0
	
	# Safety
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	
	# Limpiar micro-velocidades
	var spd_h: float = Vector2(velocity.x, velocity.z).length()
	if spd_h < 0.05:
		velocity = Vector3.ZERO
	
	# ── Water avoidance ──
	if _world and spd_h > 0.1 and _world.has_method("is_water_at"):
		var look_dist: float = spd_h * 1.5
		var dir_x: float = velocity.x / spd_h
		var dir_z: float = velocity.z / spd_h
		var check_x: float = global_position.x + dir_x * look_dist
		var check_z: float = global_position.z + dir_z * look_dist
		if _world.is_water_at(check_x, check_z):
			# Girar 90° en vez de cambio brusco
			velocity.x = -dir_z * spd_h
			velocity.z = dir_x * spd_h
	
	# ── Movimiento directo (sin move_and_slide = sin pelea con Y) ──
	global_position.x += velocity.x * delta
	global_position.z += velocity.z * delta
	
	# ── Snap suave al terreno ──
	if _world:
		var ty: float = _world.get_height_cached(global_position.x, global_position.z)
		if is_finite(ty):
			global_position.y = lerpf(global_position.y, ty, 6.0 * delta)
		if not global_position.is_finite() or global_position.y < -50.0:
			global_position = den_pos
			velocity = Vector3.ZERO
	
	# ── Stuck detection ──
	_stuck_timer += delta
	if _stuck_timer >= 30.0:
		_stuck_timer = 0.0
		if global_position.distance_to(_stuck_check_pos) < 3.0:
			if OS.is_debug_build():
				print("[Lobo] 🐺 %s stuck — regresando al den" % name)
			global_position = den_pos
			velocity = Vector3.ZERO
			state = WolfState.IDLE_AT_DEN
			_state_timer = randf_range(3.0, 8.0)
		_stuck_check_pos = global_position
	
	_update_wolf_animation(delta)


## ═══════════════════════════════════════════════════════════
##  ANIMACIÓN MEJORADA
## ═══════════════════════════════════════════════════════════

func _update_wolf_animation(delta: float) -> void:
	if not _model: return
	var spd: float = Vector2(velocity.x, velocity.z).length()
	
	# Rotar hacia dirección de movimiento
	if spd > 0.1:
		var dir: Vector3 = velocity.normalized()
		if dir.length_squared() > 0.01:
			var target_rot: float = atan2(dir.x, dir.z)
			rotation.y = lerp_angle(rotation.y, target_rot, delta * 8.0)
	
	# Ajustar escala Y para "agacharse" al acechar
	var target_scale_y: float = 1.0
	if state == WolfState.STALKING or state == WolfState.CIRCLING:
		target_scale_y = 0.75 # Se agacha
	_model.scale.y = lerp(_model.scale.y, target_scale_y, delta * 4.0)
	
	# Animación según velocidad y estado
	if _anim_player:
		match state:
			WolfState.CHASING, WolfState.FLEEING:
				_play_anim("Run")
				_anim_player.speed_scale = clampf(spd / speed, 0.8, 1.5)
			WolfState.ATTACKING:
				if _attack_lunge:
					_play_anim("Run")
					_anim_player.speed_scale = 2.0
				else:
					_play_anim("Idle")
					_anim_player.speed_scale = 1.0
			WolfState.STALKING, WolfState.CIRCLING:
				if _stalk_pause_timer > 0.0:
					_play_anim("Idle")
					_anim_player.speed_scale = 0.5
				else:
					_play_anim("Walk")
					_anim_player.speed_scale = 0.6 # Caminar lento y sigiloso
			WolfState.EATING:
				_play_anim("Idle")
				_anim_player.speed_scale = 0.7
			_:
				if spd > 0.1:
					_play_anim("Walk")
					_anim_player.speed_scale = clampf(spd / (speed * 0.6), 0.6, 1.2)
				else:
					if _anim_player.has_animation("Idle"):
						_play_anim("Idle")
					else:
						_play_anim("Walk")
					_anim_player.speed_scale = 1.0


## ═══════════════════════════════════════════════════════════
##  MÁQUINA DE ESTADOS MEJORADA
## ═══════════════════════════════════════════════════════════

func _run_state(delta: float) -> void:
	match state:
		WolfState.IDLE_AT_DEN:
			velocity = Vector3.ZERO
			health = minf(health + delta * 2.0, max_health)
			if _state_timer <= 0.0:
				# Detectar presas incluso en la guarida
				var den_prey = _detect_prey_throttled(delta)
				if den_prey != null:
					_target = den_prey
					state = WolfState.STALKING
					_stalk_pause_timer = randf_range(0.3, 1.0)
					_howl_pack_attack(den_prey)
					return
				if randf() < _get_aggression():
					_start_roaming()
				else:
					_state_timer = randf_range(3.0, 8.0)
		
		WolfState.ROAMING:
			_move_toward(delta, speed * 0.8)
			_roam_timer -= delta
			
			# Detectar presas
			var prey = _detect_prey_throttled(delta)
			if prey != null:
				_target = prey
				state = WolfState.STALKING
				_stalk_pause_timer = randf_range(0.5, 1.5) # Pausa inicial al detectar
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
				_start_roaming()
				return
			
			var stalk_dist: float = global_position.distance_to(_target.global_position)
			
			# ── Pausa periódica: se detiene, observa, luego avanza ──
			if _stalk_pause_timer > 0.0:
				velocity = Vector3.ZERO
				# Mirar fijamente a la presa
				var look_dir: Vector3 = (_target.global_position - global_position).normalized()
				if look_dir.length_squared() > 0.01:
					rotation.y = lerp_angle(rotation.y, atan2(look_dir.x, look_dir.z), delta * 3.0)
				return
			
			# ── Movimiento sigiloso con micro-pausas ──
			var stalk_dir: Vector3 = (_target.global_position - global_position).normalized()
			stalk_dir.y = 0
			
			# Acercarse lentamente en zig-zag sutil
			var zigzag: float = sin(_anim_timer * 1.2) * 0.15
			var perp: Vector3 = Vector3(-stalk_dir.z, 0, stalk_dir.x)
			velocity = (stalk_dir + perp * zigzag).normalized() * speed * 0.3
			
			# Programar pausas periódicas
			if randf() < delta * 0.4: # ~40% chance por segundo
				_stalk_pause_timer = randf_range(0.8, 2.0)
			
			# Transiciones según distancia
			if stalk_dist < ATTACK_RANGE * 4.0:
				# Cerca: empezar a rodear antes de atacar
				state = WolfState.CIRCLING
				_circle_angle = atan2(
					global_position.z - _target.global_position.z,
					global_position.x - _target.global_position.x
				)
				_state_timer = randf_range(2.0, 4.0) # Rodear 2-4 segundos
			elif stalk_dist > 35.0:
				_target = null
				_start_roaming()
		
		WolfState.CIRCLING:
			# ── NUEVO: Rodear a la presa antes de lanzarse ──
			if not _is_target_valid():
				_start_roaming()
				return
			
			var circle_radius: float = ATTACK_RANGE * 2.5
			_circle_angle += _circle_direction * delta * 1.2 # Girar alrededor
			
			# Posición objetivo: punto en el círculo alrededor de la presa
			var circle_pos: Vector3 = _target.global_position + Vector3(
				cos(_circle_angle) * circle_radius,
				0,
				sin(_circle_angle) * circle_radius
			)
			
			var dir_to_circle: Vector3 = (circle_pos - global_position)
			dir_to_circle.y = 0
			if dir_to_circle.length() > 0.5:
				velocity = dir_to_circle.normalized() * speed * 0.5
			else:
				velocity = Vector3.ZERO
			
			# Siempre mirar a la presa mientras rodea
			var look_at_prey: Vector3 = (_target.global_position - global_position).normalized()
			if look_at_prey.length_squared() > 0.01:
				rotation.y = lerp_angle(rotation.y, atan2(look_at_prey.x, look_at_prey.z), delta * 5.0)
			
		
			if _state_timer <= 0.0:
				# ¡Lanzarse al ataque!
				state = WolfState.CHASING
				_chase_timer = 0.0
			
			# Si la presa se aleja mucho, volver a acechar
			var circ_dist: float = global_position.distance_to(_target.global_position)
			if circ_dist > 15.0:
				state = WolfState.STALKING
				_stalk_pause_timer = randf_range(0.3, 1.0)
		
		WolfState.CHASING:
			if not _is_target_valid():
				_start_roaming()
				return
			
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
			
			# Velocidad: empieza rápido, decae con cansancio
			var fatigue: float = clampf(_chase_timer / max_chase, 0.0, 1.0)
			var chase_speed_mult: float = lerpf(1.4, 0.8, fatigue)
			
			# Flanqueo mejorado: curva suave + adaptación
			var to_prey: Vector3 = (_target.global_position - global_position).normalized()
			to_prey.y = 0
			
			# Offset de flanqueo varía con el tiempo y posición (no predecible)
			var flank_phase: float = _anim_timer * 0.6 + float(get_instance_id()) * 0.3
			var flank_amount: float = sin(flank_phase) * 0.35 * (1.0 - fatigue)
			var flank_perp: Vector3 = Vector3(-to_prey.z, 0, to_prey.x) * flank_amount
			
			velocity = (to_prey + flank_perp).normalized() * speed * chase_speed_mult
			
			var dist: float = global_position.distance_to(_target.global_position)
			if dist < ATTACK_RANGE:
				state = WolfState.ATTACKING
				_attack_cooldown = 0.0
				_attack_lunge = false
			elif dist > 40.0:
				_target = null
				_start_roaming()
		
		WolfState.ATTACKING:
			# BUG-C6 fix: validar target ANTES de acceder a sus propiedades
			if not _is_target_valid():
				_start_roaming()
				return
			var atk_dist: float = global_position.distance_to(_target.global_position)
			
			# ── Bite & Retreat: morder, retroceder, volver ──
			if _bite_retreat_timer > 0.0:
				# Fase de retroceso: alejarse de la presa
				var retreat_dir: Vector3 = (global_position - _target.global_position).normalized()
				retreat_dir.y = 0
				velocity = retreat_dir * speed * 0.8
				if _bite_retreat_timer <= 0.0 or atk_dist > ATTACK_RANGE * 3.0:
					_bite_retreat_timer = 0.0
					# Decidir: seguir atacando o rodear de nuevo
					if health / max_health < 0.5:
						_flee_to_den()
					elif randf() < 0.3:
						# 30% chance de rodear de nuevo antes de re-atacar
						state = WolfState.CIRCLING
						_circle_angle = atan2(
							global_position.z - _target.global_position.z,
							global_position.x - _target.global_position.x
						)
						_state_timer = randf_range(1.0, 2.0)
					else:
						state = WolfState.CHASING
						_chase_timer = 0.0
				return
			
			# ── Lunge (salto corto hacia la presa) ──
			if _attack_lunge and _lunge_timer > 0.0:
				var lunge_dir: Vector3 = (_target.global_position - global_position).normalized()
				lunge_dir.y = 0
				velocity = lunge_dir * speed * 2.0
				if atk_dist < ATTACK_RANGE * 0.8:
					_attack_lunge = false
					_lunge_timer = 0.0
				return
			
			# ── Ataque normal ──
			if atk_dist > ATTACK_RANGE * 2.5:
				state = WolfState.CHASING
				_chase_timer *= 0.5 # Reducir cansancio al volver a perseguir
				return
			
			# Acercarse lentamente al target si está fuera de rango
			if atk_dist > ATTACK_RANGE:
				var approach_dir: Vector3 = (_target.global_position - global_position).normalized()
				approach_dir.y = 0
				velocity = approach_dir * speed * 0.6
			else:
				velocity = Vector3.ZERO
			
			if _attack_cooldown <= 0.0:
				if atk_dist > ATTACK_RANGE * 1.5:
					# Demasiado lejos para morder, hacer lunge
					_attack_lunge = true
					_lunge_timer = 0.4
				else:
					_do_attack()
					_attack_cooldown = randf_range(1.2, 2.0) # Variación
					# Después de morder, retroceder brevemente
					_bite_retreat_timer = randf_range(0.4, 0.8)
		
		WolfState.EATING:
			velocity = Vector3.ZERO
			if _state_timer <= 0.0:
				_target_pos = den_pos
				state = WolfState.RETURNING_TO_DEN
		
		WolfState.FLEEING:
			_move_toward(delta, speed * 1.6)
			if _arrived_at_target() or global_position.distance_to(den_pos) < 3.0:
				state = WolfState.IDLE_AT_DEN
				_state_timer = randf_range(10.0, 20.0)
		
		WolfState.RETURNING_TO_DEN:
			_move_toward(delta, speed * 0.65)
			# Detectar presas de camino a casa
			var return_prey = _detect_prey_throttled(delta)
			if return_prey != null:
				_target = return_prey
				state = WolfState.STALKING
				_stalk_pause_timer = randf_range(0.3, 1.0)
				_howl_pack_attack(return_prey)
				return
			if _arrived_at_target() or global_position.distance_to(den_pos) < 3.0:
				state = WolfState.IDLE_AT_DEN
				_state_timer = randf_range(5.0, 10.0)


## ═══════════════════════════════════════════════════════════
##  DETECCIÓN Y PRESAS
## ═══════════════════════════════════════════════════════════

func _detect_prey_throttled(delta: float) -> Node:
	_detect_timer -= delta
	if _detect_timer > 0.0 and is_instance_valid(_cached_prey):
		if _cached_prey.is_alive:
			return _cached_prey
	_detect_timer = 0.5
	_cached_prey = _detect_prey()
	return _cached_prey

func _detect_prey() -> Node: return _combat.detect_prey()
func _count_nearby_villagers(pos: Vector3) -> int: return _combat.count_nearby_villagers(pos)
func _should_flee_from_group() -> bool: return _combat.should_flee_from_group()
func _howl_pack_attack(prey: Node) -> void: _combat.howl_pack_attack(prey)

func _join_pack_hunt(prey: Node) -> void:
	if not is_instance_valid(prey): return
	if not prey.is_alive: return
	_target = prey
	state = WolfState.STALKING
	_stalk_pause_timer = randf_range(0.2, 0.8)

func _notify_alpha_fleeing() -> void: _combat.notify_alpha_fleeing()
func _do_attack() -> void: _combat.do_attack()


## ═══════════════════════════════════════════════════════════
##  STATS CENTRALIZADOS
## ═══════════════════════════════════════════════════════════

## ESC-E1: fuente única de stats por tipo de lobo.
## Usado por Wolf3D._ready() y WolfManager3D._spawn_wolf_at_den().
func apply_type_stats() -> void:
	match wolf_type:
		"alpha":
			health = 100.0; max_health = 100.0; speed = 3.0; damage = 12.0
		"pup":
			health = 30.0; max_health = 30.0; speed = 2.0; damage = 4.0
		_:
			health = 60.0; max_health = 60.0; speed = 2.5; damage = 8.0


## ═══════════════════════════════════════════════════════════
##  COMBATE Y VIDA
## ═══════════════════════════════════════════════════════════

func take_damage(amount: float) -> void:
	health = maxf(health - amount, 0.0) # Bug #114 fix: clamp a 0
	if health <= 0.0:
		_combat.die()
	elif health / max_health < FLEE_THRESHOLD:
		_flee_to_den()

func _die() -> void: _combat.die()

func _on_death_tween_done() -> void:
	visible = false
	set_physics_process(false)
	set_process(false)
	collision_layer = 0
	# NOTA: NO hacer queue_free() — WolfManager._recycle_dead_wolves() recicla al pool

func _flee_to_den() -> void:
	_target = null
	_target_pos = den_pos
	state = WolfState.FLEEING
	_bite_retreat_timer = 0.0
	_attack_lunge = false
	_notify_alpha_fleeing()


## ═══════════════════════════════════════════════════════════
##  AGRESIVIDAD Y ROAMING INTELIGENTE
## ═══════════════════════════════════════════════════════════

func _get_aggression() -> float:
	var base: float = 0.45
	var gm = _gm
	if not gm: return base
	if gm.is_night(): base += 0.25
	if gm.season == 3: base += 0.3
	elif gm.season == 2: base += 0.1
	if gm.season == 1: base -= 0.1
	return clampf(base, 0.2, 0.95)


func _update_village_center() -> void:
	"""Calcular centro aproximado de la aldea (promedio de edificios)."""
	if not _bm: return
	if not _bm.has_method("get") and not ("placed_buildings" in _bm): return
	var buildings: Array = _bm.placed_buildings if "placed_buildings" in _bm else []
	if buildings.is_empty(): return
	
	var sum := Vector3.ZERO
	var count: int = 0
	for b in buildings:
		if not b is Dictionary: continue
		if b.get("active", false):
			var pos = b.get("position", Vector3.ZERO)
			if pos is Vector3:
				sum += pos
				count += 1
	
	if count > 0:
		_village_center = sum / float(count)
		_has_village_center = true


func _start_roaming() -> void:
	# Cada 5 roams, actualizar centro de aldea
	if randi() % 5 == 0:
		_update_village_center()
	
	var found_valid: bool = false
	
	for _attempt in range(10):
		var angle: float = randf() * TAU
		var dist: float
		
		if _has_village_center and randf() < 0.6:
			# 60% chance: patrullar el BORDE de la aldea (zona de caza realista)
			var to_village: Vector3 = _village_center - den_pos
			var village_dist: float = to_village.length()
			
			if village_dist > 5.0:
				# Punto entre la guarida y la aldea, en el perímetro exterior
				var patrol_dist: float = minf(village_dist * 0.7, ROAM_RADIUS)
				var patrol_dir: Vector3 = to_village.normalized()
				# Agregar variación angular para no ir siempre en línea recta
				var angle_offset: float = randf_range(-0.8, 0.8)
				patrol_dir = Vector3(
					patrol_dir.x * cos(angle_offset) - patrol_dir.z * sin(angle_offset),
					0,
					patrol_dir.x * sin(angle_offset) + patrol_dir.z * cos(angle_offset)
				)
				_target_pos = den_pos + patrol_dir * patrol_dist
			else:
				dist = randf_range(5.0, ROAM_RADIUS)
				_target_pos = den_pos + Vector3(cos(angle), 0, sin(angle)) * dist
		else:
			# 40% chance: exploración aleatoria tradicional
			dist = randf_range(5.0, ROAM_RADIUS)
			_target_pos = den_pos + Vector3(cos(angle), 0, sin(angle)) * dist
		
		# Validar que no sea agua NI montaña
		if _world:
			if _world.has_method("is_water_at") and _world.is_water_at(_target_pos.x, _target_pos.z):
				continue
			_target_pos.y = _world.get_height(_target_pos.x, _target_pos.z)
			if not is_finite(_target_pos.y):
				continue
			# Evitar montañas/colinas altas
			if "hill_height" in _world and _target_pos.y > _world.hill_height * 0.65:
				continue
		found_valid = true
		break
	
	if not found_valid:
		_target_pos = den_pos
	
	state = WolfState.ROAMING
	_roam_timer = randf_range(5.0, 12.0)


## ═══════════════════════════════════════════════════════════
##  MOVIMIENTO
## ═══════════════════════════════════════════════════════════

func _move_toward(_delta: float, spd: float) -> void:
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
	if _target == null or not is_instance_valid(_target): return false
	if not _target.is_alive: return false
	if _target is Villager3D:
		# Escondido o retirándose → no atacar
		if _target.state in [_target.State.HIDING, _target.State.MILITIA_RETREATING]:
			return false
		# Durmiendo EN CASA → seguro. Durmiendo en camp (al aire libre) → presa válida
		if _target.state == _target.State.SLEEPING:
			var ht: String = _target.home_ref.get("type", "")
			if ht in ["hut", "house", "stone_house"]:
				return false  # Dentro de casa, no atacar
	return true
