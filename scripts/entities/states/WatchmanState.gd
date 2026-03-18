class_name WatchmanState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  WatchmanState — Vigía en torre de vigilancia
##  CLIMBING → GUARDING (escanea amenazas, dispara flechas con arco)
##  El vigía sube a la torre y permanece allí escaneando.
##  Amplía el rango de detección del AlarmSystem.
##  Dispara flechas reales con trayectoria parabólica.
## ═══════════════════════════════════════════════════════════

enum Phase { CLIMBING, GUARDING }
var phase: Phase = Phase.CLIMBING
var _scan_timer: float = 0.0
var _attack_timer: float = 0.0
var _climb_timer: float = 0.0  # timer separado para climbing
var _alert_icon: Label3D = null  # icono de alerta visual sobre la torre
var _cached_enemy = null  # enemigo cacheado del último scan
var _tower_top_y: float = 4.0  # Altura de la torre
var _original_y: float = 0.0

const ARROW_SCRIPT = preload("res://scripts/combat/ArrowProjectile.gd")

const SCAN_INTERVAL: float = 2.0     # Cada 2s escanea amenazas
const DETECTION_RANGE: float = 25.0   # Radio de detección de la torre
const ATTACK_RANGE: float = 20.0      # Radio de ataque (arco)
const ATTACK_COOLDOWN: float = 3.0    # Cooldown entre disparos
const ARROW_DAMAGE: float = 15.0      # Daño base de flecha
const CLIMB_DURATION: float = 2.0     # Tiempo para subir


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
	
	# C-05: Calcular _original_y desde el TERRENO, no desde la posición actual
	# (al cargar partida el vigía puede ya estar elevado)
	if villager._world and villager._world.has_method("get_height"):
		_original_y = villager._world.get_height(
			villager.global_position.x, villager.global_position.z)
	else:
		_original_y = villager.global_position.y
	
	# Verificar que tiene workplace válido (torre)
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		villager.state_timer = 0.1  # Forzar transición a Idle en próximo frame
		return
	
	# Bajar al suelo primero antes de caminar (evitar flotar al re-entrar)
	villager.global_position.y = _original_y
	
	# Caminar hacia la torre primero
	villager._target_pos = villager.workplace_ref.position
	phase = Phase.CLIMBING
	villager.state = villager.State.WATCHMAN_CLIMBING
	
	if OS.is_debug_build():
		print("[🗼 %s] Enter: caminando a torre" % villager.villager_name)


func exit() -> void:
	# H-12 FIX: Restaurar colisiones al bajar
	_set_collision_enabled(true)
	# C-04: Restaurar posición Y usando terreno real (no valor cacheado que puede ser incorrecto)
	if villager._world and villager._world.has_method("get_height"):
		villager.global_position.y = villager._world.get_height(
			villager.global_position.x, villager.global_position.z)
	else:
		villager.global_position.y = _original_y
	# Mover al pie de la torre para no quedar flotando ni dentro de la torre
	if villager.workplace_ref != null and is_instance_valid(villager.workplace_ref):
		villager.global_position.x = villager.workplace_ref.position.x + 1.5
		villager.global_position.z = villager.workplace_ref.position.z + 1.5
	# Quitar arco visual
	if villager._visual:
		villager._visual.detach_bow()
	# Limpiar icono de alerta
	_remove_alert_icon()
	if OS.is_debug_build():
		print("[🗼 %s] Exit: baja de la torre" % villager.villager_name)


func physics_update(delta: float) -> VillagerState:
	# Validar torre
	if (villager.workplace_ref == null) or not villager.workplace_ref.active:
		villager.job = "idle"
		villager.workplace_ref = null
		if OS.is_debug_build():
			print("[🗼 %s] Torre destruida → Idle" % villager.villager_name)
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
	
	# Usar distancia más generosa para llegar a la torre
	# (la base de la torre puede tener colisión que bloquea)
	var flat_dist: float = Vector2(
		villager.global_position.x - villager._target_pos.x,
		villager.global_position.z - villager._target_pos.z
	).length()
	
	# Timeout: si lleva >15s caminando y está relativamente cerca, forzar subida
	_climb_timer += delta  # Timer separado de _scan_timer
	var close_enough: bool = flat_dist < 3.0  # Más generoso que ARRIVAL_DIST
	var timed_out: bool = _climb_timer > 15.0 and flat_dist < 8.0
	
	if villager._arrived() or close_enough or timed_out:
		# "Subir" a la torre — posición Y ABSOLUTA desde el terreno
		# C-05 FIX: usar terreno + torre, NO sumar a Y actual (evita acumular)
		var base_y: float = _original_y
		if villager._world and villager._world.has_method("get_height"):
			base_y = villager._world.get_height(
				villager._target_pos.x, villager._target_pos.z)
		_original_y = base_y
		# Posicionar en el centro de la torre
		villager.global_position.x = villager._target_pos.x
		villager.global_position.z = villager._target_pos.z
		villager.global_position.y = base_y + _tower_top_y
		villager.velocity = Vector3.ZERO
		# H-12 FIX: Desactivar colisiones para que physics no empuje al vigía
		_set_collision_enabled(false)
		
		phase = Phase.GUARDING
		villager.state = villager.State.WATCHMAN_GUARDING
		_scan_timer = 0.0
		_attack_timer = ATTACK_COOLDOWN * 0.5  # Medio cooldown al subir
		
		# Equipar arco
		villager.weapon = "bow"
		if villager._visual:
			villager._visual.attach_bow()
		
		if OS.is_debug_build():
			print("[🗼 %s] En la torre — vigilando (rango: %.0f)%s" % [
				villager.villager_name, DETECTION_RANGE,
				" (forzado por timeout)" if timed_out else ""])
		
		var gm = villager._gm
		if gm:
			gm.game_notification.emit(
				"🗼 %s está vigilando desde la torre" % villager.villager_name, "info")
	
	return null


func _phase_guarding(delta: float) -> VillagerState:
	"""Escanea amenazas y ataca enemigos en rango."""
	villager.velocity = Vector3.ZERO
	
	# Interrumpir guardia si hambre o sed son críticos (<20%)
	# El vigía baja a comer/beber y VillagerDecision lo re-enviará a la torre
	if villager.needs.hunger < 20.0 or villager.needs.thirst < 20.0:
		if OS.is_debug_build():
			print("[🗼 %s] Hambre/sed crítica (H:%.0f T:%.0f) → baja a comer" % [
				villager.villager_name, villager.needs.hunger, villager.needs.thirst])
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	# Si desactivaron guardia nocturna durante la noche → bajar a dormir
	if villager.is_bed_time() and not villager.workplace_ref.night_guard:
		if OS.is_debug_build():
			print("[🗼 %s] Guardia nocturna desactivada → baja a dormir" % villager.villager_name)
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	# Rotar lentamente para simular vigía mirando alrededor
	villager.rotation.y += delta * 0.15
	
	# Escaneo periódico de amenazas
	_scan_timer += delta
	if _scan_timer >= SCAN_INTERVAL:
		_scan_timer = 0.0
		_scan_for_threats()
	
	# Ataque periódico — busca enemigo más cercano y dispara (sin proyectil por ahora)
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
	
	# M-09: helper unificado para ambos tipos de amenaza
	var tracker = villager._tracker
	_cached_enemy = null
	var best_dist: float = ATTACK_RANGE
	var found_threat: bool = false
	
	# Escanear ambos grupos con la misma lógica
	for group_name in ["bandits", "wolves"]:
		var entities: Array = []
		if tracker:
			entities = tracker.get_nearby(tower_pos, DETECTION_RANGE, group_name)
		else:
			entities = villager.get_tree().get_nodes_in_group(group_name)
		
		for entity in entities:
			if not is_instance_valid(entity): continue
			if "is_alive" in entity and not entity.is_alive: continue
			if entity.global_position.y < -10.0: continue  # H-09: cayó del mapa
			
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
	
	# Notificación + icono (una vez por ciclo)
	if found_threat:
		if not villager.get_meta("threat_reported", false):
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
	# ya no hace scan propio — usa el resultado de _scan_for_threats
	if _cached_enemy and is_instance_valid(_cached_enemy):
		if "is_alive" in _cached_enemy and not _cached_enemy.is_alive:
			_cached_enemy = null
	return _cached_enemy


func _attack_target(target) -> void:
	"""Disparar una flecha real hacia el enemigo."""
	if not is_instance_valid(target): return
	
	# Rotar hacia el objetivo
	var tower_pos: Vector3 = villager.workplace_ref.position
	var dir: Vector2 = Vector2(
		target.global_position.x - tower_pos.x,
		target.global_position.z - tower_pos.z
	)
	villager.rotation.y = atan2(dir.x, dir.y)
	
	# Calcular daño
	var target_armor: String = target.get("armor") if "armor" in target else "none"
	var damage: float = CombatData.calculate_damage("bow", target_armor, randf() < 0.12)
	
	# Crear flecha real
	var arrow := Node3D.new()
	arrow.set_script(ARROW_SCRIPT)
	# Usar /root/Main con null check en vez de current_scene
	var main_node = villager.get_node_or_null("/root/Main")
	if not main_node:
		main_node = villager.get_tree().current_scene
	if main_node:
		main_node.add_child(arrow)
		arrow.launch(villager.global_position, target, damage)
	else:
		arrow.queue_free()
	
	if OS.is_debug_build():
		print("[🗼 %s] 🏹 Dispara flecha → %s (%.1f dmg)" % [
			villager.villager_name,
			str(target.get("villager_name")) if "villager_name" in target else "enemigo",
			damage])


# ═══ Alerta visual en torre ═══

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
	
	# C-01 FIX: Solo agregar al villager. exit() → _remove_alert_icon() se
	# encarga de limpiar. NO crear timer huérfano (imposible de cancelar).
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
