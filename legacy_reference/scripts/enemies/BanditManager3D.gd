extends Node

const BANDIT_SCRIPT = preload("res://scripts/enemies/Bandit3D.gd")

var active_bandits: Array[CharacterBody3D] = []
var _world: Node3D = null
var _gm: Node = null
var _bm: Node = null
var _alarm: Node = null

var wave_count: int = 0
var _wave_timer: float = 0.0
var _warning_sent: bool = false
var _day_count: int = 0
var _cleanup_timer: float = 0.0
var _wave_in_progress: bool = false
var _wave_bandits_spawned: int = 0
var _last_spawn_edge: Vector3 = Vector3.ZERO
var _last_spawn_cay_name: String = "el mar"

const GRACE_PERIOD_DAYS: int = 5
const WARNING_TIME: float = 30.0
const MAP_EDGE_MARGIN: float = 15.0
## Un día real dura 14 h × 20 s + 10 h × 9 s = 370 s (GameManager3D). Con 120 s
## las oleadas llegaban ~3 veces más seguido de lo diseñado.
const DAY_LENGTH_SECONDS: float = 14.0 * 20.0 + 10.0 * 9.0
const CAY_COOLDOWN_DAYS: int = 5        ## Días de pausa tras destruir un campamento

## Estado de cada cayo: id → {"active": bool, "cooldown_days": int}
var _cay_states: Dictionary = {}

const WAVE_CONFIG: Array = [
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
	
	if _gm and _gm.has_signal("day_changed"):
		_gm.connect("day_changed", _on_day_changed)
	
	_wave_timer = GRACE_PERIOD_DAYS * DAY_LENGTH_SECONDS

func _process(delta: float) -> void:
	if _gm and _gm.game_speed <= 0.0: return
	
	_wave_timer -= delta
	
	if _wave_timer <= WARNING_TIME and not _warning_sent and _wave_timer > 0.0:
		_warning_sent = true
		if _gm and _day_count >= GRACE_PERIOD_DAYS:
			_gm.game_notification.emit("🏴 ¡Exploradores reportan bandidos acercándose!", "danger")
	# Los Saqueadores salen de la Bruma de noche (biblia, pilar 6): una oleada que
	# vence de día espera a que oscurezca.
	if _wave_timer <= 0.0 and (_gm == null or _gm.is_night() or _day_count < GRACE_PERIOD_DAYS):
		if _day_count >= GRACE_PERIOD_DAYS:
			_spawn_wave()
		_schedule_next_wave()
	
	_cleanup_timer -= delta
	if _cleanup_timer <= 0.0:
		_cleanup_timer = 2.0
		_cleanup_dead()
		if _wave_in_progress and active_bandits.is_empty():
			_wave_completed()

func _on_day_changed(day: int) -> void:
	_day_count = day
	# Reducir cooldown de cayos destruidos
	for cay_id in _cay_states.keys():
		var cs: Dictionary = _cay_states[cay_id]
		if not cs["active"] and cs["cooldown_days"] > 0:
			cs["cooldown_days"] -= 1
			if cs["cooldown_days"] <= 0:
				cs["active"] = true
				if _gm:
					_gm.game_notification.emit("☠️ Un nuevo campamento se ha establecido en el archipiélago.", "warning")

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
	
	var spawn_pos: Vector3 = _get_spawn_position()
	if spawn_pos == Vector3.ZERO: return
	
	wave_count += 1
	_wave_in_progress = true
	_wave_bandits_spawned = count
	_last_spawn_edge = spawn_pos
	
	var dir_name: String = _get_direction_name(spawn_pos)
	var target = plan_objective(spawn_pos, "saqueadores")
	
	for i in range(count):
		var bandit := CharacterBody3D.new()
		bandit.set_script(BANDIT_SCRIPT)
		
		bandit.set("weapon", weapons[randi() % weapons.size()])
		bandit.set("spawn_edge", spawn_pos)
		
		var health_bonus: float = wave_count * 5.0
		bandit.set("health", 50.0 + health_bonus)
		bandit.set("max_health", 50.0 + health_bonus)
		
		if _day_count > 50 and randf() < 0.2:
			bandit.set("armor", "chainmail")
		elif _day_count > 30 and randf() < 0.3:
			bandit.set("armor", "leather")
		
		bandit.set("speed", randf_range(1.5, 2.1))
		bandit.set("objective", target)
		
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
		var goal: String = (": vienen por %s" % RaidPlanner.name_of(target.type)) if target != null else ""
		_gm.game_notification.emit(
			"⚔️🏴 ¡OLEADA %d! %d saqueador(es) desde el %s%s" % [wave_count, count, _last_spawn_cay_name, goal],
			danger_level)
		Chronicle.write("ataque", "Desembarcaron %d saqueador%s desde el %s%s." % [count, "es" if count > 1 else "", _last_spawn_cay_name,
			(", y fueron por %s" % RaidPlanner.name_of(target.type)) if target != null else ""])
		print("[Bandidos] ⚔️ Oleada %d: %d bandidos desde '%s'" % [wave_count, count, _last_spawn_cay_name])
	
	if _alarm and not _alarm.is_alarm_active:
		_alarm.report_threat(spawn_pos)
	
## Desembarco de una facción (BoatManager, incursión de IslandAI): los asaltantes
## bajan en la playa y atacan como una oleada. Más duros que los bandidos de los
## cayos: vienen armados por una isla entera.
func spawn_landing_party(beach: Vector3, count: int, faction: String) -> void:
	if beach == Vector3.ZERO: return
	var weapons: Array = ["sword", "spear", "club"]
	var target = plan_objective(beach, "isla")
	for i in range(count):
		var bandit := CharacterBody3D.new()
		bandit.set_script(BANDIT_SCRIPT)
		bandit.set("weapon", weapons[randi() % weapons.size()])
		bandit.set("spawn_edge", beach)
		bandit.set("health", 70.0 + _day_count * 1.5)
		bandit.set("max_health", 70.0 + _day_count * 1.5)
		if randf() < 0.35:
			bandit.set("armor", "leather")
		bandit.set("speed", randf_range(1.6, 2.1))
		bandit.set("objective", target)
		var pos: Vector3 = beach + Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
		if _world:
			pos.y = _world.get_height(pos.x, pos.z)
		add_child(bandit)
		bandit.global_position = pos
		active_bandits.append(bandit)
	_wave_in_progress = true
	if _gm:
		var goal: String = (": vienen por %s" % RaidPlanner.name_of(target.type)) if target != null else ""
		_gm.game_notification.emit("⚔️🏴 ¡Desembarco! %d asaltantes de %s en la playa%s." % [count, faction, goal], "danger")
		Chronicle.write("ataque", "Desembarcaron %d asaltantes de %s%s." % [count, faction,
			(", y fueron por %s" % RaidPlanner.name_of(target.type)) if target != null else ""])
	if _alarm and not _alarm.is_alarm_active:
		_alarm.report_threat(beach)

## El objetivo de una incursión que desembarca en `origin` (RaidPlanner). null si
## no hay nada que valga la pena (entonces cada uno busca lo suyo, como antes).
func plan_objective(origin: Vector3, kind: String):
	if _bm == null: return null
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	var cands: Array = []
	for b in _bm.placed_buildings:
		if not b.active or not b.type in RaidPlanner.TARGET_TYPES: continue
		var lit: bool = b.type == "lighthouse" and ls != null and ls.has_method("is_lit_at") and ls.is_lit_at(b.position)
		cands.append({"type": b.type, "loot": RaidPlanner.loot_of(b.type, b.stored, lit), "pos": b.position, "ref": b})
	var best: Dictionary = RaidPlanner.pick(cands, origin, kind)
	return best.get("ref", null)

func _schedule_next_wave() -> void:
	"""Programar la siguiente oleada."""
	var config: Dictionary = _get_current_config()
	var interval_days: int = config.get("interval", 3)
	_wave_timer = interval_days * DAY_LENGTH_SECONDS
	_warning_sent = false

func _get_spawn_position() -> Vector3:
	"""Elige el cayo más agresivo disponible como punto de spawn.
	   Fallback: borde del mapa (compatibilidad con mapas sin cayos)."""
	if not _world:
		return Vector3.ZERO

	var cay_positions := _get_cay_world_positions()

	if not cay_positions.is_empty():
		# Seleccionar cayo activo con mayor agresión
		var best_pos: Vector3 = Vector3.ZERO
		var best_aggr: float = -1.0
		var best_id: int = 0

		for cay_data in cay_positions:
			var cid: int = cay_data["id"]
			if not _cay_states.has(cid):
				_cay_states[cid] = {"active": true, "cooldown_days": 0}
			if not _cay_states[cid]["active"]:
				continue  # Campamento destruido, en cooldown

			var aggr: float = cay_data["aggression"]
			if aggr > best_aggr:
				best_aggr = aggr
				best_pos = cay_data["world_pos"]
				best_id = cid

		if best_pos != Vector3.ZERO:
			# ── FIX NAVMESH: spawnar en la PLAYA de la isla principal en dirección al cayo ──
			# Los bandidos NO pueden navegar desde el cayo (sin NavMesh sobre el océano).
			# En su lugar, aparecen en la orilla más cercana al cayo → dentro del NavMesh.
			var island_center := _get_island_center()
			var beach := _find_beach_toward(island_center, best_pos)
			if beach != Vector3.ZERO:
				_last_spawn_cay_name = cay_name(best_id)
				return beach

	# ── Fallback: borde del mapa (sin cayos o todos en cooldown) ──
	var camp: Vector3 = Vector3(100, 0, 100)
	if _bm:
		camp = _bm.get_camp_pos()
	var map_size: float = 350.0
	if _world and "world_size" in _world:
		map_size = _world.world_size * 2.0

	for _attempt in range(20):
		var side: int = randi() % 4
		var pos := Vector3.ZERO
		match side:
			0: pos = Vector3(randf_range(0, map_size), 0, MAP_EDGE_MARGIN)
			1: pos = Vector3(randf_range(0, map_size), 0, map_size - MAP_EDGE_MARGIN)
			2: pos = Vector3(MAP_EDGE_MARGIN, 0, randf_range(0, map_size))
			3: pos = Vector3(map_size - MAP_EDGE_MARGIN, 0, randf_range(0, map_size))
		if _world.has_method("is_water_at") and _world.is_water_at(pos.x, pos.z):
			continue
		pos.y = _world.get_height(pos.x, pos.z)
		if is_finite(pos.y):
			_last_spawn_cay_name = "mar abierto"
			return pos

	return Vector3(MAP_EDGE_MARGIN, 0, camp.z)

## Nombre de cada cayo de los Saqueadores (se veía "Cayo agresividad 83%").
const CAY_NAMES: Array[String] = ["Cayo de los Huesos", "Cayo Ceniza", "Cayo del Ahorcado",
	"Cayo Negro", "Cayo de la Niebla", "Cayo Sal Muerta", "Cayo de las Gaviotas", "Cayo del Naufragio"]

static func cay_name(cay_id: int) -> String:
	return CAY_NAMES[absi(cay_id) % CAY_NAMES.size()]

func _get_cay_world_positions() -> Array[Dictionary]:
	"""Lee cay_islands de IslandGenerator y convierte a coordenadas de mundo."""
	var result: Array[Dictionary] = []
	if not _world:
		return result
	var island_gen = _world.get("_island_gen")
	if island_gen == null:
		return result
	var gs: int = _world.get("grid_size") if "grid_size" in _world else 500
	for cay in island_gen.cay_islands:
		var wx: float = cay.center.x * float(gs)
		var wz: float = cay.center.y * float(gs)
		result.append({
			"id":         cay.get("id", 0),
			"world_pos":  Vector3(wx, 0.0, wz),
			"aggression": cay.get("aggression", 0.5),
		})
	return result

## Llamar cuando el jugador destruye el campamento de un cayo.
## cay_world_pos: posición 3D del cayo destruido.
func notify_camp_destroyed(cay_world_pos: Vector3) -> void:
	IslandRegions.reward("campamento", "un campamento de Saqueadores menos")
	var cay_positions := _get_cay_world_positions()
	for cay_data in cay_positions:
		if cay_data["world_pos"].distance_to(cay_world_pos) < 50.0:
			var cid: int = cay_data["id"]
			_cay_states[cid] = {"active": false, "cooldown_days": CAY_COOLDOWN_DAYS}
			if _gm:
				_gm.game_notification.emit(
					"🏴 ¡Campamento destruido! El cayo estará en calma %d días." % CAY_COOLDOWN_DAYS,
					"success")
			print("[Bandidos] 🏊 Campamento del cayo %d destruido → cooldown %d días" % [cid, CAY_COOLDOWN_DAYS])
			return

func _get_island_center() -> Vector3:
	"""Retorna el centro 3D de la isla principal del jugador."""
	if not _world: return Vector3(250, 0, 250)
	var island_gen = _world.get("_island_gen")
	if island_gen and not island_gen.islands.is_empty():
		var gs: int = _world.get("grid_size") if "grid_size" in _world else 500
		var c: Vector2 = island_gen.islands[0].center
		var cx: float = c.x * float(gs)
		var cz: float = c.y * float(gs)
		return Vector3(cx, _world.get_height(cx, cz), cz)
	return Vector3(250, 0, 250)

func _find_beach_toward(island_center: Vector3, cay_pos: Vector3) -> Vector3:
	"""Lanza un rayo desde el centro de la isla hacia el cayo y encuentra la playa.
	   Avanza en pasos de 2u hasta que el terreno pasa de tierra a agua → esa es la playa.
	   Retorna Vector3.ZERO si no encuentra playa (fallback al borde del mapa)."""
	if not _world: return Vector3.ZERO

	var sea: float = _world.get("sea_level") if "sea_level" in _world else 0.0
	var dir2d := Vector2(cay_pos.x - island_center.x, cay_pos.z - island_center.z).normalized()
	var step: float = 2.0
	var max_steps: int = 200   # máximo 400m de búsqueda
	var last_land := island_center
	var last_was_land: bool = true

	for i in range(1, max_steps):
		var dist: float = float(i) * step
		var tx: float = island_center.x + dir2d.x * dist
		var tz: float = island_center.z + dir2d.y * dist
		var h:  float = _world.get_height(tx, tz)
		var is_land: bool = h > sea + 0.3

		if last_was_land and not is_land:
			# Transición tierra→agua: la celda anterior era la playa
			last_land.y = _world.get_height(last_land.x, last_land.z)
			if OS.is_debug_build():
				print("[Bandidos] 🏖️ Playa encontrada a %.0fm del centro → %s" % [dist, last_land])
			return last_land

		if is_land:
			last_land = Vector3(tx, h, tz)
		last_was_land = is_land

	return Vector3.ZERO  # No encontró playa → usará fallback

func _cleanup_dead() -> void:
	"""Limpiar bandidos muertos/inválidos."""
	var keep: Array[CharacterBody3D] = []
	for b in active_bandits:
		if not is_instance_valid(b):
			continue
		if b.is_alive:
			keep.append(b)
		elif not b.visible:
			b.queue_free()
		else:
			keep.append(b)
	active_bandits = keep

func _wave_completed() -> void:
	"""Todos los bandidos de la oleada fueron eliminados → recompensa."""
	_wave_in_progress = false
	if not _gm: return
	
	var base_reward: int = 3
	var wood_reward: int = base_reward + wave_count
	var stone_reward: int = base_reward + int(wave_count * 0.5)
	var food_reward: int = base_reward + int(wave_count * 0.3)
	
	_gm.add_resource("wood", wood_reward)
	_gm.add_resource("stone", stone_reward)
	var fm = get_node_or_null("/root/FoodManager")
	if fm and fm.has_method("add_food_to_village"):
		fm.add_food_to_village("smoked_meat", food_reward)
	else:
		_gm.add_resource("food", food_reward)
	
	_gm.game_notification.emit(
		"🏆 ¡Oleada %d repelida! Recompensa: 🪵%d 🪨%d 🍖%d" % [
			wave_count, wood_reward, stone_reward, food_reward],
		"success")
	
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
		"cay_states": _cay_states,  ## Bug fix: persistir cooldowns de cayos destruidos
	}

func deserialize(data: Dictionary) -> void:
	for b in active_bandits:
		if is_instance_valid(b):
			b.queue_free()
	active_bandits.clear()
	
	wave_count = data.get("wave_count", 0)
	_wave_timer = data.get("wave_timer", GRACE_PERIOD_DAYS * DAY_LENGTH_SECONDS)
	_day_count = data.get("day_count", 0)
	_warning_sent = false
	## Restaurar estados de cayos — sin esto todos los campamentos reviven al cargar
	var saved_states = data.get("cay_states", {})
	for key in saved_states:
		_cay_states[int(key)] = saved_states[key]
	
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
		# Si huía, huye hacia su borde de llegada: _flee_target no se guarda y quedaba
		# en (0,0,0), así que corría a la esquina del mapa.
		if int(bd.get("state", 0)) == 3 or str(bd.get("state", "")) == "FLEEING":
			bandit.set("_flee_target", bandit.get("spawn_edge"))
			bandit.set("_target_pos", bandit.get("spawn_edge"))
		active_bandits.append(bandit)
	