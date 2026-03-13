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
var _tower_top_y: float = 4.0  # Altura de la torre
var _original_y: float = 0.0

const ARROW_SCRIPT = preload("res://scripts/combat/ArrowProjectile.gd")

const SCAN_INTERVAL: float = 2.0     # Cada 2s escanea amenazas
const DETECTION_RANGE: float = 50.0   # Radio de detección de la torre
const ATTACK_RANGE: float = 35.0      # Radio de ataque (arco)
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


func enter() -> void:
	_scan_timer = 0.0
	_attack_timer = 0.0
	_original_y = villager.global_position.y
	
	# Verificar que tiene workplace válido (torre)
	if villager.workplace_ref.is_empty() or not villager.workplace_ref.get("active", false):
		villager.job = "idle"
		villager.workplace_ref = {}
		return
	
	# Caminar hacia la torre primero
	villager._target_pos = villager.workplace_ref["position"]
	phase = Phase.CLIMBING
	villager.state = villager.State.WATCHMAN_CLIMBING
	
	if OS.is_debug_build():
		print("[🗼 %s] Enter: caminando a torre" % villager.villager_name)


func exit() -> void:
	# Restaurar posición Y al bajar de la torre
	villager.global_position.y = _original_y
	# Quitar arco visual
	if villager._visual:
		villager._visual.detach_bow()
	if OS.is_debug_build():
		print("[🗼 %s] Exit: baja de la torre" % villager.villager_name)


func physics_update(delta: float) -> VillagerState:
	# Validar torre
	if villager.workplace_ref.is_empty() or not villager.workplace_ref.get("active", false):
		villager.job = "idle"
		villager.workplace_ref = {}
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
	
	if villager._arrived():
		# "Subir" a la torre — elevar la posición Y
		_original_y = villager.global_position.y
		villager.global_position.y += _tower_top_y
		villager.velocity = Vector3.ZERO
		
		phase = Phase.GUARDING
		villager.state = villager.State.WATCHMAN_GUARDING
		_scan_timer = 0.0
		_attack_timer = ATTACK_COOLDOWN * 0.5  # Medio cooldown al subir
		
		# Equipar arco
		villager.weapon = "bow"
		if villager._visual:
			villager._visual.attach_bow()
		
		if OS.is_debug_build():
			print("[🗼 %s] En la torre — vigilando (rango: %.0f)" % [
				villager.villager_name, DETECTION_RANGE])
		
		var gm = villager._gm
		if gm:
			gm.emit_signal("notification",
				"🗼 %s está vigilando desde la torre" % villager.villager_name, "info")
	
	return null


func _phase_guarding(delta: float) -> VillagerState:
	"""Escanea amenazas y ataca enemigos en rango."""
	villager.velocity = Vector3.ZERO
	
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
	"""Escanear amenazas y notificar al AlarmSystem si encuentra algo."""
	var tower_pos: Vector3 = villager.workplace_ref.get("position", villager.global_position)
	
	# Buscar bandidos en rango
	var bandits = villager.get_tree().get_nodes_in_group("bandits")
	for bandit in bandits:
		if not is_instance_valid(bandit): continue
		if "is_alive" in bandit and not bandit.is_alive: continue
		
		var dist: float = Vector2(tower_pos.x, tower_pos.z).distance_to(
			Vector2(bandit.global_position.x, bandit.global_position.z))
		
		if dist <= DETECTION_RANGE:
			# Notificar al AlarmSystem
			var alarm = villager.get_node_or_null("/root/Main/AlarmSystem")
			if alarm and alarm.has_method("report_threat"):
				alarm.report_threat(bandit.global_position)
			
			# Primera detección = alerta
			if not villager.get_meta("threat_reported", false):
				villager.set_meta("threat_reported", true)
				var gm = villager._gm
				if gm:
					gm.emit_signal("notification",
						"⚠️ %s avista enemigos desde la torre!" % villager.villager_name, "danger")
				# Reset después de 30s
				villager.get_tree().create_timer(30.0).timeout.connect(func():
					if is_instance_valid(villager):
						villager.set_meta("threat_reported", false)
				)
			return  # Una alerta por ciclo


func _find_nearest_enemy():
	"""Encontrar el enemigo más cercano dentro del rango de ataque."""
	var tower_pos: Vector3 = villager.workplace_ref.get("position", villager.global_position)
	var best_target = null
	var best_dist: float = ATTACK_RANGE
	
	# Bandidos
	var bandits = villager.get_tree().get_nodes_in_group("bandits")
	for bandit in bandits:
		if not is_instance_valid(bandit): continue
		if "is_alive" in bandit and not bandit.is_alive: continue
		
		var dist: float = Vector2(tower_pos.x, tower_pos.z).distance_to(
			Vector2(bandit.global_position.x, bandit.global_position.z))
		if dist < best_dist:
			best_dist = dist
			best_target = bandit
	
	# Lobos (opcional)
	var wolves = villager.get_tree().get_nodes_in_group("wolves")
	for wolf in wolves:
		if not is_instance_valid(wolf): continue
		if "is_alive" in wolf and not wolf.is_alive: continue
		
		var dist: float = Vector2(tower_pos.x, tower_pos.z).distance_to(
			Vector2(wolf.global_position.x, wolf.global_position.z))
		if dist < best_dist:
			best_dist = dist
			best_target = wolf
	
	return best_target


func _attack_target(target) -> void:
	"""Disparar una flecha real hacia el enemigo."""
	if not is_instance_valid(target): return
	
	# Rotar hacia el objetivo
	var tower_pos: Vector3 = villager.workplace_ref.get("position", villager.global_position)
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
	villager.get_tree().current_scene.add_child(arrow)
	arrow.launch(villager.global_position, target, damage)
	
	if OS.is_debug_build():
		print("[🗼 %s] 🏹 Dispara flecha → %s (%.1f dmg)" % [
			villager.villager_name,
			str(target.get("villager_name")) if "villager_name" in target else "enemigo",
			damage])
