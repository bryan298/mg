extends Node
## ═══════════════════════════════════════════════════════════
##  BanditManager3D.gd — Oleadas progresivas de bandidos
##  Fase 2, Paso 5: Basado en patrón de WolfManager3D
## ═══════════════════════════════════════════════════════════

const BANDIT_SCRIPT = preload("res://scripts/enemies/Bandit3D.gd")

var active_bandits: Array[CharacterBody3D] = []
var _world: Node3D = null
var _gm: Node = null
var _bm: Node = null
var _alarm: Node = null

# ── Oleadas ──────────────────────────────────────────────────
var wave_count: int = 0        # Oleadas completadas
var _wave_timer: float = 0.0   # Timer hasta próxima oleada
var _warning_sent: bool = false
var _day_count: int = 0        # Días jugados (se sincroniza con DayNight)
var _cleanup_timer: float = 0.0  # Throttle limpieza de muertos
var _wave_in_progress: bool = false  # Hay oleada activa?
var _wave_bandits_spawned: int = 0   # Cuántos se spawnearon en esta oleada
var _last_spawn_edge: Vector3 = Vector3.ZERO  # Borde de spawn de la oleada actual

# ── Configuración progresiva ──────────────────────────────────
const GRACE_PERIOD_DAYS: int = 5       # Días sin bandidos al inicio
const WARNING_TIME: float = 30.0        # Aviso 30s antes de la oleada
const MAP_EDGE_MARGIN: float = 15.0     # Distancia del borde del mapa

# Intervalos entre oleadas (en días de juego)
# Un día de juego = ~120 segundos reales a speed 1x
const DAY_LENGTH_SECONDS: float = 120.0

# Configuración por fase del juego
const WAVE_CONFIG: Array = [
	# {min_day, max_day, bandits_min, bandits_max, interval_days, weapons}
	{"min_day": 6,  "max_day": 15, "min": 1, "max": 2, "interval": 4, "weapons": ["club"]},
	{"min_day": 16, "max_day": 30, "min": 2, "max": 4, "interval": 3, "weapons": ["club", "spear"]},
	{"min_day": 31, "max_day": 50, "min": 3, "max": 6, "interval": 2, "weapons": ["club", "spear", "sword"]},
	{"min_day": 51, "max_day": 999, "min": 5, "max": 8, "interval": 2, "weapons": ["spear", "sword", "bow"]},
]


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.inject(self, {"_world": "world_generator", "_gm": "game_manager", "_bm": "building_manager"})
	else:
		_world = get_tree().get_first_node_in_group("world")
		if not _world: _world = get_node_or_null("/root/Main/WorldGenerator")
		_gm = get_node_or_null("/root/GameManager3D")
		_bm = get_node_or_null("/root/Main/BuildingManager")
	_alarm = get_node_or_null("/root/Main/AlarmSystem")
	
	# Conectar al ciclo día/noche
	if _gm and _gm.has_signal("day_changed"):
		_gm.connect("day_changed", _on_day_changed)
	
	# Primer oleada después del periodo de gracia
	_wave_timer = GRACE_PERIOD_DAYS * DAY_LENGTH_SECONDS


func _process(delta: float) -> void:
	if _gm and _gm.game_speed <= 0.0: return
	
	_wave_timer -= delta
	
	# Aviso previo
	if _wave_timer <= WARNING_TIME and not _warning_sent and _wave_timer > 0.0:
		_warning_sent = true
		if _gm and _day_count >= GRACE_PERIOD_DAYS:
			_gm.game_notification.emit("🏴 ¡Exploradores reportan bandidos acercándose!", "danger")
			if OS.is_debug_build():
				print("[Bandidos] ⚠️ Oleada en %.0fs" % _wave_timer)
	
	# Hora de la oleada
	if _wave_timer <= 0.0:
		if _day_count >= GRACE_PERIOD_DAYS:
			_spawn_wave()
		_schedule_next_wave()
	
	# Limpiar bandidos muertos/escapados (throttled cada 2s)
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 2.0
		_cleanup_dead()
		# Verificar si se completó la oleada
		if _wave_in_progress and active_bandits.is_empty():
			_wave_completed()


func _on_day_changed(day: int) -> void:
	_day_count = day


## ═══════════════════════════════════════════════════════════
##  OLEADAS
## ═══════════════════════════════════════════════════════════

func _get_current_config() -> Dictionary:
	"""Obtener configuración de oleada según día actual."""
	for config in WAVE_CONFIG:
		if _day_count >= config["min_day"] and _day_count <= config["max_day"]:
			return config
	return WAVE_CONFIG[0]


func _spawn_wave() -> void:
	"""Generar una oleada de bandidos."""
	var config: Dictionary = _get_current_config()
	var count: int = randi_range(config["min"], config["max"])
	var weapons: Array = config["weapons"]
	
	# Elegir punto de spawn en el borde del mapa
	var spawn_pos: Vector3 = _get_spawn_position()
	if spawn_pos == Vector3.ZERO: return
	
	wave_count += 1
	_wave_in_progress = true
	_wave_bandits_spawned = count
	_last_spawn_edge = spawn_pos
	
	# Determinar dirección cardinal para la notificación
	var dir_name: String = _get_direction_name(spawn_pos)
	
	for i in range(count):
		var bandit := CharacterBody3D.new()
		bandit.set_script(BANDIT_SCRIPT)
		
		# Asignar arma aleatoria del pool de la oleada
		bandit.set("weapon", weapons[randi() % weapons.size()])
		bandit.set("spawn_edge", spawn_pos)
		
		# Stats escalados por oleada
		var health_bonus: float = wave_count * 5.0
		bandit.set("health", 50.0 + health_bonus)
		bandit.set("max_health", 50.0 + health_bonus)
		
		# Armadura en oleadas tardías (evaluar chainmail primero)
		if _day_count > 50 and randf() < 0.2:
			bandit.set("armor", "chainmail")
		elif _day_count > 30 and randf() < 0.3:
			bandit.set("armor", "leather")
		
		# Variación de velocidad (±15%) para que no caminen en fila perfecta
		bandit.set("speed", randf_range(1.5, 2.1))
		
		# Posición: spread alrededor del punto de spawn
		var offset: Vector3 = Vector3(
			randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0)
		)
		var pos: Vector3 = spawn_pos + offset
		if _world:
			pos.y = _world.get_height(pos.x, pos.z)
		
		add_child(bandit)
		bandit.global_position = pos
		active_bandits.append(bandit)
	
	if _gm:
		var danger_level: String = "info"
		if count >= 4: danger_level = "danger"
		elif count >= 2: danger_level = "warning"
		_gm.game_notification.emit(
			"⚔️🏴 ¡OLEADA %d! %d bandido(s) desde el %s" % [wave_count, count, dir_name],
			danger_level)
	
	# Auto-alarma: activar alarma automáticamente si hay cuartel
	if _alarm and not _alarm.is_alarm_active:
		_alarm.report_threat(spawn_pos)
	
	if OS.is_debug_build():
		print("[Bandidos] ⚔️ Oleada %d: %d bandidos desde %s" % [wave_count, count, dir_name])


func _schedule_next_wave() -> void:
	"""Programar la siguiente oleada."""
	var config: Dictionary = _get_current_config()
	var interval_days: int = config.get("interval", 3)
	_wave_timer = interval_days * DAY_LENGTH_SECONDS
	_warning_sent = false


func _get_spawn_position() -> Vector3:
	"""Obtener posición en el borde del mapa."""
	if not _world: return Vector3.ZERO
	
	var camp: Vector3 = Vector3(100, 0, 100)
	if _bm:
		camp = _bm.get_camp_pos()
	
	var map_size: float = 350.0  # Fallback: world_size=175 * 2
	if _world and "world_size" in _world:
		map_size = _world.world_size * 2.0
	
	# Elegir borde aleatorio
	for _attempt in range(20):
		var side: int = randi() % 4
		var pos := Vector3.ZERO
		
		match side:
			0: pos = Vector3(randf_range(0, map_size), 0, MAP_EDGE_MARGIN)          # Norte
			1: pos = Vector3(randf_range(0, map_size), 0, map_size - MAP_EDGE_MARGIN) # Sur
			2: pos = Vector3(MAP_EDGE_MARGIN, 0, randf_range(0, map_size))           # Oeste
			3: pos = Vector3(map_size - MAP_EDGE_MARGIN, 0, randf_range(0, map_size)) # Este
		
		# Verificar que no sea agua
		if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
			continue
		
		pos.y = _world.get_height(pos.x, pos.z)
		if is_finite(pos.y):
			return pos
	
	# Fallback
	return Vector3(MAP_EDGE_MARGIN, 0, camp.z)


## ═══════════════════════════════════════════════════════════
##  LIMPIEZA Y RECOMPENSAS
## ═══════════════════════════════════════════════════════════

func _cleanup_dead() -> void:
	"""Limpiar bandidos muertos/inválidos."""
	var keep: Array[CharacterBody3D] = []
	for b in active_bandits:
		if not is_instance_valid(b):
			continue  # Nodo inválido, descartar
		if b.is_alive:
			keep.append(b)
		elif not b.visible:
			b.queue_free()
		else:
			# Aún tiene animación visible, mantener en lista
			keep.append(b)
	active_bandits = keep


func _wave_completed() -> void:
	"""Todos los bandidos de la oleada fueron eliminados → recompensa."""
	_wave_in_progress = false
	if not _gm: return
	
	# Recompensa escalada por oleada
	var base_reward: int = 3
	var wood_reward: int = base_reward + wave_count
	var stone_reward: int = base_reward + int(wave_count * 0.5)
	var food_reward: int = base_reward + int(wave_count * 0.3)
	
	_gm.add_resource("wood", wood_reward)
	_gm.add_resource("stone", stone_reward)
	# Comida via FoodManager si existe
	var fm = get_node_or_null("/root/FoodManager")
	if fm and fm.has_method("add_food_to_village"):
		fm.add_food_to_village("cooked_meat", food_reward)
	else:
		_gm.add_resource("food", food_reward)
	
	_gm.game_notification.emit(
		"🏆 ¡Oleada %d repelida! Recompensa: 🪵%d 🪨%d 🍖%d" % [
			wave_count, wood_reward, stone_reward, food_reward],
		"success")
	
	if OS.is_debug_build():
		print("[Bandidos] 🏆 Oleada %d completada — recompensa otorgada"% wave_count)


func _get_direction_name(pos: Vector3) -> String:
	"""Nombre cardinal del punto de spawn."""
	var map_center: float = 175.0
	if _world and "world_size" in _world:
		map_center = _world.world_size
	var dx: float = pos.x - map_center
	var dz: float = pos.z - map_center
	if absf(dz) > absf(dx):
		return "Norte 🧭" if dz < 0 else "Sur 🧭"
	else:
		return "Oeste 🧭" if dx < 0 else "Este 🧭"


func get_bandit_count() -> int:
	return active_bandits.size()


## ═══════════════════════════════════════════════════════════
##  SERIALIZACIÓN
## ═══════════════════════════════════════════════════════════

func serialize() -> Dictionary:
	var bandits_data: Array = []
	for b in active_bandits:
		if is_instance_valid(b) and b.is_alive:
			bandits_data.append({
				"px": b.global_position.x,
				"py": b.global_position.y,
				"pz": b.global_position.z,
				"health": b.health,
				"max_health": b.max_health,
				"weapon": b.weapon,
				"armor": b.armor,
				"state": b.state,
				"spawn_x": b.spawn_edge.x,
				"spawn_z": b.spawn_edge.z,
			})
	return {
		"wave_count": wave_count,
		"wave_timer": _wave_timer,
		"day_count": _day_count,
		"bandits": bandits_data,
	}


func deserialize(data: Dictionary) -> void:
	# Limpiar existentes
	for b in active_bandits:
		if is_instance_valid(b):
			b.queue_free()
	active_bandits.clear()
	
	wave_count = data.get("wave_count", 0)
	_wave_timer = data.get("wave_timer", GRACE_PERIOD_DAYS * DAY_LENGTH_SECONDS)
	_day_count = data.get("day_count", 0)
	_warning_sent = false
	
	# Restaurar bandidos vivos
	var bandits_data: Array = data.get("bandits", [])
	for bd in bandits_data:
		var bandit := CharacterBody3D.new()
		bandit.set_script(BANDIT_SCRIPT)
		bandit.set("weapon", bd.get("weapon", "club"))
		bandit.set("armor", bd.get("armor", "none"))
		bandit.set("spawn_edge", Vector3(
			bd.get("spawn_x", 0), 0, bd.get("spawn_z", 0)
		))
		bandit.set("health", bd.get("health", 50.0))
		bandit.set("max_health", bd.get("max_health", bd.get("health", 50.0)))
		bandit.set("state", bd.get("state", 0))
		
		add_child(bandit)
		bandit.global_position = Vector3(
			bd.get("px", 0), bd.get("py", 0), bd.get("pz", 0)
		)
		active_bandits.append(bandit)
	
	if OS.is_debug_build():
		print("[Bandidos] 🔄 Restauradas %d oleadas, %d bandidos activos" % [
			wave_count, active_bandits.size()])
