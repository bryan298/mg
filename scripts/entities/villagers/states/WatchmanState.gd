class_name WatchmanState
extends VillagerState

enum Phase { CLIMBING, GUARDING }
var phase: Phase = Phase.CLIMBING
var _scan_timer: float = 0.0
var _attack_timer: float = 0.0
var _climb_timer: float = 0.0
var _alert_icon: Label3D = null
var _cached_enemy = null
var _tower_top_y: float = 3.1
var _original_y: float = 0.0

const SCAN_INTERVAL: float = 2.0
const DETECTION_RANGE: float = 25.0
const ATTACK_RANGE: float = 20.0
const ATTACK_COOLDOWN: float = 3.0
const ARROW_DAMAGE: float = 15.0
const CLIMB_DURATION: float = 2.0

func _wlog(msg: String) -> void:
	if not villager or not villager.AI_DEBUG: return
	var phase_name: String = Phase.keys()[phase] if phase < Phase.size() else "?"
	villager._vlog("🗼 [watchman] %s | fase:%s" % [msg, phase_name])

func get_state_name() -> String:
	match phase:
		Phase.CLIMBING: return "WATCHMAN_CLIMBING"
		Phase.GUARDING: return "WATCHMAN_GUARDING"
	return "WATCHMAN"

func get_state_enum() -> int:
	match phase:
		Phase.CLIMBING: return villager.State.WATCHMAN_CLIMBING
		Phase.GUARDING: return villager.State.WATCHMAN_GUARDING
	return villager.State.WATCHMAN_CLIMBING
func is_long_duration() -> bool: return true

func enter() -> void:
	_scan_timer = 0.0
	_attack_timer = 0.0
	
	if villager._world and villager._world.has_method("get_height"):
		_original_y = villager._world.get_height(
			villager.global_position.x, villager.global_position.z)
	else:
		_original_y = villager.global_position.y
	
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		villager.state_timer = 0.1
		return
	
	villager.global_position.y = _original_y
	
	villager._target_pos = villager.workplace_ref.position
	# Forzar Y al suelo — la torre tiene position.Y elevada, NavAgent no puede navegar ahí
	if villager._world and villager._world.has_method("get_height"):
		villager._target_pos.y = villager._world.get_height(villager._target_pos.x, villager._target_pos.z)
	phase = Phase.CLIMBING
	villager.state = (villager.State.WATCHMAN_CLIMBING) as Villager3D.State
	
	_wlog("ENTER → CLIMBING")
	
func exit() -> void:
	villager.is_elevated = false  # Desactivar protección de terrain-snap
	_set_collision_enabled(true)
	if villager._world and villager._world.has_method("get_height"):
		villager.global_position.y = villager._world.get_height(
			villager.global_position.x, villager.global_position.z)
	else:
		villager.global_position.y = _original_y
	# Bajar de la torre: solo si llegó a subir (antes lo teletransportaba a la torre
	# aunque hubiera salido a mitad de camino).
	if phase == Phase.GUARDING and villager.workplace_ref != null and is_instance_valid(villager.workplace_ref):
		villager.global_position.x = villager.workplace_ref.position.x + 1.5
		villager.global_position.z = villager.workplace_ref.position.z + 1.5
	if villager._visual:
		villager._visual.detach_bow()
	_remove_alert_icon()
	_wlog("EXIT")
func physics_update(delta: float) -> VillagerState:
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		return IdleState.new(villager)
	
	match phase:
		Phase.CLIMBING:
			return _phase_climbing(delta)
		Phase.GUARDING:
			return _phase_guarding(delta)
	
	return null

func _phase_climbing(delta: float) -> VillagerState:
	"""Camina a la torre y 'sube'."""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	
	var flat_dist: float = Vector2(
		villager.global_position.x - villager._target_pos.x,
		villager.global_position.z - villager._target_pos.z
	).length()
	
	_climb_timer += delta
	var close_enough: bool = flat_dist < 3.0
	var timed_out: bool = _climb_timer > 15.0 and flat_dist < 8.0
	# Trabado lejos de la torre (antes subía para siempre): se rinde y vuelve a decidir.
	if _climb_timer > 45.0 and flat_dist >= 8.0:
		_wlog("no llega a la torre: se rinde")
		return IdleState.new(villager)
	
	if villager._arrived() or close_enough or timed_out:
		var base_y: float = _original_y
		if villager._world and villager._world.has_method("get_height"):
			base_y = villager._world.get_height(
				villager._target_pos.x, villager._target_pos.z)
		_original_y = base_y
		villager.global_position.x = villager._target_pos.x
		villager.global_position.z = villager._target_pos.z
		villager.global_position.y = base_y + _tower_top_y
		villager.velocity = Vector3.ZERO
		villager.is_elevated = true  # Activar protección de terrain-snap
		_set_collision_enabled(false)
		
		phase = Phase.GUARDING
		villager.state = (villager.State.WATCHMAN_GUARDING) as Villager3D.State

		_scan_timer = 0.0
		_attack_timer = ATTACK_COOLDOWN * 0.5
		
		villager.weapon = "bow"
		if villager._visual:
			villager._visual.attach_bow()
		
		var gm = villager._gm
		if gm:
			gm.game_notification.emit(
				"🗼 %s está vigilando desde la torre" % villager.villager_name, "info")
		
		_wlog("Llegó a la cima o timeout → GUARDING")
	
	return null

func _phase_guarding(delta: float) -> VillagerState:
	"""Escanea amenazas y ataca enemigos en rango."""
	villager.velocity = Vector3.ZERO
	
	if villager.needs.hunger < Villager3D.HUNGER_CRITICAL or villager.needs.thirst < Villager3D.THIRST_CRITICAL:
		_wlog("GUARDING → IDLE (necesidad crítica)")
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	if villager.is_bed_time() and not villager.workplace_ref.night_guard:
		_wlog("GUARDING → IDLE (hora de dormir)")
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	villager.rotation.y += delta * 0.15
	
	_scan_timer += delta
	if _scan_timer >= SCAN_INTERVAL:
		_scan_timer = 0.0
		_scan_for_threats()
	
	_attack_timer += delta
	if _attack_timer >= ATTACK_COOLDOWN:
		var target = _find_nearest_enemy()
		if target:
			_attack_timer = 0.0
			_attack_target(target)
	
	return null

func _scan_for_threats() -> void:
	"""Escanear amenazas, notificar AlarmSystem Y cachear enemigo más cercano."""
	var tower_pos: Vector3 = villager.workplace_ref.position
	
	var tracker = villager._tracker
	_cached_enemy = null
	var best_dist: float = ATTACK_RANGE
	var found_threat: bool = false
	
	for group_name in ["bandits", "wolves"]:
		var entities: Array = []
		if tracker:
			entities = tracker.get_nearby(tower_pos, DETECTION_RANGE, group_name)
		else:
			entities = villager.get_tree().get_nodes_in_group(group_name)
		
		for entity in entities:
			if not is_instance_valid(entity): continue
			if "is_alive" in entity and not entity.is_alive: continue
			if entity.global_position.y < -10.0: continue
			
			var dist: float = Vector2(tower_pos.x, tower_pos.z).distance_to(
				Vector2(entity.global_position.x, entity.global_position.z))
			
			if dist <= DETECTION_RANGE and not found_threat:
				found_threat = true
				var alarm = get_alarm()
				if alarm and alarm.has_method("report_threat"):
					alarm.report_threat(entity.global_position)
			
			if dist < best_dist:
				best_dist = dist
				_cached_enemy = entity
	
	if found_threat:
		if not villager.get_meta("threat_reported", false):
			_wlog("⚠️ Detectó amenazas (el más cercano a %.1fm)" % best_dist)
			villager.set_meta("threat_reported", true)
			villager.set_meta("threat_report_time", Time.get_ticks_msec() / 1000.0)
			var gm = villager._gm
			if gm:
				gm.game_notification.emit(
					"⚠️ %s avista enemigos desde la torre!" % villager.villager_name, "danger")
			_create_alert_icon()
		else:
			var report_time: float = villager.get_meta("threat_report_time", 0.0)
			var now: float = Time.get_ticks_msec() / 1000.0
			if now - report_time > 30.0:
				villager.set_meta("threat_reported", false)

func _find_nearest_enemy():
	"""Retorna el enemigo cacheado del último scan."""
	if _cached_enemy and is_instance_valid(_cached_enemy):
		if "is_alive" in _cached_enemy and not _cached_enemy.is_alive:
			_cached_enemy = null
	return _cached_enemy

func _attack_target(target) -> void:
	"""Disparar una flecha real hacia el enemigo usando el sistema compartido."""
	if not is_instance_valid(target): return
	
	var tower_pos: Vector3 = villager.workplace_ref.position
	var dir: Vector2 = Vector2(
		target.global_position.x - tower_pos.x,
		target.global_position.z - tower_pos.z
	)
	villager.rotation.y = atan2(dir.x, dir.y)
	
	var target_armor: String = target.get("armor") if "armor" in target else "none"
	var damage: float = CombatData.calculate_damage("bow", target_armor, randf() < 0.12)
	
	_wlog("🏹 Atacando objetivo (daño calc: %d)" % damage)
	
	# Reproducir animación shot_arrow antes de disparar
	if villager._visual:
		villager._visual.play_shot_arrow(func(): ArrowShooter.shoot(villager, target, damage, villager))
	else:
		ArrowShooter.shoot(villager, target, damage, villager)
	
func _create_alert_icon() -> void:
	"""Crear icono de alerta ⚠️ sobre la torre cuando detecta enemigos."""
	if _alert_icon and is_instance_valid(_alert_icon): return
	
	_alert_icon = Label3D.new()
	_alert_icon.name = "AlertIcon"
	_alert_icon.text = "⚠️"
	_alert_icon.font_size = 64
	_alert_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert_icon.no_depth_test = true
	_alert_icon.position = Vector3(0, _tower_top_y + 2.0, 0)
	_alert_icon.modulate = Color(1.0, 0.8, 0.0, 1.0)
	
	villager.add_child(_alert_icon)

func _remove_alert_icon() -> void:
	"""Quitar icono de alerta."""
	if _alert_icon and is_instance_valid(_alert_icon):
		_alert_icon.queue_free()
	_alert_icon = null

func _set_collision_enabled(enabled: bool) -> void:
	"""Activar/desactivar collision shape del CharacterBody3D."""
	for child in villager.get_children():
		if child is CollisionShape3D:
			child.disabled = not enabled
			break
