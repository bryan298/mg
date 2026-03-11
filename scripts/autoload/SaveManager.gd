extends Node
## ═══════════════════════════════════════════════════════════
##  SaveManager.gd — Singleton autoload: persistencia del juego
##  Serializa el estado completo a JSON en user://saves/
##  Estrategia: guardar seed del mundo + estado de entidades
## ═══════════════════════════════════════════════════════════

const SAVE_DIR: String = "user://saves/"
const SAVE_VERSION: int = 1

var _pending_load_slot: int = -1
var _pending_load_timer: float = -1.0
const PENDING_LOAD_DELAY: float = 3.0

# ── Auto-save ──
const AUTOSAVE_INTERVAL: float = 300.0 # 5 minutos
const AUTOSAVE_SLOT: int = 0
var _autosave_timer: float = AUTOSAVE_INTERVAL


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)


func _process(delta: float) -> void:
	# Manejar carga pendiente (desde MainMenu → Load Game)
	if _pending_load_timer >= 0.0:
		_pending_load_timer -= delta
		if _pending_load_timer <= 0.0:
			_pending_load_timer = -1.0
			if _pending_load_slot >= 0:
				var slot: int = _pending_load_slot
				_pending_load_slot = -1
				load_game(slot)
	
	# Auto-save
	_autosave_timer -= delta
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_INTERVAL
		_do_autosave()


func _do_autosave() -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.emit_signal("notification", "💾 Guardando partida...", "info")
	
	# Dar 1 frame para que se muestre la notificación
	await get_tree().process_frame
	
	var ok: bool = save_game(AUTOSAVE_SLOT)
	if ok and gm:
		gm.emit_signal("notification", "✅ Partida auto-guardada", "success")


func queue_load_after_scene(slot: int) -> void:
	"""Programar carga de partida después de que la escena se inicialice."""
	_pending_load_slot = slot
	_pending_load_timer = PENDING_LOAD_DELAY


# ═══ API PÚBLICA ═══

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
	
	# Notificar
	var el = get_node_or_null("/root/EventLog")
	if el:
		el.log_event("Partida guardada (Slot %d)" % slot, "success")
	
	if OS.is_debug_build():
		print("[Save] Partida guardada en %s" % path)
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
	
	var data: Dictionary = json.data
	var sv: int = data["save_version"] if data.has("save_version") else 0
	if sv != SAVE_VERSION:
		push_warning("[SaveManager] Versión de save diferente: %d vs %d" % [sv, SAVE_VERSION])
	
	_restore_game_state(data)
	
	var el = get_node_or_null("/root/EventLog")
	if el:
		el.log_event("Partida cargada (Slot %d)" % slot, "success")
	
	if OS.is_debug_build():
		print("[Save] Partida cargada desde %s" % path)
	return true


func get_slots() -> Array[Dictionary]:
	"""Listar slots disponibles con metadata."""
	var slots: Array[Dictionary] = []
	for i in range(5): # 5 slots máx
		var path: String = SAVE_DIR + "slot_%d.json" % i
		if FileAccess.file_exists(path):
			var file = FileAccess.open(path, FileAccess.READ)
			if file:
				var json = JSON.new()
				var text: String = file.get_as_text()
				# Bug #24 fix: cerrar archivo SIEMPRE, no solo si json.parse() fue OK
				file.close()
				if json.parse(text) == OK:
					var data: Dictionary = json.data
					var gm_data: Dictionary = data["game_manager"] if data.has("game_manager") else {}
					var save_date: String = data["save_date"] if data.has("save_date") else "???"
					var day_val: int = gm_data["day"] if gm_data.has("day") else 0
					var pop_val: int = gm_data["population"] if gm_data.has("population") else 0
					slots.append({
						"slot": i,
						"date": save_date,
						"day": day_val,
						"population": pop_val,
					})
		else:
			slots.append({"slot": i, "empty": true})
	return slots


func delete_slot(slot: int) -> void:
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func get_save_seed(slot: int) -> int:
	"""Leer solo el seed del mundo de un save (rápido, sin cargar todo)."""
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path): return 0
	var file = FileAccess.open(path, FileAccess.READ)
	if not file: return 0
	var text: String = file.get_as_text()
	# Bug #37 fix: cerrar archivo ANTES de parsear (evita leak si parse falla)
	file.close()
	var json = JSON.new()
	if json.parse(text) != OK: return 0
	var data: Dictionary = json.data
	return int(data.get("world_seed", 0))


# ═══ SERIALIZACIÓN ═══

func _collect_game_state() -> Dictionary:
	var data: Dictionary = {}
	
	# 1. World seed
	var world = _get_world()
	if world and "master_seed" in world:
		data["world_seed"] = world.master_seed
	else:
		data["world_seed"] = 0
	
	# 2. GameManager
	var gm = get_node_or_null("/root/GameManager3D")
	if gm and gm.has_method("serialize"):
		data["game_manager"] = gm.serialize()
	
	# 3. Villagers
	var vm = _get_villager_manager()
	if vm and vm.has_method("serialize_all"):
		data["villagers"] = vm.serialize_all()
	
	# 4. Buildings
	var bm = _get_building_manager()
	if bm and bm.has_method("serialize"):
		data["buildings"] = bm.serialize()
	
	# 5. EventLog
	var el = get_node_or_null("/root/EventLog")
	if el:
		data["event_log"] = el.serialize()
	
	return data


func _restore_game_state(data: Dictionary) -> void:
	# 0. Limpiar pilas de recursos que Main._ready() ya spawneó
	var main = get_node_or_null("/root/Main")
	if main:
		var piles = main.get_tree().get_nodes_in_group("resource_piles")
		for pile in piles:
			if is_instance_valid(pile):
				pile.queue_free()
	
	# 1. GameManager (restaurar tiempo/recursos ANTES de spawnar entidades)
	var gm = get_node_or_null("/root/GameManager3D")
	if gm and gm.has_method("deserialize") and data.has("game_manager"):
		gm.deserialize(data["game_manager"])
	
	# 2. Villagers
	var vm = _get_villager_manager()
	if vm and vm.has_method("load_villagers") and data.has("villagers"):
		vm.load_villagers(data["villagers"])
	
	# 3. Buildings
	var bm = _get_building_manager()
	if bm and bm.has_method("deserialize") and data.has("buildings"):
		bm.deserialize(data["buildings"])
	
	# 4. EventLog
	var el = get_node_or_null("/root/EventLog")
	if el and data.has("event_log"):
		el.deserialize(data["event_log"])
	
	if OS.is_debug_build():
		print("[Save] ✅ Estado restaurado — pilas limpiadas, edificios restaurados")


# ═══ HELPERS ═══

func _get_world() -> Node:
	var w = get_tree().get_first_node_in_group("world")
	if not w: w = get_node_or_null("/root/Main/WorldGenerator")
	return w

func _get_villager_manager() -> Node:
	return get_node_or_null("/root/Main/VillagerManager")

func _get_building_manager() -> Node:
	return get_node_or_null("/root/Main/BuildingManager")
