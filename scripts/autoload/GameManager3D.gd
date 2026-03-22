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
const DAY_SECONDS_PER_HOUR: float = 20.0 # Día: 14h × 20s = 280s = 4:40
const NIGHT_SECONDS_PER_HOUR: float = 9.0 # Noche: 10h × 9s = 90s = 1:30

# ── Estado global ────────────────────────────────────────
var resources: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
var day: int = 1
var hour: float = 9.0
var day_duration: float = 480.0 # referencia (no se usa directamente para sph)
var season: Season = Season.SPRING
var _time_acc: float = 0.0
var population: int = 0
var max_population: int = 0
var villagers_died: int = 0

# ── Velocidad del juego ──────────────────────────────────
var game_speed: float = 1.0 # 0=pausa, 1=normal, 2=x2, 3=x3, 5=x5
var is_game_over: bool = false


func _ready() -> void:
	_init_resource_manager()


func _process(delta: float) -> void:
	if game_speed <= 0.0: return # Pausado
	# Engine.time_scale ya escala delta globalmente (x1, x2, x3, x5)
	_time_acc += delta
	# Noche más corta: reloj avanza más rápido de noche (el juego NO se acelera)
	var sph: float = NIGHT_SECONDS_PER_HOUR if not is_daytime() else DAY_SECONDS_PER_HOUR
	if _time_acc >= sph:
		_time_acc -= sph
		hour += 1.0
		# Log cada hora (solo en debug)
		if OS.is_debug_build():
			var icon: String = "☀️" if is_daytime() else "🌙"
			# Contar trabajadores activos
			var workers_str: String = ""
			var svc = get_node_or_null("/root/Services")
			if svc and svc.villager_manager:
				var jobs: Dictionary = {}
				for v in svc.villager_manager.villagers:
					if not is_instance_valid(v) or not v.is_alive: continue
					if v.job != "idle":
						jobs[v.job] = jobs.get(v.job, 0) + 1
				if jobs.size() > 0:
					var parts: Array = []
					for j in jobs:
						parts.append("%s:%d" % [j, jobs[j]])
					workers_str = " | 👷" + ",".join(parts)
			print("[%s %02d:00] Día %d | 🪵%d 🪨%d 🫐%d | Almacén:%d%s" % [
				icon, int(hour), day,
				resources.get("wood", 0), resources.get("stone", 0),
				resources.get("berries", 0),
				resources.get("food", 0), workers_str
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
	# 28 días = 1 año (7 días por estación) — similar a Manor Lords (~3h 44min/año real)
	var sd: int = (day - 1) % 28
	if sd < 7: season = Season.SPRING
	elif sd < 14: season = Season.SUMMER
	elif sd < 21: season = Season.AUTUMN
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


func get_precise_hour() -> float:
	var sph: float = day_duration / 24.0
	if sph <= 0.0: return hour
	return hour + _time_acc / sph

# ── Recursos — Delegados a ResourceManager ──────────────
# gm.resources es la SUMA de todos los building.stored (para el HUD)
# Para depositar/gastar, se buscan edificios con espacio/stock

var FOOD_TYPES: Array[String]:
	get: return ResourceManager.FOOD_TYPES

var _res: ResourceManager = null # Helper: recursos


func _init_resource_manager() -> void:
	_res = ResourceManager.new(self )


func recalc_resources() -> void: _res.recalc_resources()
func add_resource(type: String, amount: int) -> int: return _res.add_resource(type, amount)
func spend_resource(type: String, amount: int) -> bool: return _res.spend_resource(type, amount)
func has_resources(cost: Dictionary) -> bool: return _res.has_resources(cost)
func get_storage_cap(type: String) -> int: return _res.get_storage_cap(type)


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
		"time_acc": _time_acc,
		"is_game_over": is_game_over,
	}


func deserialize(data: Dictionary) -> void:
	day = data.get("day", 1)
	hour = data.get("hour", 9.0)
	season = data.get("season", Season.SPRING)
	resources = data.get("resources", {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0})
	# Garantizar que water exista (saves viejos pueden no tenerlo)
	if not resources.has("water"):
		resources["water"] = 0
	population = data.get("population", 0)
	max_population = data.get("max_population", 0)
	villagers_died = data.get("villagers_died", 0)
	game_speed = data.get("game_speed", 1.0)
	# Nunca cargar partida pausada
	if game_speed <= 0.0 and not is_game_over:
		game_speed = 1.0
	Engine.time_scale = game_speed if game_speed > 0.0 else 1.0
	day_duration = data.get("day_duration", 480.0)
	_time_acc = data.get("time_acc", 0.0)
	is_game_over = data.get("is_game_over", false)
	resources_changed.emit(resources)
	population_changed.emit(population)
