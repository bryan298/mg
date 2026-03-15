extends Node
## ═══════════════════════════════════════════════════════════
##  GameManager3D.gd — Singleton autoload
##  Ciclo día/noche, estaciones, recursos globales
##  Portado del proyecto 2D
## ═══════════════════════════════════════════════════════════

signal resources_changed(resources: Dictionary)
signal population_changed(count: int)
signal day_changed(day: int)
signal hour_changed(hour: float)
signal villager_died(villager_name: String)
signal game_notification(message: String, type: String)
signal season_changed(new_season: int, old_season: int)
signal game_over

# ── Constantes ───────────────────────────────────────────
enum Season {SPRING, SUMMER, AUTUMN, WINTER}
const SEASON_NAMES: Dictionary = {
	Season.SPRING: "Primavera", Season.SUMMER: "Verano",
	Season.AUTUMN: "Otoño", Season.WINTER: "Invierno",
}

const RESOURCE_ICONS: Dictionary = {
	"wood": "🪵", "stone": "🪨", "gold": "💰",
	"food": "🍖", "berries": "🫐", "meat": "🍖",
}

const DAWN_HOUR: float = 6.0
const DUSK_HOUR: float = 20.0

# ── Estado global ────────────────────────────────────────
var resources: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
var day: int = 1
var hour: float = 9.0
var day_duration: float = 480.0 # segundos por día completo (8 min)
var season: Season = Season.SPRING
var _time_acc: float = 0.0
var population: int = 0
var max_population: int = 0
var villagers_died: int = 0

# ── Velocidad del juego ──────────────────────────────────
var game_speed: float = 1.0 # 0=pausa, 1=normal, 2=x2, 3=x3, 5=x5
var is_game_over: bool = false


func _process(delta: float) -> void:
	if game_speed <= 0.0: return # Pausado
	# Engine.time_scale ya escala delta globalmente (x1, x2, x3, x5)
	_time_acc += delta
	var sph: float = day_duration / 24.0
	if _time_acc >= sph:
		_time_acc -= sph
		hour += 1.0
		# Log cada hora (solo en debug)
		if OS.is_debug_build():
			var icon: String = "☀️" if is_daytime() else "🌙"
			print("[%s %02d:00] Día %d | 🪵%d 🪨%d | Almacén:%d" % [
				icon, int(hour), day,
				resources.get("wood", 0), resources.get("stone", 0),
				resources.get("food", 0)
			])
		hour_changed.emit(hour)
		if hour >= 24.0:
			hour = 0.0
			day += 1
			if OS.is_debug_build():
				print("\n══════ 📅 DÍA %d ══════" % day)
			_on_new_day()
			day_changed.emit(day)


func _on_new_day() -> void:
	_update_season()


func _update_season() -> void:
	var old: int = season
	var sd: int = (day - 1) % 120 # 120 días = 1 año (30 días por estación)
	if sd < 30: season = Season.SPRING
	elif sd < 60: season = Season.SUMMER
	elif sd < 90: season = Season.AUTUMN
	else: season = Season.WINTER
	if season != old:
		season_changed.emit(season, old)
		game_notification.emit("Ha llegado %s." % SEASON_NAMES.get(season, ""), "info")
		if OS.is_debug_build():
			print("[Game] 🌿 Estación: %s (Día %d)" % [SEASON_NAMES[season], day])


# ── Tiempo ───────────────────────────────────────────────
func is_daytime() -> bool: return hour >= DAWN_HOUR and hour < DUSK_HOUR
func is_night() -> bool: return not is_daytime()

func get_time_string() -> String:
	return "Día %d  %02d:00" % [day, int(hour)]

func get_season_name() -> String:
	return SEASON_NAMES.get(season, "???")

# Bug #36 fix: método público para obtener hora precisa (incluye fracción)
func get_precise_hour() -> float:
	var sph: float = day_duration / 24.0
	if sph <= 0.0: return hour
	return hour + _time_acc / sph

# ── Recursos — TODO vive en buildings.stored ──────────────
# gm.resources es la SUMA de todos los building.stored (para el HUD)
# Para depositar/gastar, se buscan edificios con espacio/stock

const FOOD_TYPES: Array[String] = [
	"food", "berries", "apple", "cooked_meat", "vegetable", "bread",
	"raw_meat", "fish", "raw_wolf_meat", "stew", "smoked_meat"
]

var _bm_cached: Node = null

func _get_bm():
	# PERF-A4: cache building manager reference
	if is_instance_valid(_bm_cached): return _bm_cached
	var svc = get_node_or_null("/root/Services")
	if svc and svc.building_manager:
		_bm_cached = svc.building_manager
		return _bm_cached
	_bm_cached = get_node_or_null("/root/Main/BuildingManager")
	return _bm_cached


func _building_accepts(b: Dictionary, res_type: String) -> bool:
	"""¿Este edificio puede guardar este tipo de recurso?"""
	var btype: String = b.get("type", "")
	if not b.get("active", false): return false
	# Camp SIEMPRE acepta wood, stone, y comida (hardcoded, no depende de save)
	if btype == "camp":
		return res_type in ["wood", "stone"] or res_type in FOOD_TYPES
	# Storehouse acepta madera/piedra
	if btype == "storehouse":
		return res_type in ["wood", "stone"]
	# Granary acepta comida
	if btype == "granary":
		return res_type in FOOD_TYPES
	return false


func _get_building_cap(b: Dictionary, res_type: String) -> int:
	"""Capacidad máxima de este edificio para este recurso."""
	var storage_caps: Dictionary = b.get("data", {}).get("storage", {})
	# Camp: fallback a 40 para compatibilidad con saves viejos
	if b.get("type", "") == "camp":
		if res_type in FOOD_TYPES and res_type != "food":
			return storage_caps.get("food", 40)
		return storage_caps.get(res_type, 40)
	# Para comida en granary, usar "food" como key de cap
	if res_type in FOOD_TYPES and res_type != "food":
		return storage_caps.get("food", 0)
	return storage_caps.get(res_type, 0)


func _get_building_stored(b: Dictionary, res_type: String) -> int:
	"""Cuánto tiene este edificio de este recurso."""
	var stored: Dictionary = b.get("stored", {})
	# Para comida, sumar TODOS los food types guardados si buscamos el total "food"
	if res_type == "food":
		var total: int = 0
		for ft in FOOD_TYPES:
			total += stored.get(ft, 0)
		return total
	return stored.get(res_type, 0)


func _get_building_food_total(b: Dictionary) -> int:
	"""Total de comida en un edificio (todas las variantes)."""
	var stored: Dictionary = b.get("stored", {})
	var total: int = 0
	for ft in FOOD_TYPES:
		total += stored.get(ft, 0)
	return total


func recalc_resources() -> void:
	"""Recalcular gm.resources como SUMA de edificios de almacenamiento permanente."""
	var totals: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
	var bm = _get_bm()
	if bm:
		# SCALE-7: solo iterar storage building types via index
		var storage_types: Array = ["camp", "storehouse", "granary"]
		var storage_buildings: Array = []
		if bm.has_method("get_buildings_of_type"):
			for st in storage_types:
				storage_buildings.append_array(bm.get_buildings_of_type(st))
		else:
			for b in bm.placed_buildings:
				if b.get("type", "") in storage_types:
					storage_buildings.append(b)
		for b in storage_buildings:
			if not b.get("active", false): continue
			var stored: Dictionary = b.get("stored", {})
			for key in stored:
				if key in FOOD_TYPES:
					totals["food"] = totals.get("food", 0) + stored[key]
				else:
					totals[key] = totals.get(key, 0) + stored[key]
	resources = totals
	resources_changed.emit(resources)


func add_resource(type: String, amount: int) -> int:
	"""Depositar recurso en edificios. Retorna lo que NO cupo."""
	var bm = _get_bm()
	if not bm: return amount
	var remaining: int = amount
	
	# Buscar edificios que acepten este recurso (camp primero)
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not _building_accepts(b, type): continue
		
		var stored: Dictionary = b.get("stored", {})
		var cap: int = _get_building_cap(b, type)
		# Para comida: el espacio es cap - total_de_toda_comida
		var current: int
		if type in FOOD_TYPES:
			current = _get_building_food_total(b)
		else:
			current = stored.get(type, 0)
		var space: int = cap - current
		if space <= 0: continue
		
		var deposit: int = mini(remaining, space)
		stored[type] = stored.get(type, 0) + deposit
		b["stored"] = stored
		remaining -= deposit
	
	recalc_resources()
	return remaining


func spend_resource(type: String, amount: int) -> bool:
	"""Gastar recurso de los edificios. Retorna true si se pudo."""
	var bm = _get_bm()
	if not bm: return false
	
	# Primero verificar que hay suficiente en total
	var total_available: int = _get_total_stored(type)
	if total_available < amount: return false
	
	var remaining: int = amount
	for b in bm.placed_buildings:
		if remaining <= 0: break
		if not b.get("active", false): continue
		var stored: Dictionary = b.get("stored", {})
		var has: int = stored.get(type, 0)
		if has <= 0: continue
		var take: int = mini(has, remaining)
		stored[type] = has - take
		b["stored"] = stored
		remaining -= take
	
	recalc_resources()
	return remaining <= 0


func has_resources(cost: Dictionary) -> bool:
	for r in cost:
		if _get_total_stored(r) < cost[r]: return false
	return true


func _get_total_stored(type: String) -> int:
	"""Sumar cuánto hay de un recurso en TODOS los edificios."""
	var bm = _get_bm()
	if not bm: return 0
	var total: int = 0
	for b in bm.placed_buildings:
		if not b.get("active", false): continue
		total += b.get("stored", {}).get(type, 0)
	return total


func get_storage_cap(type: String) -> int:
	"""Capacidad total para un recurso (suma de todos los edificios)."""
	var bm = _get_bm()
	if not bm: return 0
	var total: int = 0
	for b in bm.placed_buildings:
		if not b.get("active", false): continue
		if _building_accepts(b, type):
			total += _get_building_cap(b, type)
	return total


# ── Población ────────────────────────────────────────────
func update_population(count: int, max_cap: int) -> void:
	population = count
	max_population = max_cap
	population_changed.emit(population)
	
	if population <= 0 and villagers_died > 0 and not is_game_over:
		is_game_over = true
		game_speed = 0.0
		game_over.emit()
		game_notification.emit("☠️ GAME OVER: Todos los aldeanos han muerto. La aldea ha caído.", "danger")
		if OS.is_debug_build():
			print("☠️ SIMULATION_ENDED_ALL_DEAD ☠️")
		if DisplayServer.get_name() == "headless":
			if OS.is_debug_build():
				print("Saliendo de la simulación automática...")
			get_tree().quit()

func register_death(vname: String) -> void:
	villagers_died += 1
	villager_died.emit(vname)


# ═══ Serialización (Save/Load) ═══

func serialize() -> Dictionary:
	return {
		"day": day,
		"hour": hour,
		"season": season,
		"resources": resources.duplicate(),
		"population": population,
		"max_population": max_population,
		"villagers_died": villagers_died,
		"game_speed": game_speed,
		"day_duration": day_duration,
		"time_acc": _time_acc, # Bug #79 fix
		"is_game_over": is_game_over, # Bug #79 fix
	}


func deserialize(data: Dictionary) -> void:
	day = data.get("day", 1)
	hour = data.get("hour", 9.0)
	season = data.get("season", Season.SPRING)
	resources = data.get("resources", {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0})
	# Bug #62 fix: garantizar que water exista (saves viejos pueden no tenerlo)
	if not resources.has("water"):
		resources["water"] = 0
	population = data.get("population", 0)
	max_population = data.get("max_population", 0)
	villagers_died = data.get("villagers_died", 0)
	game_speed = data.get("game_speed", 1.0)
	# Bug #113 fix: nunca cargar partida pausada
	if game_speed <= 0.0 and not is_game_over:
		game_speed = 1.0
	Engine.time_scale = game_speed if game_speed > 0.0 else 1.0
	day_duration = data.get("day_duration", 480.0)
	_time_acc = data.get("time_acc", 0.0) # Bug #79 fix
	is_game_over = data.get("is_game_over", false) # Bug #79 fix
	resources_changed.emit(resources)
	population_changed.emit(population)
