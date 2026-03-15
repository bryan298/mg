extends RefCounted
## ═══════════════════════════════════════════════════════════
##  ConstructionManager.gd — Lógica de construcción por fases
##  blueprint → delivering → building → complete
## ═══════════════════════════════════════════════════════════

var bm: Node3D # Referencia al BuildingManager


func _init(building_manager: Node3D) -> void:
	bm = building_manager


## Función genérica de transparencia que funciona para todo (casa, parcela, valla)
func _set_alpha(node: Node3D, alpha: float) -> void:
	if not node: return
	_recursive_alpha(node, alpha)

func _recursive_alpha(node: Node, alpha: float) -> void:
	if node is MeshInstance3D:
		var mat: StandardMaterial3D = node.material_override
		if mat:
			if alpha >= 0.99:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mat.albedo_color.a = 1.0
			else:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = alpha
	for child in node.get_children():
		_recursive_alpha(child, alpha)


## ═══════════════════════════════════════════════════════════
##  COLOCAR BLUEPRINT
## ═══════════════════════════════════════════════════════════

func place_blueprint(btype: String, pos: Vector3, rot_y: float = 0.0) -> Dictionary:
	"""Colocar plano transparente — NO consume recursos todavía."""
	var data: Dictionary = BuildingData3D.get_building(btype)
	if data.is_empty(): return {}
	
	# Validar límite máximo de edificios
	var max_count: int = data.get("max_count", 0)
	if max_count > 0:
		var current_count: int = _count_buildings(btype)
		if current_count >= max_count:
			var gm_limit = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
			if gm_limit:
				gm_limit.game_notification.emit("⛔ Máximo %d %s permitidos" % [max_count, data.get("name", btype)], "warning")
			return {}
	
	if bm._world:
		pos.y = bm._world.get_height(pos.x, pos.z)
	
	# Crear visual TRANSPARENTE (blueprint)
	var node := BuildingVisuals.create_building_visual(btype, pos, data)
	node.rotation.y = rot_y
	bm.add_child(node)
	BuildingVisuals.set_transparency(node, 0.25)
	
	var site: Dictionary = {
		"type": btype,
		"position": pos,
		"data": data,
		"construction_state": "delivering",
		"resources_needed": data.get("cost", {}).duplicate(),
		"resources_delivered": {},
		"resources_reserved": {}, # Recursos "en tránsito" por haulers
		"build_progress": 0.0,
		"builders": [] as Array,
		"haulers": [] as Array, # Aldeanos transportando materiales
		"max_builders": 3, # Máx constructores/haulers (ajustable por el jugador)
		"node": node,
		"rotation_y": rot_y,
	}
	
	# Inicializar delivered en 0
	for res in site["resources_needed"]:
		site["resources_delivered"][res] = 0
		site["resources_reserved"][res] = 0
	
	bm.construction_sites.append(site)
	bm.construction_started.emit(site)
	
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	if gm:
		var cost_str: String = ""
		var icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
		for res in site["resources_needed"]:
			cost_str += "%s%d " % [icons.get(res, res), site["resources_needed"][res]]
		gm.game_notification.emit("📐 Plano de %s colocado — necesita %s" % [data.get("name", btype), cost_str], "info")
	
	if OS.is_debug_build():
		print("[Build] Blueprint: %s en (%.0f, %.0f)" % [data.get("name", btype), pos.x, pos.z])
	return site


## ═══════════════════════════════════════════════════════════
##  ENTREGAR RECURSOS
## ═══════════════════════════════════════════════════════════

func deliver_resource(site: Dictionary, res_type: String, amount: int = 1) -> void:
	"""Un aldeano entrega un recurso al sitio de construcción."""
	if site.is_empty(): return
	if site.get("construction_state", "") == "complete": return
	
	var delivered: Dictionary = site.get("resources_delivered", {})
	var needed: Dictionary = site.get("resources_needed", {})
	
	delivered[res_type] = delivered.get(res_type, 0) + amount
	site["resources_delivered"] = delivered
	
	# Actualizar transparencia visual: más recursos = más opaco
	var total_needed: int = 0
	var total_delivered: int = 0
	for res in needed:
		total_needed += needed[res]
		total_delivered += mini(delivered.get(res, 0), needed[res])
	
	if total_needed > 0:
		var ratio: float = float(total_delivered) / float(total_needed)
		var alpha: float = lerpf(0.25, 0.5, ratio)
		_set_alpha(site.get("node"), alpha)
	
	# Verificar si todos los recursos fueron entregados
	var all_delivered: bool = true
	for res in needed:
		if delivered.get(res, 0) < needed[res]:
			all_delivered = false
			break
	
	if all_delivered:
		site["construction_state"] = "building"
		if OS.is_debug_build():
			print("[Build] 🔨 %s — todos recursos entregados, fase: BUILDING" % site["data"].get("name", site["type"]))
		# Agregar andamios
		var node: Node3D = site.get("node")
		if node:
			BuildingVisuals.add_scaffolding(node)
		
		var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
		if gm:
			gm.game_notification.emit("🔨 %s — recursos completos, iniciando construcción" % site["data"].get("name", site["type"]), "success")


## ═══════════════════════════════════════════════════════════
##  PROGRESO DE CONSTRUCCIÓN
## ═══════════════════════════════════════════════════════════

func add_build_progress(site: Dictionary, amount: float) -> void:
	"""Agregar progreso de construcción (0.0 a 1.0)."""
	if site.is_empty(): return
	if site.get("construction_state", "") != "building": return
	
	site["build_progress"] = clampf(site.get("build_progress", 0.0) + amount, 0.0, 1.0)
	
	var alpha: float = lerpf(0.5, 1.0, site["build_progress"])
	_set_alpha(site.get("node"), alpha)
	
	if site["build_progress"] >= 0.99:
		_complete_construction(site)


func _complete_construction(site: Dictionary) -> void:
	"""Convertir sitio de construcción en edificio funcional."""
	site["construction_state"] = "complete"
	
	# Quitar andamios, barra de progreso, y hacer opaco
	var node: Node3D = site.get("node")
	if node:
		BuildingVisuals.remove_scaffolding(node)
		var progress_ui = node.get_node_or_null("ProgressUI")
		if progress_ui:
			progress_ui.queue_free()
	_set_alpha(node, 1.0)
	
	# Registrar como edificio funcional
	# Transferir housing_total de parcela si existe (Bug #16 fix)
	var final_data: Dictionary = site["data"].duplicate(true)
	if site.has("housing_total") and site["housing_total"] > 0:
		if not final_data.has("provides"):
			final_data["provides"] = {}
		final_data["provides"]["housing"] = site["housing_total"]
	
	# Inicializar stored desde las keys de storage del BuildingData
	var init_stored: Dictionary = {}
	var storage_def: Dictionary = final_data.get("storage", {})
	for key in storage_def:
		init_stored[key] = 0
	if init_stored.is_empty():
		init_stored = {"wood": 0, "stone": 0}  # fallback
	
	var building: Dictionary = {
		"type": site["type"],
		"position": site["position"],
		"data": final_data,
		"active": true,
		"stored": init_stored,
		"workers": [] as Array,
		"occupants": [] as Array,
		"pantry": bm._make_pantry(site["type"]),
		"node": node,
		"rotation_y": site.get("rotation_y", 0.0),
		"work_center": site["position"], # Centro de trabajo (reubicable)
	}
	# Bug #96 fix: copiar housing_total de la parcela para que get_housing_cap() funcione sin save/load
	if site.has("housing_total") and site["housing_total"] > 0:
		building["housing_total"] = site["housing_total"]
	bm.placed_buildings.append(building)
	bm.building_placed.emit(building)
	
	site["builders"] = []
	bm.construction_sites.erase(site)
	bm.construction_completed.emit(site)
	
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	var data: Dictionary = site["data"]
	var provides: Dictionary = final_data.get("provides", {})
	if provides.has("housing") and gm:
		gm.game_notification.emit("🏠 +%d viviendas disponibles" % provides["housing"], "success")
	if provides.has("water") and gm:
		gm.game_notification.emit("🪣 Pozo construido — agua fresca disponible", "success")
	
	# Granero: notificación (storage ya viene de BuildingData)
	if provides.has("food_storage") and gm:
		var bonus_cap: int = provides["food_storage"]
		gm.game_notification.emit("🌾 Granero: +%d almacenamiento de comida" % bonus_cap, "success")
	
	# Almacén: notificación (storage ya viene de BuildingData)
	if provides.has("storage") and gm:
		var storage_bonus: int = provides["storage"]
		gm.game_notification.emit("📦 Almacén: +%d capacidad de materiales" % storage_bonus, "success")
	
	if gm:
		gm.game_notification.emit("✅ %s terminado" % data.get("name", site["type"]), "success")
	
	if OS.is_debug_build():
		print("[Build] ✅ %s COMPLETO en (%.0f, %.0f) active=%s" % [
			data.get("name", site["type"]), site["position"].x, site["position"].z, str(building["active"])])
	
	# Auto-asignar trabajador si el edificio requiere workers
	var workers_needed: int = final_data.get("workers", 0)
	if workers_needed > 0 and final_data.has("job_type"):
		if OS.is_debug_build():
			print("[Build] 👷 %s requiere %d %s — buscando aldeano..." % [
				data.get("name", site["type"]), workers_needed, final_data["job_type"]])
		auto_assign_worker(building)


## ═══════════════════════════════════════════════════════════
##  CANCELAR CONSTRUCCIÓN
## ═══════════════════════════════════════════════════════════

func cancel_construction(site: Dictionary) -> void:
	"""Cancelar construcción y devolver recursos entregados."""
	if site.is_empty(): return
	
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	
	# Devolver recursos ya entregados (usando add_resource para respetar caps)
	var delivered: Dictionary = site.get("resources_delivered", {})
	for res in delivered:
		var amount: int = delivered.get(res, 0)
		if amount > 0 and gm:
			gm.add_resource(res, amount)
	
	# Desregistrar constructores (Zombies Fix)
	# Bug #7 fix: iterar sobre copia para evitar crash si exit() modifica el array original
	var idle_state_class = load("res://scripts/entities/states/IdleState.gd")
	for worker_list in [site.get("builders", []).duplicate(), site.get("haulers", []).duplicate()]:
		for v in worker_list:
			if is_instance_valid(v) and v.is_alive and v.has_method("_change_state"):
				if v.current_state and v.current_state.has_method("exit"):
					v.current_state.exit()
				v.state = v.State.IDLE
				v.current_state = idle_state_class.new(v)
				v.current_state.enter()
				v.state_timer = 2.0
				
	site["builders"] = []
	site["haulers"] = []
	site["construction_state"] = "cancelled"
	
	# Quitar visual
	var node: Node3D = site.get("node")
	if node:
		node.queue_free()
	
	bm.construction_sites.erase(site)
	
	if gm:
		var data: Dictionary = site.get("data", {})
		gm.game_notification.emit("🚫 %s cancelado — recursos devueltos" % data.get("name", site.get("type", "")), "warning")


## ═══════════════════════════════════════════════════════════
##  QUERIES
## ═══════════════════════════════════════════════════════════

func get_site_needing_resources() -> Dictionary:
	"""Encuentra el MEJOR sitio para entregar recursos.
	Prioriza: (1) sitios más cerca de completarse, (2) que tengan recursos disponibles."""
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	if not gm: return {}
	
	var best_site: Dictionary = {}
	var best_score: float = -1.0
	
	for site in bm.construction_sites:
		if site.get("construction_state", "") != "delivering": continue
		var max_w: int = site.get("max_builders", 3)
		if max_w <= 0: continue # Pausado por el jugador
		
		# Limpiar haulers inválidos Y verificar que realmente están construyendo
		var haulers: Array = site.get("haulers", [])
		var valid_haulers: Array = []
		for h in haulers:
			if not is_instance_valid(h) or not h.is_alive:
				continue
			# CRITICAL: verificar que el hauler REALMENTE está en ConstructionState
			# Si no, es un hauler fantasma — quitarlo
			if h.current_state and h.current_state is ConstructionState:
				valid_haulers.append(h)
			# Si no está en ConstructionState, es un zombie — no lo añadimos
		site["haulers"] = valid_haulers
		
		# Respetar max_builders del sitio
		if valid_haulers.size() >= max_w:
			continue
		
		# SAFETY: limpiar reservas fantasma si no hay haulers reales
		# Las reservas solo existen mientras un hauler carga un recurso
		if valid_haulers.is_empty():
			var phantom_reserved: Dictionary = site.get("resources_reserved", {})
			var has_phantom_reserve: bool = false
			for res in phantom_reserved:
				if phantom_reserved[res] > 0:
					has_phantom_reserve = true
					break
			if has_phantom_reserve:
				for res in phantom_reserved:
					phantom_reserved[res] = 0
				site["resources_reserved"] = phantom_reserved
		
		var needed: Dictionary = site.get("resources_needed", {})
		var delivered: Dictionary = site.get("resources_delivered", {})
		var reserved: Dictionary = site.get("resources_reserved", {})
		
		# ── Verificar que hay AL MENOS un recurso disponible para entregar ──
		var has_deliverable: bool = false
		var total_needed: int = 0
		var total_fulfilled: int = 0
		
		for res in needed:
			var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
			total_needed += needed[res]
			total_fulfilled += mini(delivered.get(res, 0), needed[res])
			if still_needed > 0 and gm.resources.get(res, 0) > 0:
				has_deliverable = true
		
		# Si NO hay recursos disponibles para este sitio, SALTARLO
		if not has_deliverable:
			continue
		
		# ── Calcular puntuación: más cerca de completarse = mayor prioridad ──
		# ratio = % de recursos ya entregados (0.0 a 1.0)
		var completion_ratio: float = float(total_fulfilled) / float(maxi(total_needed, 1))
		# Bonus: si solo le falta un tipo de recurso, priorizar aún más
		var types_still_needed: int = 0
		for res in needed:
			if needed[res] - delivered.get(res, 0) > 0:
				types_still_needed += 1
		var focus_bonus: float = 0.0
		if types_still_needed == 1:
			focus_bonus = 0.3 # Solo le falta un tipo → casi listo
		
		var score: float = completion_ratio + focus_bonus
		
		if score > best_score:
			best_score = score
			best_site = site
	
	return best_site


func get_site_needing_builders() -> Dictionary:
	for site in bm.construction_sites:
		if site.get("construction_state", "") == "building":
			var max_w: int = site.get("max_builders", 3)
			if max_w <= 0: continue # Pausado por el jugador
			
			var builders: Array = site.get("builders", [])
			var valid: Array = []
			for b in builders:
				if is_instance_valid(b) and b.is_alive:
					# Verificar que realmente está construyendo
					if b.current_state and b.current_state is ConstructionState:
						valid.append(b)
			site["builders"] = valid
			if valid.size() < max_w:
				return site
	return {}


## ═══════════════════════════════════════════════════════════
##  AJUSTAR CONSTRUCTORES (UI del jugador)
## ═══════════════════════════════════════════════════════════

func set_max_builders(site: Dictionary, new_max: int) -> void:
	"""Cambiar el límite de constructores/haulers de un sitio (0-3)."""
	new_max = clampi(new_max, 0, 3)
	var old_max: int = site.get("max_builders", 3)
	site["max_builders"] = new_max
	
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	
	if new_max < old_max:
		# Quitar trabajadores excedentes
		_remove_excess_workers(site, new_max)
	
	if gm:
		var data: Dictionary = site.get("data", {})
		var name: String = data.get("name", site.get("type", "?"))
		if new_max == 0:
			gm.game_notification.emit("⏸️ %s — construcción pausada" % name, "warning")
		else:
			gm.game_notification.emit("👷 %s — %d constructor(es) asignados" % [name, new_max], "info")


func _remove_excess_workers(site: Dictionary, max_allowed: int) -> void:
	"""Quitar trabajadores que excedan el nuevo máximo. Devolver materiales."""
	var idle_state_class = load("res://scripts/entities/states/IdleState.gd")
	
	# ── Quitar haulers excedentes ──
	var haulers: Array = site.get("haulers", [])
	var valid_haulers: Array = []
	for h_v in haulers:
		if is_instance_valid(h_v) and h_v.is_alive:
			valid_haulers.append(h_v)
	site["haulers"] = valid_haulers
	
	while valid_haulers.size() > max_allowed:
		var worker = valid_haulers.pop_back()
		_kick_worker(worker, site, idle_state_class)
	site["haulers"] = valid_haulers
	
	# ── Quitar builders excedentes ──
	var builders: Array = site.get("builders", [])
	var valid_builders: Array = []
	for b_v in builders:
		if is_instance_valid(b_v) and b_v.is_alive:
			valid_builders.append(b_v)
	
	while valid_builders.size() > max_allowed:
		var worker = valid_builders.pop_back()
		_kick_worker(worker, site, idle_state_class)
	site["builders"] = valid_builders


func _kick_worker(worker, _site: Dictionary, idle_cls) -> void:
	"""Sacar un trabajador de la construcción. Devolver material si cargaba."""
	if not is_instance_valid(worker): return
	if not worker.is_alive: return
	
	# Si tiene un ConstructionState activo, forzar exit para devolver recursos
	if worker.current_state and worker.current_state is ConstructionState:
		worker.current_state.exit()
	
	# Cambiar a Idle
	worker.state = worker.State.IDLE
	worker.current_state = idle_cls.new(worker)
	worker.current_state.enter()
	worker._state_time = 0.0
	worker.state_timer = randf_range(3.0, 8.0) # No volver inmediatamente a construir
	
	var gm = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	if gm:
		gm.game_notification.emit("👷 %s deja la construcción" % worker.villager_name, "info")


func register_hauler(site: Dictionary, villager) -> void:
	"""Registrar un aldeano como hauler de este sitio."""
	var haulers: Array = site.get("haulers", [])
	if villager not in haulers:
		haulers.append(villager)
		site["haulers"] = haulers


func unregister_hauler(site: Dictionary, villager) -> void:
	"""Desregistrar un hauler al terminar o cancelar."""
	var haulers: Array = site.get("haulers", [])
	if villager in haulers:
		haulers.erase(villager)


func reserve_resource(site: Dictionary, res_type: String) -> void:
	"""Reservar 1 unidad de recurso (en tránsito, no entregado aún)."""
	var reserved: Dictionary = site.get("resources_reserved", {})
	reserved[res_type] = reserved.get(res_type, 0) + 1
	site["resources_reserved"] = reserved


func unreserve_resource(site: Dictionary, res_type: String) -> void:
	"""Cancelar reserva (si el hauler canceló o murió)."""
	var reserved: Dictionary = site.get("resources_reserved", {})
	reserved[res_type] = maxi(reserved.get(res_type, 0) - 1, 0)
	site["resources_reserved"] = reserved


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

func _count_buildings(btype: String) -> int:
	"""Contar edificios activos + en construcción de un tipo."""
	var count: int = 0
	for b in bm.placed_buildings:
		if b.get("type", "") == btype and b.get("active", false):
			count += 1
	for s in bm.construction_sites:
		if s.get("type", "") == btype:
			count += 1
	return count


func auto_assign_worker(building: Dictionary) -> void:
	"""Asignar automáticamente un aldeano idle como trabajador del edificio."""
	var vm = (bm.get_node_or_null("/root/Services").villager_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/Main/VillagerManager"))
	if not vm: return
	
	var data: Dictionary = building.get("data", {})
	var job_type: String = data.get("job_type", "")
	# Respetar override del jugador (puede ser 0 = pausado)
	var max_workers: int
	if building.has("max_workers_override"):
		max_workers = building["max_workers_override"]
	else:
		max_workers = data.get("workers", 1)
	var building_name: String = data.get("name", building.get("type", "edificio"))
	var building_icon: String = data.get("icon", "🏠")
	
	if job_type.is_empty(): return
	
	# ¿Ya tiene suficientes trabajadores?
	var current_workers: Array = building.get("workers", [])
	if current_workers.size() >= max_workers: return
	
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.job != "idle": continue
		if v.needs.age_category != "adult": continue
		
		v.job = job_type
		v.workplace_ref = building
		current_workers.append(v)
		
		if OS.is_debug_build():
			print("[Build] 👷 %s asignado como %s (workplace active=%s pos=%s)" % [
				v.villager_name, job_type, str(building.get("active", "?")), str(building["position"])])
		
		# Adjuntar herramienta visual según el trabajo
		if v._visual:
			match job_type:
				"lumberjack":
					v._visual.attach_axe()
				"watchman":
					pass  # El WatchmanState equipa el arco al subir a la torre
		
		var gm_node = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
		if gm_node:
			gm_node.game_notification.emit("%s %s asignado como %s" % [building_icon, v.villager_name, building_name], "success")
		return
	
	# No hay aldeanos disponibles
	var gm_warn = (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else (bm.get_node_or_null("/root/Services").game_manager if bm.get_node_or_null("/root/Services") else bm.get_node_or_null("/root/GameManager3D")))
	if gm_warn:
		gm_warn.game_notification.emit("⚠️ No hay aldeanos disponibles para %s" % building_name, "warning")
	
	# GAME-6 fix: programar re-check en 30s para cuando un aldeano quede libre
	if bm.is_inside_tree():
		var retry_building: Dictionary = building  # Captura para lambda
		bm.get_tree().create_timer(30.0).timeout.connect(func():
			if retry_building.get("active", false):
				var w: Array = retry_building.get("workers", [])
				# Limpiar workers inválidos
				var valid: Array = []
				for wk in w:
					if is_instance_valid(wk) and wk.is_alive:
						valid.append(wk)
				retry_building["workers"] = valid
				if valid.size() < max_workers:
					auto_assign_worker(retry_building)
		)


func find_nearest_storehouse(pos: Vector3) -> Dictionary:
	"""Encontrar el almacén más cercano con espacio para madera."""
	var best: Dictionary = {}
	var best_dist: float = 999.0
	for b in bm.placed_buildings:
		if b.get("type", "") != "storehouse" or not b.get("active", false): continue
		var stored_wood: int = b.get("stored", {}).get("wood", 0)
		var max_wood: int = b.get("data", {}).get("storage", {}).get("wood", 50)
		if stored_wood >= max_wood: continue # Lleno
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best


func find_nearest_granary(pos: Vector3) -> Dictionary:
	"""Encontrar el granero más cercano activo."""
	var best: Dictionary = {}
	var best_dist: float = 999.0
	for b in bm.placed_buildings:
		if b.get("type", "") != "granary" or not b.get("active", false): continue
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best
