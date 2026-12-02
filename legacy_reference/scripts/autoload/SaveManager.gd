extends Node

const SAVE_DIR: String = "user://saves/"
const SAVE_VERSION: int = 3

var _pending_load_slot: int = -1
var _pending_load_timer: float = -1.0
const PENDING_LOAD_DELAY: float = 3.0
var _gm: Node = null

const COMPATIBLE_VERSIONS: Array[int] = [1, 2, 3]

const AUTOSAVE_INTERVAL: float = 600.0
const AUTOSAVE_SLOT: int = 0
## Guardado rápido (F5/F9 y menú de pausa). Antes compartía el slot 0 con el
## autoguardado, que lo pisaba cada 10 minutos.
const QUICKSAVE_SLOT: int = 5
const SLOT_COUNT: int = 6
var _autosave_timer: float = AUTOSAVE_INTERVAL

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_gm = get_node_or_null("/root/GameManager3D")

func _process(delta: float) -> void:
	if _pending_load_timer >= 0.0:
		_pending_load_timer -= delta
		if _pending_load_timer <= 0.0:
			_pending_load_timer = -1.0
			if _pending_load_slot >= 0:
				var slot: int = _pending_load_slot
				_pending_load_slot = -1
				_deferred_load(slot)
	
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	_autosave_timer -= real_delta
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_INTERVAL
		_do_autosave()

func _do_autosave() -> void:
	# Solo con una partida en curso: en el menú principal no hay mundo y se
	# guardaba una partida vacía encima del slot 0.
	if get_node_or_null("/root/Main") == null: return
	if _pending_load_slot >= 0: return
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm and "is_game_over" in _gm and _gm.is_game_over: return
	if _gm:
		_gm.game_notification.emit("💾 Guardando partida...", "info")
	
	await get_tree().process_frame
	
	var ok: bool = save_game(AUTOSAVE_SLOT)
	if ok and _gm:
		_gm.game_notification.emit("✅ Partida auto-guardada", "success")

func queue_load_after_scene(slot: int) -> void:
	"""Programar carga de partida después de que la escena se inicialice."""
	_pending_load_slot = slot
	_pending_load_timer = PENDING_LOAD_DELAY

func reload_and_load_game(slot: int) -> void:
	"""Recargar escena completa + cargar partida.
	Necesario para que el mundo se regenere con el seed correcto del save.
	Usar esto desde F9, menú pausa, etc. (NO usar load_game directamente).
	"""
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path):
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit("❌ No hay partida guardada en Slot %d" % slot, "danger")
		return
	
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("show_loading"):
		lo.show_loading()
	
	queue_load_after_scene(slot)
	# Con la partida en pausa time_scale vale 0.0001: la espera de la carga se
	# volvía horas reales. Se recarga siempre a velocidad normal.
	Engine.time_scale = 1.0
	
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _deferred_load(slot: int) -> void:
	"""Helper async para llamar load_game desde _process (que no soporta await)."""
	await load_game(slot)

func save_game(slot: int = 0) -> bool:
	"""Guardar estado completo del juego en un slot."""
	var data: Dictionary = _collect_game_state()
	data["save_version"] = SAVE_VERSION
	data["save_date"] = Time.get_datetime_string_from_system()
	
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	var file = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("[SaveManager] No se pudo abrir archivo: %s" % path)
		return false
	
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	
	var el = get_node_or_null("/root/EventLog")
	if el:
		el.log_event("Partida guardada (Slot %d)" % slot, "success")
	
	return true

func load_game(slot: int = 0) -> bool:
	"""Cargar estado del juego desde un slot."""
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path):
		push_error("[SaveManager] Archivo no encontrado: %s" % path)
		return false
	
	var file = FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("[SaveManager] No se pudo leer: %s" % path)
		return false
	
	var json_text: String = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var err = json.parse(json_text)
	if err != OK:
		push_error("[SaveManager] JSON inválido: %s" % json.get_error_message())
		return false
	
	var data = json.data

	if not data is Dictionary:
		push_error("[SaveManager] JSON root no es un Dictionary")
		return false
	var sv: int = data["save_version"] if data.has("save_version") else 0
	
	if sv not in COMPATIBLE_VERSIONS:
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit(
				"⚠️ Save incompatible (v%d, se espera v%d). Podría causar errores." % [sv, SAVE_VERSION],
				"danger")
		push_warning("[SaveManager] Versión de save incompatible: %d vs %d" % [sv, SAVE_VERSION])
	elif sv < SAVE_VERSION:
		_migrate_save_data(data, sv)
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit(
				"📦 Save migrado de v%d → v%d automáticamente" % [sv, SAVE_VERSION], "info")
	
	await _restore_game_state(data)
	
	var el = get_node_or_null("/root/EventLog")
	if el:
		el.log_event("Partida cargada (Slot %d)" % slot, "success")
	
	return true

func get_slots() -> Array[Dictionary]:
	"""Listar slots disponibles con metadata."""
	var slots: Array[Dictionary] = []
	for i in range(SLOT_COUNT):
		var path: String = SAVE_DIR + "slot_%d.json" % i
		if FileAccess.file_exists(path):
			var file = FileAccess.open(path, FileAccess.READ)
			if file:
				var json = JSON.new()
				var text: String = file.get_as_text()

				file.close()
				if json.parse(text) == OK:
					var data: Dictionary = json.data
					var gm_data: Dictionary = data["game_manager"] if data.has("game_manager") else {}
					var save_date: String = data["save_date"] if data.has("save_date") else "???"
					var day_val: int = gm_data["day"] if gm_data.has("day") else 0
					var pop_val: int = gm_data["population"] if gm_data.has("population") else 0
					var season_val: int = gm_data["season"] if gm_data.has("season") else 0
					var hour_val: float = gm_data["hour"] if gm_data.has("hour") else 0.0
					var season_names: Array = ["🌸 Primavera", "☀️ Verano", "🍂 Otoño", "❄️ Invierno"]
					slots.append({
						"slot": i,
						"date": save_date,
						"day": day_val,
						"population": pop_val,
						"season": season_names[clampi(season_val, 0, 3)],
						"season_index": clampi(season_val, 0, 3),
						"hour": int(hour_val),
						# Para la tarjeta de la partida en el menú: qué es Salmar y con qué presagios.
						"tier": int((data.get("tiers", {}) as Dictionary).get("tier", 0)) if data.get("tiers", {}) is Dictionary else 0,
						"presages": Array((data.get("presagios", {}) as Dictionary).get("active", [])) if data.get("presagios", {}) is Dictionary else [],
						"endings": Array((data.get("finales", {}) as Dictionary).get("reached", [])) if data.get("finales", {}) is Dictionary else [],
						"score": int((data.get("finales", {}) as Dictionary).get("score", 0)) if data.get("finales", {}) is Dictionary else 0,
					})
		else:
			slots.append({"slot": i, "empty": true})
	return slots

func delete_slot(slot: int) -> void:
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

## Tamaño del mundo con el que se guardó la partida (0 = partida vieja, sin el dato).
func get_save_world_size(slot: int) -> float:
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path): return 0.0
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return 0.0
	var json = JSON.new()
	if json.parse(file.get_as_text()) != OK: return 0.0
	return float(json.data.get("world_size", 0.0)) if json.data is Dictionary else 0.0

## Escala de la isla de inicio con la que se guardó (1.0 = partida de antes del cambio).
func get_save_island_scale(slot: int) -> float:
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path): return 1.0
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return 1.0
	var json = JSON.new()
	if json.parse(file.get_as_text()) != OK: return 1.0
	return float(json.data.get("home_island_scale", 1.0)) if json.data is Dictionary else 1.0

func get_save_seed(slot: int) -> int:
	"""Leer solo el seed del mundo de un save (rápido, sin cargar todo)."""
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path): return 0
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return 0
	var text: String = file.get_as_text()

	file.close()
	var json = JSON.new()
	if json.parse(text) != OK: return 0
	var data: Dictionary = json.data
	return int(data.get("world_seed", 0))

func get_save_center(slot: int) -> Vector3:
	"""Leer la posición del centro del mundo de un save."""
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path): return Vector3.ZERO
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return Vector3.ZERO
	var text: String = file.get_as_text()
	file.close()
	var json = JSON.new()
	if json.parse(text) != OK: return Vector3.ZERO
	var data: Dictionary = json.data
	var center_d: Dictionary = data.get("world_center", {})
	if center_d.is_empty(): return Vector3.ZERO
	return Vector3(center_d.get("x", 0), center_d.get("y", 0), center_d.get("z", 0))

func _collect_game_state() -> Dictionary:
	var data: Dictionary = {}

	var svc = get_node_or_null("/root/Services")
	if svc: svc.ensure_ready()
	var main = get_node_or_null("/root/Main")
	
	var world = _get_world()
	if world and "master_seed" in world:
		data["world_seed"] = world.master_seed
		if "world_size" in world:
			data["world_size"] = world.world_size
		if "home_island_scale" in world:
			data["home_island_scale"] = world.home_island_scale
		data["world_center"] = {"x": world._center.x, "y": world._center.y, "z": world._center.z}
	else:
		data["world_seed"] = 0
	
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_method("serialize"):
		data["game_manager"] = _gm.serialize()
	
	var vm = svc.villager_manager if svc else (main.get_node_or_null("VillagerManager") if main else null)
	if vm and vm.has_method("serialize_all"):
		data["villagers"] = vm.serialize_all()
	
	var bm = svc.building_manager if svc else (main.get_node_or_null("BuildingManager") if main else null)
	if bm and bm.has_method("serialize"):
		data["buildings"] = bm.serialize()
	
	var el = get_node_or_null("/root/EventLog")
	if el:
		data["event_log"] = el.serialize()
	
	data["resource_piles"] = _serialize_resource_piles()
	
	var _managers: Array = [
		["food_manager",  svc.food_manager if svc else null,          "FoodManager"],
		["farm_manager",  svc.farm_manager if svc else null,          "FarmManager"],
		["weather",       svc.weather_system if svc else null,        "WeatherSystem"],
		["roads",         svc.road_placement if svc else null,        "RoadPlacement"],
		["trees",         svc.tree_manager if svc else null,          "TreeManager"],
		["rocks",         svc.rock_manager if svc else null,          "RockManager"],
		["berries",       svc.berry_patch_manager if svc else null,   "BerryPatchManager"],
		["wolves",        svc.wolf_manager if svc else null,          "WolfManager"],
		["deer",          svc.deer_manager if svc else null,          "DeerManager"],
		["bandits",       svc.bandit_manager if svc else null,        "BanditManager"],
		["season_visuals", null,                                      "SeasonVisuals"],
		["boat_manager",  svc.boat_manager if svc else null,          "BoatManager"],
		["tide",          svc.tide_system if svc else null,           "TideSystem"],
		["lighthouses",   svc.lighthouse_system if svc else null,     "LighthouseSystem"],
		["salt_council",  null,                                       "SaltCouncil"],
		["edicts",        null,                                       "EdictSystem"],
		["chronicle",     null,                                       "Chronicle"],
		["mourning",      null,                                       "Mourning"],
		["rally_banner",  null,                                       "RallyBanner"],
		["bruma",         null,                                       "BrumaExpeditions"],
		["saberes",       null,                                       "Saberes"],
		["bonds",         null,                                       "Bonds"],
		["presagios",     null,                                       "Presagios"],
		["tiers",         null,                                       "SettlementTiers"],
		["legado",        null,                                       "Legacy"],
		["finales",       null,                                       "Endings"],
		["nerea",         null,                                       "NereaStory"],
		["regiones",      null,                                       "IslandRegions"],
		["ejercito",      null,                                       "Army"],
		["rival",         null,                                       "RivalLord"],
		["ganado",        null,                                       "FarmAnimals"],
		["primeros_pasos", null,                                      "FirstStepsPanel"],
		["settlement",    null,                                       "SettlementSystem"],
		["world_events",  null,                                       "WorldEvents"],
		["story",         null,                                       "StoryDirector"],
		["gates",         null,                                       "GateController"],   # estado de las puertas (auditoría: se abrían todas)
	]
	for entry in _managers:
		var key: String = entry[0]
		var node: Node = entry[1] if entry[1] else (main.get_node_or_null(entry[2]) if main else null)
		if node and node.has_method("serialize"):
			data[key] = node.serialize()
	
	return data

func _restore_game_state(data: Dictionary) -> void:

	var svc = get_node_or_null("/root/Services")
	if svc: svc.ensure_ready()
	var main = get_node_or_null("/root/Main")
	
	if main:
		var piles = main.get_tree().get_nodes_in_group("resource_piles")
		for pile in piles:
			if is_instance_valid(pile):
				pile.queue_free()
	
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_method("deserialize") and data.has("game_manager"):
		_gm.deserialize(data["game_manager"])
	
	var bm = svc.building_manager if svc else (main.get_node_or_null("BuildingManager") if main else null)
	if bm and bm.has_method("deserialize") and data.has("buildings"):
		bm.deserialize(data["buildings"])
	
	var vm = svc.villager_manager if svc else (main.get_node_or_null("VillagerManager") if main else null)
	if vm and vm.has_method("load_villagers") and data.has("villagers"):
		await vm.load_villagers(data["villagers"])
	
	var el = get_node_or_null("/root/EventLog")
	if el and data.has("event_log"):
		el.deserialize(data["event_log"])
	
	if data.has("resource_piles"):
		await get_tree().process_frame
		_restore_resource_piles(data["resource_piles"])
	
	var _restore_list: Array = [
		["food_manager",  svc.food_manager if svc else null,          "FoodManager"],
		["farm_manager",  svc.farm_manager if svc else null,          "FarmManager"],
		["weather",       svc.weather_system if svc else null,        "WeatherSystem"],
		["roads",         svc.road_placement if svc else null,        "RoadPlacement"],
		["trees",         svc.tree_manager if svc else null,          "TreeManager"],
		["rocks",         svc.rock_manager if svc else null,          "RockManager"],
		["berries",       svc.berry_patch_manager if svc else null,   "BerryPatchManager"],
		["wolves",        svc.wolf_manager if svc else null,          "WolfManager"],
		["deer",          svc.deer_manager if svc else null,          "DeerManager"],
		["bandits",       svc.bandit_manager if svc else null,        "BanditManager"],
		["season_visuals", null,                                      "SeasonVisuals"],
		["boat_manager",  svc.boat_manager if svc else null,          "BoatManager"],
		["tide",          svc.tide_system if svc else null,           "TideSystem"],
		["lighthouses",   svc.lighthouse_system if svc else null,     "LighthouseSystem"],
		["salt_council",  null,                                       "SaltCouncil"],
		["edicts",        null,                                       "EdictSystem"],
		["chronicle",     null,                                       "Chronicle"],
		["mourning",      null,                                       "Mourning"],
		["rally_banner",  null,                                       "RallyBanner"],
		["bruma",         null,                                       "BrumaExpeditions"],
		["saberes",       null,                                       "Saberes"],
		["bonds",         null,                                       "Bonds"],
		["presagios",     null,                                       "Presagios"],
		["tiers",         null,                                       "SettlementTiers"],
		["legado",        null,                                       "Legacy"],
		["finales",       null,                                       "Endings"],
		["nerea",         null,                                       "NereaStory"],
		["regiones",      null,                                       "IslandRegions"],
		["ejercito",      null,                                       "Army"],
		["rival",         null,                                       "RivalLord"],
		["ganado",        null,                                       "FarmAnimals"],
		["primeros_pasos", null,                                      "FirstStepsPanel"],
		["settlement",    null,                                       "SettlementSystem"],
		["world_events",  null,                                       "WorldEvents"],
		["story",         null,                                       "StoryDirector"],
		["gates",         null,                                       "GateController"],   # estado de las puertas (auditoría: se abrían todas)
	]
	# Una partida guardada sin presagios no hereda los de la última partida nueva
	Presagios.active = []
	for entry in _restore_list:
		var key: String = entry[0]
		if not data.has(key): continue
		var node: Node = entry[1] if entry[1] else (main.get_node_or_null(entry[2]) if main else null)
		if node and node.has_method("deserialize"):
			node.deserialize(data[key])
	
	if _gm and _gm.game_speed <= 0.0:
		_gm.game_speed = 1.0
		Engine.time_scale = 1.0
func _serialize_resource_piles() -> Array:
	"""Serializar pilas de recursos en el suelo."""
	var result: Array = []
	var piles = get_tree().get_nodes_in_group("resource_piles")
	for pile in piles:
		if not is_instance_valid(pile): continue
		var amount: int = pile.get_meta("resource_amount", 0)
		if amount <= 0: continue
		result.append({
			"type": pile.get_meta("resource_type", "wood"),
			"amount": amount,
			"icon": pile.get_meta("pile_icon", "📦"),
			"position": {"x": pile.position.x, "y": pile.position.y, "z": pile.position.z},
		})
	return result

func _restore_resource_piles(piles_data: Array) -> void:
	"""Restaurar pilas de recursos reutilizando Main.create_pile()."""
	var main = get_node_or_null("/root/Main")
	if not main or not main.has_method("create_pile"): return
	
	for pd in piles_data:
		var pos := Vector3(
			pd.get("position", {}).get("x", 0),
			pd.get("position", {}).get("y", 0),
			pd.get("position", {}).get("z", 0)
		)
		var res_type: String = pd.get("type", "wood")
		var amount: int = pd.get("amount", 1)
		var icon: String = pd.get("icon", "📦")
		main.create_pile(icon, res_type, amount, pos)
	
func _migrate_save_data(data: Dictionary, from_version: int) -> void:
	if from_version < 2:
		var gm_data: Dictionary = data.get("game_manager", {})
		var res: Dictionary = gm_data.get("resources", {})
		if not res.has("water"):
			res["water"] = 0
			gm_data["resources"] = res
			data["game_manager"] = gm_data

	if from_version < 3:
		# El mapa se expandió de world_size=175 (grid 350) a world_size=500 (grid 1000).
		# Si el world_center guardado es < 300 en cualquier eje, cae fuera de la isla
		# del jugador en el nuevo mapa — lo reseteamos para que se recalcule.
		var center_d: Dictionary = data.get("world_center", {})
		var old_x: float = center_d.get("x", 0.0)
		var old_z: float = center_d.get("z", 0.0)
		if old_x < 400.0 or old_z < 400.0:
			data["world_center"] = {}  # Vacío → _find_valid_camp_position() se ejecuta de nuevo
			if OS.is_debug_build():
				print("[SaveManager] 🗺️ Migrado v2→v3: world_center reseteado (mapa expandido a 1000x1000)")

	data["save_version"] = SAVE_VERSION

func _get_world() -> Node:
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator: return svc.world_generator
	var w = get_tree().get_first_node_in_group("world")
	if not w: w = get_node_or_null("/root/Main/WorldGenerator")
	return w
