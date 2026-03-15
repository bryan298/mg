extends Node
## ═══════════════════════════════════════════════════════════
##  SaveManager.gd — Singleton autoload: persistencia del juego
##  Serializa el estado completo a JSON en user://saves/
##  Estrategia: guardar seed del mundo + estado de entidades
## ═══════════════════════════════════════════════════════════

const SAVE_DIR: String = "user://saves/"
const SAVE_VERSION: int = 2  # v2: auditoría completa (emit_signal migrado, resource sync)

var _pending_load_slot: int = -1
var _pending_load_timer: float = -1.0
const PENDING_LOAD_DELAY: float = 3.0
var _gm: Node = null  # PERF-A1: cached GameManager

# Versiones anteriores que podemos migrar automáticamente
const COMPATIBLE_VERSIONS: Array[int] = [1, 2]

# ── Auto-save ──
const AUTOSAVE_INTERVAL: float = 600.0 # 10 minutos reales
const AUTOSAVE_SLOT: int = 0
var _autosave_timer: float = AUTOSAVE_INTERVAL


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_gm = get_node_or_null("/root/GameManager3D")


func _process(delta: float) -> void:
	# Manejar carga pendiente (desde MainMenu → Load Game)
	if _pending_load_timer >= 0.0:
		_pending_load_timer -= delta
		if _pending_load_timer <= 0.0:
			_pending_load_timer = -1.0
			if _pending_load_slot >= 0:
				var slot: int = _pending_load_slot
				_pending_load_slot = -1
				# Bug #105 fix: load_game es async, _process no soporta await
				# Iniciar la coroutine correctamente
				_deferred_load(slot)
	
	# Auto-save
	_autosave_timer -= delta  # Tiempo real, no acelerado por game speed
	if _autosave_timer <= 0.0:
		_autosave_timer = AUTOSAVE_INTERVAL
		_do_autosave()


func _do_autosave() -> void:
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm:
		_gm.game_notification.emit("💾 Guardando partida...", "info")
	
	# Dar 1 frame para que se muestre la notificación
	await get_tree().process_frame
	
	var ok: bool = save_game(AUTOSAVE_SLOT)
	if ok and _gm:
		_gm.game_notification.emit("✅ Partida auto-guardada", "success")


func queue_load_after_scene(slot: int) -> void:
	"""Programar carga de partida después de que la escena se inicialice."""
	_pending_load_slot = slot
	_pending_load_timer = PENDING_LOAD_DELAY


func reload_and_load_game(slot: int) -> void:
	"""Bug #113 fix: Recargar escena completa + cargar partida.
	Necesario para que el mundo se regenere con el seed correcto del save.
	Usar esto desde F9, menú pausa, etc. (NO usar load_game directamente).
	"""
	# Verificar que el slot exista
	var path: String = SAVE_DIR + "slot_%d.json" % slot
	if not FileAccess.file_exists(path):
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit("❌ No hay partida guardada en Slot %d" % slot, "danger")
		return
	
	# Mostrar loading overlay
	var lo = get_node_or_null("/root/LoadingOverlay")
	if lo and lo.has_method("show_loading"):
		lo.show_loading()
	
	# Programar carga del slot después de que Main.tscn termine de inicializarse
	queue_load_after_scene(slot)
	
	# Recargar la escena completa (regenera mundo con seed del save)
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _deferred_load(slot: int) -> void:
	"""Helper async para llamar load_game desde _process (que no soporta await)."""
	await load_game(slot)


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
	
	var data = json.data
	# EDGE-N2 fix: validar que el JSON root sea un Dictionary
	if not data is Dictionary:
		push_error("[SaveManager] JSON root no es un Dictionary")
		return false
	var sv: int = data["save_version"] if data.has("save_version") else 0
	
	# Validar compatibilidad de versión
	if sv not in COMPATIBLE_VERSIONS:
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit(
				"⚠️ Save incompatible (v%d, se espera v%d). Podría causar errores." % [sv, SAVE_VERSION],
				"danger")
		push_warning("[SaveManager] Versión de save incompatible: %d vs %d" % [sv, SAVE_VERSION])
	elif sv < SAVE_VERSION:
		# Migración automática de saves viejos
		_migrate_save_data(data, sv)
		var gm = get_node_or_null("/root/GameManager3D")
		if gm:
			gm.game_notification.emit(
				"📦 Save migrado de v%d → v%d automáticamente" % [sv, SAVE_VERSION], "info")
	
	# Bug #104 fix: _restore_game_state es async (tiene await), debemos esperarla
	await _restore_game_state(data)
	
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
					var season_val: int = gm_data["season"] if gm_data.has("season") else 0
					var hour_val: float = gm_data["hour"] if gm_data.has("hour") else 0.0
					var season_names: Array = ["🌸 Primavera", "☀️ Verano", "🍂 Otoño", "❄️ Invierno"]
					slots.append({
						"slot": i,
						"date": save_date,
						"day": day_val,
						"population": pop_val,
						"season": season_names[clampi(season_val, 0, 3)],
						"hour": int(hour_val),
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


# ═══ SERIALIZACIÓN ═══

func _collect_game_state() -> Dictionary:
	var data: Dictionary = {}
	# PERF-A3: grab Services once instead of 16 individual lookups
	var svc = get_node_or_null("/root/Services")
	if svc: svc.ensure_ready()
	var main = get_node_or_null("/root/Main")
	
	# 1. World seed + center position
	var world = _get_world()
	if world and "master_seed" in world:
		data["world_seed"] = world.master_seed
		data["world_center"] = {"x": world._center.x, "y": world._center.y, "z": world._center.z}
	else:
		data["world_seed"] = 0
	
	# 2. GameManager
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_method("serialize"):
		data["game_manager"] = _gm.serialize()
	
	# 3. Villagers
	var vm = svc.villager_manager if svc else (main.get_node_or_null("VillagerManager") if main else null)
	if vm and vm.has_method("serialize_all"):
		data["villagers"] = vm.serialize_all()
	
	# 4. Buildings
	var bm = svc.building_manager if svc else (main.get_node_or_null("BuildingManager") if main else null)
	if bm and bm.has_method("serialize"):
		data["buildings"] = bm.serialize()
	
	# 5. EventLog
	var el = get_node_or_null("/root/EventLog")
	if el:
		data["event_log"] = el.serialize()
	
	# 6. Pilas de recursos del suelo
	data["resource_piles"] = _serialize_resource_piles()
	
	# 7-16: Managers via Services o fallback Main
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
	]
	for entry in _managers:
		var key: String = entry[0]
		var node: Node = entry[1] if entry[1] else (main.get_node_or_null(entry[2]) if main else null)
		if node and node.has_method("serialize"):
			data[key] = node.serialize()
	
	return data


func _restore_game_state(data: Dictionary) -> void:
	# PERF-A3: grab Services once
	var svc = get_node_or_null("/root/Services")
	if svc: svc.ensure_ready()
	var main = get_node_or_null("/root/Main")
	
	# 0. Limpiar pilas de recursos que Main._ready() ya spawneó
	if main:
		var piles = main.get_tree().get_nodes_in_group("resource_piles")
		for pile in piles:
			if is_instance_valid(pile):
				pile.queue_free()
	
	# 1. GameManager (restaurar tiempo/recursos ANTES de spawnar entidades)
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_method("deserialize") and data.has("game_manager"):
		_gm.deserialize(data["game_manager"])
	
	# 2. Buildings (antes que villagers para home_building_idx)
	var bm = svc.building_manager if svc else (main.get_node_or_null("BuildingManager") if main else null)
	if bm and bm.has_method("deserialize") and data.has("buildings"):
		bm.deserialize(data["buildings"])
	
	# 3. Villagers (necesitan placed_buildings ya cargados)
	var vm = svc.villager_manager if svc else (main.get_node_or_null("VillagerManager") if main else null)
	if vm and vm.has_method("load_villagers") and data.has("villagers"):
		await vm.load_villagers(data["villagers"])
	
	# 4. EventLog
	var el = get_node_or_null("/root/EventLog")
	if el and data.has("event_log"):
		el.deserialize(data["event_log"])
	
	# 5. Restaurar pilas de recursos del suelo
	if data.has("resource_piles"):
		await get_tree().process_frame
		_restore_resource_piles(data["resource_piles"])
	
	# 6-15: Managers via Services o fallback Main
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
	]
	for entry in _restore_list:
		var key: String = entry[0]
		if not data.has(key): continue
		var node: Node = entry[1] if entry[1] else (main.get_node_or_null(entry[2]) if main else null)
		if node and node.has_method("deserialize"):
			node.deserialize(data[key])
	
	# 16. Forzar game_speed >= 1.0 al cargar (nunca arrancar pausado)
	if _gm and _gm.game_speed <= 0.0:
		_gm.game_speed = 1.0
		Engine.time_scale = 1.0
		if OS.is_debug_build():
			print("[Save] ⏯️ game_speed forzado a 1.0 (estaba pausado)")
	
	if OS.is_debug_build():
		print("[Save] ✅ Estado completo restaurado")


# ═══ RESOURCE PILES (Bug #45 fix) ═══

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
	"""Restaurar pilas de recursos desde datos serializados."""
	var main = get_node_or_null("/root/Main")
	if not main: return
	
	# Diccionario de modelos GLB (mismo que Main._create_pile)
	var model_paths: Dictionary = {
		"wood": "res://assets/resources/wood_pile.glb",
		"stone": "res://assets/resources/stone_pile.glb",
		"berries": "res://assets/resources/berries_pile.glb",
		"apple": "res://assets/resources/apple_pile.glb",
		"cooked_meat": "res://assets/resources/meat_pile.glb",
		"raw_meat": "res://assets/resources/meat_pile.glb",
		"vegetable": "res://assets/resources/vegetable_pile.glb",
		"bread": "res://assets/resources/bread_pile.glb",
	}
	var scale_map: Dictionary = {
		"wood": 1.5, "stone": 1.3,
	}
	var fallback_colors: Dictionary = {
		"wood": Color(0.45, 0.3, 0.15),
		"stone": Color(0.5, 0.5, 0.52),
		"berries": Color(0.4, 0.15, 0.5),
		"apple": Color(0.8, 0.2, 0.15),
		"cooked_meat": Color(0.6, 0.3, 0.15),
		"vegetable": Color(0.3, 0.6, 0.2),
		"bread": Color(0.7, 0.55, 0.3),
	}
	
	for pd in piles_data:
		var pos := Vector3(
			pd.get("position", {}).get("x", 0),
			pd.get("position", {}).get("y", 0),
			pd.get("position", {}).get("z", 0)
		)
		var res_type: String = pd.get("type", "wood")
		var amount: int = pd.get("amount", 1)
		var icon: String = pd.get("icon", "📦")
		
		var pile := Node3D.new()
		pile.name = "Pile_%s_loaded" % res_type
		pile.position = pos
		pile.set_meta("resource_pile", true)
		pile.add_to_group("resource_piles")
		pile.set_meta("resource_type", res_type)
		pile.set_meta("resource_amount", amount)
		pile.set_meta("pile_icon", icon)
		
		# Intentar cargar modelo GLB para TODOS los tipos
		var glb_path: String = model_paths.get(res_type, "")
		var loaded_model: bool = false
		if glb_path != "" and ResourceLoader.exists(glb_path):
			var packed: PackedScene = load(glb_path)
			if packed:
				var model: Node3D = packed.instantiate()
				model.scale = Vector3.ONE * scale_map.get(res_type, 1.2)
				pile.add_child(model)
				loaded_model = true
		
		# Fallback: primitiva con color si no hay GLB
		if not loaded_model:
			var mesh_inst := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = 0.1
			mesh_inst.mesh = mesh
			mesh_inst.position.y = 0.1
			var mat := StandardMaterial3D.new()
			mat.albedo_color = fallback_colors.get(res_type, Color(0.5, 0.4, 0.3))
			mesh_inst.material_override = mat
			pile.add_child(mesh_inst)
		
		var lbl := Label3D.new()
		lbl.name = "Label"
		lbl.text = "%s ×%d" % [icon, amount]
		lbl.position.y = 0.6
		lbl.font_size = 22
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = Color(1, 1, 1, 0.85)
		pile.add_child(lbl)
		
		main.add_child(pile)
	
	if OS.is_debug_build():
		print("[Save] 📦 %d pilas de recursos restauradas" % piles_data.size())


# ═══ MIGRACIÓN DE SAVES ═══

func _migrate_save_data(data: Dictionary, from_version: int) -> void:
	"""Migrar datos de save de versiones anteriores."""
	if from_version < 2:
		# v1 → v2: agregar "water" a recursos si falta
		var gm_data: Dictionary = data.get("game_manager", {})
		var res: Dictionary = gm_data.get("resources", {})
		if not res.has("water"):
			res["water"] = 0
			gm_data["resources"] = res
			data["game_manager"] = gm_data
		if OS.is_debug_build():
			print("[SaveManager] 📦 Migrado v1 → v2: water resource añadido")
	
	data["save_version"] = SAVE_VERSION


# ═══ HELPERS ═══

func _get_world() -> Node:
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator: return svc.world_generator
	var w = get_tree().get_first_node_in_group("world")
	if not w: w = get_node_or_null("/root/Main/WorldGenerator")
	return w

func _get_villager_manager() -> Node:
	var svc = get_node_or_null("/root/Services")
	if svc and svc.villager_manager: return svc.villager_manager
	return get_node_or_null("/root/Main/VillagerManager")

func _get_building_manager() -> Node:
	var svc = get_node_or_null("/root/Services")
	if svc and svc.building_manager: return svc.building_manager
	return get_node_or_null("/root/Main/BuildingManager")
