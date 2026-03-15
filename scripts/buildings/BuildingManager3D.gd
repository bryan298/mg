extends Node3D
## ═══════════════════════════════════════════════════════════
##  BuildingManager3D.gd — Coordinador central de edificios
##  Delega visuales a BuildingVisuals, construcción a
##  ConstructionManager, y UI a BuildingProgressUI.
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")
# DEAD-B3 fix: preload en vez de load() (siempre se necesitan)
const _CMClass = preload("res://scripts/buildings/ConstructionManager.gd")
const _PUIClass = preload("res://scripts/buildings/BuildingProgressUI.gd")
const _IdleStateClass = preload("res://scripts/entities/states/IdleState.gd")
const _PlotVisuals = preload("res://scripts/buildings/PlotVisuals.gd")
const _FoodDB = preload("res://scripts/food/FoodDatabase3D.gd")

var placed_buildings: Array[Dictionary] = []
var construction_sites: Array[Dictionary] = []
var _buildings_by_type: Dictionary = {}  # SCALE-1: {"camp": [b1], "house": [b2,b3], ...}
var _world: Node3D = null
var _gm: Node = null  # Cache GameManager
var _construction: RefCounted = null
var _progress_ui: RefCounted = null
var _ui_timer: float = 0.0

signal building_placed(building: Dictionary)
@warning_ignore("unused_signal")
signal building_destroyed(building: Dictionary)
signal construction_started(site: Dictionary)
@warning_ignore("unused_signal")
signal construction_completed(site: Dictionary)


func _ready() -> void:
	var svc = get_node_or_null("/root/Services")
	if svc:
		svc.ensure_ready()
		_gm = svc.game_manager
	if not _gm: _gm = get_node_or_null("/root/GameManager3D")
	_construction = _CMClass.new(self)
	_progress_ui = _PUIClass.new(self)


func initialize_world_ref() -> void:
	"""Solo obtener referencia al mundo (para cargar partida sin crear campamento)."""
	var svc = get_node_or_null("/root/Services")
	if svc and svc.world_generator:
		_world = svc.world_generator
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	if OS.is_debug_build():
		print("[Build] 🌍 World ref inicializado (sin campamento) — _world=%s" % str(_world != null))


func initialize() -> void:
	"""Llamar DESPUÉS de que el mundo esté completamente generado (solo juego nuevo)."""
	initialize_world_ref()
	
	# Registrar el campamento en la posición correcta
	if _world:
		var center: Vector3 = _world.get_center()
		var tent_x: float = center.x + 4
		var tent_z: float = center.z - 3
		var camp_pos: Vector3 = Vector3(tent_x, _world.get_height(tent_x, tent_z), tent_z)
		_register_camp(camp_pos)


func _process(delta: float) -> void:
	# Actualizar barras de progreso cada 0.5s
	_ui_timer -= delta
	if _ui_timer <= 0.0:
		_ui_timer = 0.5
		_progress_ui.update_all()


## ═══════════════════════════════════════════════════════════
##  CAMPAMENTO
## ═══════════════════════════════════════════════════════════

func _register_camp(pos: Vector3) -> void:
	var data: Dictionary = BD.get_building("camp")
	var building: Dictionary = {
		"type": "camp",
		"position": pos,
		"data": data,
		"active": true,
		"stored": {"wood": 0, "stone": 0, "food": 0},
		"workers": [] as Array,
		"occupants": [] as Array,
		"pantry": {"water": 10, "firewood": 0, "food": 2},
		"node": null,
	}
	placed_buildings.append(building)
	_index_add(building)
	building_placed.emit(building)
	if OS.is_debug_build():
		print("[Build] Campamento registrado")


## ═══════════════════════════════════════════════════════════
##  API — CONSTRUCCIÓN POR FASES
## ═══════════════════════════════════════════════════════════

func place_blueprint(btype: String, pos: Vector3, rot_y: float = 0.0) -> Dictionary:
	return _construction.place_blueprint(btype, pos, rot_y)

func place_house_plot(plot_data: Dictionary) -> Dictionary:
	"""Colocar parcela de casa estilo Manor Lords con valla."""
	var cost: Dictionary = plot_data.get("cost", {"wood": 10, "stone": 5})
	var house_pos: Vector3 = plot_data.get("house_pos", Vector3.ZERO)
	
	# Crear visual de parcela completa (casa + valla)
	var node: Node3D = _PlotVisuals.create_plot(plot_data, _world)
	add_child(node)
	_construction._set_alpha(node, 0.25)
	
	var data: Dictionary = BD.get_building("house")
	var housing_bonus: int = cost.get("housing_bonus", 0)
	var total_housing: int = data.get("provides", {}).get("housing", 4) + housing_bonus
	
	var site: Dictionary = {
		"type": "house",
		"position": house_pos,
		"data": data.duplicate(),
		"construction_state": "delivering",
		"resources_needed": {"wood": cost.get("wood", 10), "stone": cost.get("stone", 5)},
		"resources_delivered": {"wood": 0, "stone": 0},
		"resources_reserved": {"wood": 0, "stone": 0},
		"build_progress": 0.0,
		"builders": [] as Array,
		"haulers": [] as Array,
		"max_builders": 3,
		"node": node,
		"is_plot": true,
		"plot_data": plot_data,
		"housing_total": total_housing,
	}
	
	construction_sites.append(site)
	construction_started.emit(site)
	
	if _gm:
		_gm.game_notification.emit("📐 Parcela de casa (🪵%d 🪨%d) — %d viviendas" % [
				cost.get("wood", 10), cost.get("stone", 5), total_housing], "info")
	
	return site

func deliver_resource(site: Dictionary, res_type: String, amount: int = 1) -> void:
	_construction.deliver_resource(site, res_type, amount)

func add_build_progress(site: Dictionary, amount: float) -> void:
	_construction.add_build_progress(site, amount)

func cancel_construction(site: Dictionary) -> void:
	_construction.cancel_construction(site)

func register_hauler(site: Dictionary, villager) -> void:
	_construction.register_hauler(site, villager)

func unregister_hauler(site: Dictionary, villager) -> void:
	_construction.unregister_hauler(site, villager)

func reserve_resource(site: Dictionary, res_type: String) -> void:
	_construction.reserve_resource(site, res_type)

func unreserve_resource(site: Dictionary, res_type: String) -> void:
	_construction.unreserve_resource(site, res_type)

func set_max_builders(site: Dictionary, new_max: int) -> void:
	_construction.set_max_builders(site, new_max)


## ═══════════════════════════════════════════════════════════
##  API — GESTIÓN DE TRABAJADORES DE EDIFICIOS
## ═══════════════════════════════════════════════════════════

func set_max_workers(building: Dictionary, new_max: int) -> void:
	"""Ajustar el número máximo de trabajadores de un edificio productivo."""
	var data: Dictionary = building.get("data", {})
	var absolute_max: int = data.get("max_workers", data.get("workers", 1))
	new_max = clampi(new_max, 0, absolute_max)
	building["max_workers_override"] = new_max
	
	# Si hay exceso, desasignar
	var current_workers: Array = building.get("workers", [])
	while current_workers.size() > new_max:
		var worker = current_workers.pop_back()
		if is_instance_valid(worker) and worker.is_alive:
			_unassign_single_worker(worker)
	
	# Si hay espacio y se aumentó, intentar asignar uno nuevo
	if current_workers.size() < new_max:
		_try_assign_worker_to_building(building)
	
	var gm_node = _gm
	if gm_node:
		var icon: String = data.get("icon", "🏠")
		var name_str: String = data.get("name", "Edificio")
		if new_max == 0:
			gm_node.game_notification.emit("%s %s: trabajadores pausados" % [icon, name_str], "warning")
		else:
			gm_node.game_notification.emit("%s %s: %d/%d trabajadores" % [icon, name_str, current_workers.size(), new_max], "info")


func _unassign_single_worker(worker) -> void:
	"""Desasignar un único trabajador y mandarlo a idle."""
	worker.job = "idle"
	worker.workplace_ref = {}
	worker.state_timer = 2.0
	# Bug #111 fix: detach_tool() no existe — el método correcto es detach_axe()
	if worker._visual:
		worker._visual.detach_axe()
	var _IdleStateCls = _IdleStateClass
	if _IdleStateCls:
		if worker.current_state and worker.current_state.has_method("exit"):
			worker.current_state.exit()
		worker.state = worker.State.IDLE
		worker.current_state = _IdleStateCls.new(worker)
		worker.current_state.enter()


func _try_assign_worker_to_building(building: Dictionary) -> void:
	"""Intentar asignar un aldeano idle al edificio."""
	_construction.auto_assign_worker(building)


func get_max_workers(building: Dictionary) -> int:
	"""Obtener el máximo de trabajadores actual (override o default)."""
	if building.has("max_workers_override"):
		return building["max_workers_override"]
	var data: Dictionary = building.get("data", {})
	return data.get("workers", 0)


## ═══════════════════════════════════════════════════════════
##  API — CONSTRUCCIÓN INSTANTÁNEA (legacy, camp)
## ═══════════════════════════════════════════════════════════

func place_building(btype: String, pos: Vector3) -> bool:
	var data: Dictionary = BD.get_building(btype)
	if data.is_empty(): return false
	
	var gm = _gm
	if not gm: return false
	
	var cost: Dictionary = data.get("cost", {})
	for res in cost:
		if gm.resources.get(res, 0) < cost[res]:
			gm.game_notification.emit("❌ No hay suficiente %s (necesitas %d)" % [res, cost[res]], "danger")
			return false
	
	for res in cost:
		gm.spend_resource(res, cost[res])
	
	if _world:
		pos.y = _world.get_height(pos.x, pos.z)
	
	var _building: Dictionary = _register_building(btype, pos)
	gm.game_notification.emit("🏗️ %s construido" % data.get("name", btype), "success")
	return true


func _register_building(btype: String, pos: Vector3) -> Dictionary:
	var data: Dictionary = BD.get_building(btype)
	var initial_stored: Dictionary = {"wood": 0, "stone": 0}
	var data_storage: Dictionary = data.get("storage", {})
	for key in data_storage:
		initial_stored[key] = 0
	var building: Dictionary = {
		"type": btype,
		"position": pos,
		"data": data,
		"active": true,
		"stored": initial_stored,
		"workers": [] as Array,
		"occupants": [] as Array,
		"pantry": _make_pantry(btype),
		"node": null,
	}
	
	var node := BuildingVisuals.create_building_visual(btype, pos, data)
	add_child(node)
	building["node"] = node
	
	# Fase 2: inicializar wall_hp para empalizadas
	var wall_hp: int = data.get("provides", {}).get("wall_hp", 0)
	if wall_hp > 0:
		building["wall_hp"] = wall_hp
	
	placed_buildings.append(building)
	_index_add(building)
	building_placed.emit(building)
	if OS.is_debug_build():
		print("[Build] 🏗️ %s construido en (%.0f, %.0f)" % [data.get("name", btype), pos.x, pos.z])
	return building


func _make_pantry(_btype: String) -> Dictionary:
	return {"water": 0, "wood": 0, "food": 0, "reserved_food": 0}


## SCALE-1: Índice por tipo para O(1) lookups
func _index_add(building: Dictionary) -> void:
	var btype: String = building.get("type", "")
	if not _buildings_by_type.has(btype):
		_buildings_by_type[btype] = []
	_buildings_by_type[btype].append(building)

func _index_remove(building: Dictionary) -> void:
	var btype: String = building.get("type", "")
	if _buildings_by_type.has(btype):
		_buildings_by_type[btype].erase(building)
		if _buildings_by_type[btype].is_empty():
			_buildings_by_type.erase(btype)

func _index_rebuild() -> void:
	"""Rebuild completo del índice (para deserialize)."""
	_buildings_by_type.clear()
	for b in placed_buildings:
		_index_add(b)

func get_buildings_of_type(btype: String) -> Array:
	"""O(1) lookup de edificios por tipo."""
	return _buildings_by_type.get(btype, [])

func add_pantry_resource(building: Dictionary, res_type: String, amount: int) -> int:
	"""Añade recursos al inventario local (hasta el límite). Retorna cuánto sobró."""
	if not building.has("pantry"): return amount
	var pantry: Dictionary = building["pantry"]
	var storage_cap: Dictionary = building.get("data", {}).get("storage", {})
	var max_cap: int = storage_cap.get(res_type, 0)
	
	if max_cap <= 0: return amount
	
	var current: int = pantry.get(res_type, 0)
	var space: int = max_cap - current
	
	if space <= 0: return amount
	
	var to_add: int = mini(amount, space)
	pantry[res_type] = current + to_add
	return amount - to_add

func take_pantry_resource(building: Dictionary, res_type: String, amount: int) -> int:
	"""Toma recursos del inventario local. Retorna cuánto logró sacar."""
	if not building.has("pantry"): return 0
	var pantry: Dictionary = building["pantry"]
	var current: int = pantry.get(res_type, 0)
	
	if current <= 0: return 0
	var to_take: int = mini(amount, current)
	pantry[res_type] = current - to_take
	return to_take


## ═══════════════════════════════════════════════════════════
##  QUERIES
## ═══════════════════════════════════════════════════════════

func get_site_needing_resources() -> Dictionary:
	if not _construction: return {}
	return _construction.get_site_needing_resources()

func get_site_needing_builders() -> Dictionary:
	if not _construction: return {}
	return _construction.get_site_needing_builders()

func get_nearest_building(pos: Vector3, btype: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq: float = INF
	var px: float = pos.x
	var pz: float = pos.z
	# SCALE-2: use index when type is specified
	var search_list: Array = _buildings_by_type.get(btype, []) if btype != "" else placed_buildings
	for b in search_list:
		if not b["active"]: continue
		var bpos: Vector3 = b["position"]
		var dx: float = bpos.x - px
		var dz: float = bpos.z - pz
		var d_sq: float = dx * dx + dz * dz
		if d_sq < best_dist_sq:
			best = b
			best_dist_sq = d_sq
	return best

func get_camp_pos() -> Vector3:
	# SCALE-1: O(1) via index
	var camps: Array = _buildings_by_type.get("camp", [])
	for b in camps:
		if b["active"]:
			return b["position"]
	if _world:
		return _world.get_center()
	return Vector3(100, 0, 100)

func has_well() -> bool:
	# SCALE-1: O(1) via index
	var wells: Array = _buildings_by_type.get("well", [])
	for b in wells:
		if b["active"]: return true
	return false

func get_well_pos() -> Vector3:
	# SCALE-1: O(1) via index
	var wells: Array = _buildings_by_type.get("well", [])
	for b in wells:
		if b["active"]:
			return b["position"]
	return Vector3.ZERO

func get_housing_cap() -> int:
	var cap: int = 0
	for b in placed_buildings:
		if not b["active"]: continue
		# Bug #59 fix: usar housing_total del building si existe (parcelas con bonus)
		var building_housing: int = b.get("housing_total", 0)
		if building_housing <= 0:
			building_housing = b["data"].get("provides", {}).get("housing", 0)
		cap += building_housing
	return cap


func get_built_types() -> Array[String]:
	"""Lista de tipos de edificio activos (para desbloqueo de armas)."""
	# SCALE-1: O(1) — keys del índice son los tipos
	var types: Array[String] = []
	for t in _buildings_by_type:
		var arr: Array = _buildings_by_type[t]
		for b in arr:
			if b.get("active", false):
				types.append(t)
				break  # Solo necesitamos saber si hay al menos 1 activo
	return types

func get_building_at(pos: Vector3, max_dist: float = 4.0) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = max_dist
	for b in placed_buildings:
		if not b["active"]: continue
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best

func get_construction_at(pos: Vector3, max_dist: float = 5.0) -> Dictionary:
	"""Buscar sitio de construcción cerca de una posición."""
	var best: Dictionary = {}
	var best_dist: float = max_dist
	for site in construction_sites:
		var d: float = pos.distance_to(site["position"])
		if d < best_dist:
			best = site
			best_dist = d
	return best


func get_all_buildings() -> Array:
	"""Retorna todos los edificios activos para detección de click."""
	var result: Array = []
	for b in placed_buildings:
		if b.get("active", false):
			result.append(b)
	return result


func get_construction_sites() -> Array:
	"""Retorna todos los sitios de construcción activos."""
	return construction_sites


# ═══ DEMOLICIÓN ═══

func demolish_building(building: Dictionary) -> bool:
	"""Demoler un edificio. Devuelve 50% de recursos. No permite demoler camp."""
	if building.is_empty(): return false
	if building.get("type", "") == "camp": return false
	if not building.get("active", false): return false
	
	var btype: String = building.get("type", "")
	var data: Dictionary = building.get("data", {})
	var gm = _gm
	
	# 1. Desasignar workers
	var workers: Array = building.get("workers", [])
	for w in workers:
		if is_instance_valid(w):
			_unassign_single_worker(w)
	building["workers"] = []
	
	# 2. Reubicar aldeanos que viven aquí
	var vm_ref = _construction._vm if _construction else get_node_or_null("/root/Main/VillagerManager")
	if vm_ref:
		for v in vm_ref.villagers:
			if not is_instance_valid(v) or not v.is_alive: continue
			if v.home_ref == building:
				# BUG-E1 fix: si estaban durmiendo, hacerlos visibles
				v._set_visible(true)
				# Forzar salida de estado actual (puede ser SleepingState)
				if v.current_state and v.current_state.has_method("exit"):
					v.current_state.exit()
				v.home_ref = {}
				v.home_pos = vm_ref._camp_pos
				v.state_timer = 1.0
				v.state = v.State.IDLE
				v.current_state = _IdleStateClass.new(v)
				v.current_state.enter()
				# Buscar alternative housing
				for b in placed_buildings:
					if not b["active"]: continue
					if b == building: continue  # No re-asignar al edificio demolido
					if b["type"] in ["camp", "hut", "house", "stone_house"]:
						var cap: int = b["data"].get("provides", {}).get("housing", 0)
						var occupants: Array = b.get("occupants", [])
						if occupants.size() < cap:
							v.home_ref = b
							v.home_pos = b["position"]
							occupants.append(v)
							b["occupants"] = occupants
							break
	
	# 3. Soltar recursos ALMACENADOS como pilas en el suelo
	var pos: Vector3 = building.get("position", Vector3.ZERO)
	var stored: Dictionary = building.get("stored", {})
	var dropped_str: String = ""
	for res_key in stored:
		var amount: int = stored[res_key]
		if amount <= 0: continue
		_spawn_dropped_pile(pos, res_key, amount)
		dropped_str += " %s×%d" % [res_key, amount]
	
	# 4. Devolver 50% de recursos de CONSTRUCCIÓN
	var cost: Dictionary = data.get("cost", {})
	var refund_str: String = ""
	for res in cost:
		var refund: int = int(cost[res] * 0.5)
		if refund > 0:
			_spawn_dropped_pile(pos, res, refund)
			refund_str += " %s×%d" % [res, refund]
	
	# 5. Destruir nodo visual
	var visual: Node3D = building.get("node", null)
	if is_instance_valid(visual):
		visual.queue_free()
	
	# 6. Marcar como inactivo y remover de la lista + índice
	building["active"] = false
	_index_remove(building)
	placed_buildings.erase(building)
	
	# 7. Recalcular recursos globales
	if gm:
		gm.recalc_resources()
	
	# 8. Notificar
	var icon: String = data.get("icon", "🏠")
	var name_str: String = data.get("name", "Edificio")
	var notify_parts: Array[String] = []
	if dropped_str != "":
		notify_parts.append("📦 Recursos al suelo:%s" % dropped_str)
	if refund_str != "":
		notify_parts.append("♻️ Materiales:%s" % refund_str)
	if gm:
		gm.game_notification.emit("🗑️ %s %s demolido" % [icon, name_str], "warning")
		for part in notify_parts:
			gm.game_notification.emit(part, "info")
	
	if OS.is_debug_build():
		print("[Edificios] 🗑️ Demolido: %s en %s | almacenado:%s | refund:%s" % [
			btype, building.get("position", Vector3.ZERO), dropped_str, refund_str])
	
	return true


func _spawn_dropped_pile(pos: Vector3, res_type: String, amount: int) -> void:
	"""Crear pila de recursos en el suelo (al demoler edificio)."""
	if amount <= 0: return
	var main_node = get_node_or_null("/root/Main")
	if not main_node: return
	
	var FOOD_TYPES: Array[String] = [
		"food", "berries", "apple", "cooked_meat", "vegetable", "bread",
		"raw_meat", "fish", "raw_wolf_meat", "stew", "smoked_meat"
	]
	
	var icon: String = "📦"
	var fallback_color: Color = Color(0.5, 0.4, 0.3)
	var model_path: String = ""
	match res_type:
		"wood":
			icon = "🪵"
			model_path = "res://assets/resources/wood_pile.glb"
			fallback_color = Color(0.45, 0.3, 0.15)
		"stone":
			icon = "🪨"
			model_path = "res://assets/resources/stone_pile.glb"
			fallback_color = Color(0.5, 0.5, 0.52)
		"gold":
			icon = "💰"
			fallback_color = Color(0.8, 0.7, 0.2)
		_:
			if res_type in FOOD_TYPES:
				if _FoodDB:
					var fdata: Dictionary = _FoodDB.get_food(res_type)
					icon = fdata.get("icon", "🍖")
				fallback_color = Color(0.6, 0.35, 0.2)
	
	var pile := Node3D.new()
	pile.name = "Pile_%s_dropped" % res_type
	pile.position = pos + Vector3(randf_range(-2.0, 2.0), 0, randf_range(-2.0, 2.0))
	
	pile.set_meta("resource_pile", true)
	pile.add_to_group("resource_piles")
	pile.set_meta("resource_type", res_type)
	pile.set_meta("resource_amount", amount)
	pile.set_meta("pile_icon", icon)
	
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			model.scale = Vector3.ONE * 1.0
			if res_type == "stone": model.scale = Vector3.ONE * 0.8
			pile.add_child(model)
	else:
		var mesh_inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.3, 0.15, 0.2)
		mesh_inst.mesh = mesh
		mesh_inst.position.y = 0.075
		var mat := StandardMaterial3D.new()
		mat.albedo_color = fallback_color
		mesh_inst.material_override = mat
		pile.add_child(mesh_inst)
	
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "%s ×%d" % [icon, amount]
	lbl.position.y = 0.5
	lbl.font_size = 20
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.85)
	pile.add_child(lbl)
	
	main_node.add_child(pile)
	pile.set_meta("spawn_time", Time.get_ticks_msec() / 1000.0)
	# Invalidar cache de pilas para que los villagers las detecten
	VillagerWork.pile_version += 1


# ═══ Serialización (Save/Load) ═══

func serialize() -> Dictionary:
	var buildings_data: Array = []
	for b in placed_buildings:
		# Bug #113 fix: los caminos se serializan en RoadPlacement, no aquí
		if b.get("type", "") == "road": continue
		var bd_entry: Dictionary = {
			"type": b["type"],
			"position": {"x": b["position"].x, "y": b["position"].y, "z": b["position"].z},
			"rotation_y": b.get("rotation_y", 0.0),
			"active": b["active"],
			"stored": b.get("stored", {}).duplicate(),
			"pantry": b.get("pantry", {}).duplicate(),
		}
		# Bug #84 fix: guardar housing_total con bonus de parcela incluido
		var housing: int = b.get("housing_total", b.get("data", {}).get("provides", {}).get("housing", 0))
		if housing > 0:
			bd_entry["housing_total"] = housing
		# Bug #54 fix: guardar override de trabajadores
		if b.has("max_workers_override"):
			bd_entry["max_workers_override"] = b["max_workers_override"]
		# Fase 2: guardar wall_hp de empalizadas
		if b.has("wall_hp"):
			bd_entry["wall_hp"] = b["wall_hp"]
		# Guardia nocturna (torre vigía)
		if b.get("night_guard", false):
			bd_entry["night_guard"] = true
		buildings_data.append(bd_entry)
	
	var sites_data: Array = []
	for s in construction_sites:
		var site_entry: Dictionary = {
			"type": s["type"],
			"position": {"x": s["position"].x, "y": s["position"].y, "z": s["position"].z},
			"rotation_y": s.get("rotation_y", 0.0),
			"build_progress": s.get("build_progress", 0.0),
			"resources_delivered": s.get("resources_delivered", {}).duplicate(),
			"resources_needed": s.get("resources_needed", {}).duplicate(),
			"construction_state": s.get("construction_state", "delivering"),
			"max_builders": s.get("max_builders", 3),
		}
		# Bug #98 fix: guardar housing_total de parcela en sitios de construcción
		if s.has("housing_total") and s["housing_total"] > 0:
			site_entry["housing_total"] = s["housing_total"]
		sites_data.append(site_entry)
	
	return {
		"placed_buildings": buildings_data,
		"construction_sites": sites_data,
	}


func deserialize(data: Dictionary) -> void:
	# ── Limpiar nodos visuales existentes ANTES de restaurar ──
	for b in placed_buildings:
		var node = b.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	for s in construction_sites:
		var node = s.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	
	placed_buildings.clear()
	construction_sites.clear()
	
	# Obtener referencia al mundo para recalcular alturas
	if not _world:
		_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	var buildings_data: Array = data.get("placed_buildings", [])
	
	for bd in buildings_data:
		var pos_d: Dictionary = bd.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", 0), pos_d.get("y", 0), pos_d.get("z", 0))
		
		# Recalcular Y del terreno (el terreno regenerado puede variar)
		if _world and _world.has_method("get_height"):
			var terrain_y: float = _world.get_height(pos.x, pos.z)
			if is_finite(terrain_y):
				pos.y = terrain_y
		
		var btype: String = bd.get("type", "camp")
		# Bug #113 fix: roads se restauran via RoadPlacement.deserialize()
		if btype == "road": continue
		var bdata: Dictionary = BD.get_building(btype)
		# Bug #16 fix: restaurar housing_total si fue guardado
		var final_bdata: Dictionary = bdata.duplicate(true)
		if bd.has("housing_total") and bd["housing_total"] > 0:
			if not final_bdata.has("provides"):
				final_bdata["provides"] = {}
			final_bdata["provides"]["housing"] = bd["housing_total"]
		
		var building: Dictionary = {
			"type": btype,
			"position": pos,
			"data": final_bdata,
			"active": bd.get("active", true),
			"stored": bd.get("stored", {"wood": 0, "stone": 0}),
			"workers": [] as Array,
			"occupants": [] as Array,
			"pantry": bd.get("pantry", _make_pantry(btype)),
			"node": null,
			"rotation_y": bd.get("rotation_y", 0.0), # Bug #74 fix
		}
		
		# Crear visual para edificios NO-camp (camp no tiene visual)
		if btype != "camp":
			var node := BuildingVisuals.create_building_visual(btype, pos, bdata)
			node.rotation.y = bd.get("rotation_y", 0.0) # Bug #74 fix: restaurar rotación
			add_child(node)
			building["node"] = node
		
		# Bug #54 fix: restaurar override de trabajadores
		if bd.has("max_workers_override"):
			building["max_workers_override"] = bd["max_workers_override"]
		
		# Bug #59: preservar housing_total para parcelas con bonus
		if bd.has("housing_total"):
			building["housing_total"] = bd["housing_total"]
		
		# Fase 2: restaurar wall_hp de empalizadas
		if bd.has("wall_hp"):
			building["wall_hp"] = bd["wall_hp"]
		
		# Guardia nocturna (torre vigía)
		if bd.get("night_guard", false):
			building["night_guard"] = true
		
		placed_buildings.append(building)
		building_placed.emit(building)
	
	# SCALE-1: rebuild index after loading all buildings
	_index_rebuild()
	
	# ── Restaurar sitios de construcción ──
	var sites_data: Array = data.get("construction_sites", [])
	for sd in sites_data:
		var pos_d: Dictionary = sd.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", 0), pos_d.get("y", 0), pos_d.get("z", 0))
		
		if _world and _world.has_method("get_height"):
			var terrain_y: float = _world.get_height(pos.x, pos.z)
			if is_finite(terrain_y):
				pos.y = terrain_y
		
		var btype: String = sd.get("type", "house")
		var bdata: Dictionary = BD.get_building(btype)
		var site: Dictionary = {
			"type": btype,
			"position": pos,
			"data": bdata,
			"build_progress": sd.get("build_progress", 0.0),
			"resources_delivered": sd.get("resources_delivered", {}),
			"resources_needed": sd.get("resources_needed", bdata.get("cost", {}).duplicate()),
			"resources_reserved": {}, # Bug #52 fix: inicializar reservas
			"construction_state": sd.get("construction_state", "delivering"),
			"max_builders": sd.get("max_builders", 3),
			"builders": [] as Array,
			"haulers": [] as Array, # Bug #52 fix: inicializar haulers
			"node": null,
			"housing_total": sd.get("housing_total", 0), # Bug #98 fix: restaurar housing de parcela
		}
		# Inicializar reservas en 0 para cada recurso necesario
		for res in site["resources_needed"]:
			site["resources_reserved"][res] = 0
		
		# Bug #56 fix: crear visual de construcción directamente con BuildingVisuals
		var node := BuildingVisuals.create_building_visual(btype, pos, bdata)
		if sd.has("rotation_y"):
			node.rotation.y = sd["rotation_y"]
		add_child(node)
		site["node"] = node
		
		# Aplicar transparencia según progreso
		var c_state: String = site["construction_state"]
		if c_state == "delivering":
			# Calcular alpha basado en recursos entregados
			var total_needed: int = 0
			var total_delivered: int = 0
			var needed: Dictionary = site["resources_needed"]
			var delivered: Dictionary = site["resources_delivered"]
			for res in needed:
				total_needed += needed[res]
				total_delivered += mini(delivered.get(res, 0), needed[res])
			var ratio: float = float(total_delivered) / float(maxi(total_needed, 1))
			var alpha: float = lerpf(0.25, 0.5, ratio)
			if _construction:
				_construction._set_alpha(node, alpha)
		# Bug #85 fix: elif estaba indentado dentro del if delivering
		elif c_state == "building":
			var alpha: float = lerpf(0.5, 1.0, site["build_progress"])
			if _construction:
				_construction._set_alpha(node, alpha)
				BuildingVisuals.add_scaffolding(node)
		
		construction_sites.append(site)
		construction_started.emit(site)
	
	if OS.is_debug_build():
		print("[Build] Deserializado: %d edificios, %d sitios" % [placed_buildings.size(), construction_sites.size()])
