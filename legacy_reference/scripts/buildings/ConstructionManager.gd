extends RefCounted

var bm: Node3D
var _gm: Node = null
var _vm: Node = null

const _IdleStateClass = preload("res://scripts/entities/villagers/states/IdleState.gd")

func _init(building_manager: Node3D) -> void:
	bm = building_manager
	var svc = bm.get_node_or_null("/root/Services")
	if svc:
		_gm = svc.game_manager
		_vm = svc.villager_manager
	if not _gm: _gm = bm.get_node_or_null("/root/GameManager3D")
	if not _vm: _vm = bm.get_node_or_null("/root/Main/VillagerManager")

func _set_alpha(node: Node3D, alpha: float) -> void:
	BuildingVisuals.set_transparency(node, alpha)

func place_blueprint(btype: String, pos: Vector3, rot_y: float = 0.0) -> ConstructionSite:
	"""Colocar plano transparente — NO consume recursos todavía."""
	var data: Dictionary = BuildingData3D.get_building(btype)
	if data.is_empty(): return null
	
	var max_count: int = data.get("max_count", 0)
	if max_count > 0:
		var current_count: int = _count_buildings(btype)
		if current_count >= max_count:
			var gm_limit = _gm
			if gm_limit:
				gm_limit.game_notification.emit("⛔ Máximo %d %s permitidos" % [max_count, data.get("name", btype)], "warning")
			return null
	
	if bm._world:
		pos.y = bm._world.get_height(pos.x, pos.z)
	
	var node := BuildingVisuals.create_building_visual(btype, pos, data)
	node.rotation.y = rot_y
	bm.add_child(node)
	BuildingVisuals.set_transparency(node, 0.25)
	# Un plano no bloquea: con la colisión de la pared puesta, los constructores no
	# llegaban al punto y la obra de empalizada no terminaba nunca.
	_set_wall_collision(node, false)
	
	var site := ConstructionSite.new()
	site.type = btype
	site.position = pos
	site.data = data
	site.construction_state = "delivering"
	site.resources_needed = data.get("cost", {}).duplicate()
	site.max_builders = 3
	site.node = node
	site.rotation_y = rot_y
	
	for res in site.resources_needed:
		site.resources_delivered[res] = 0
		site.resources_reserved[res] = 0
	
	bm.construction_sites.append(site)
	bm.construction_started.emit(site)
	
	var gm = _gm
	if gm:
		var cost_str: String = ""
		var icons: Dictionary = {"wood": "🪵", "stone": "🪨"}
		for res in site.resources_needed:
			cost_str += "%s%d " % [icons.get(res, res), site.resources_needed[res]]
		gm.game_notification.emit("📐 Plano de %s colocado — necesita %s" % [data.get("name", btype), cost_str], "info")
	
	return site

func deliver_resource(site, res_type: String, amount: int = 1) -> void:
	"""Un aldeano entrega un recurso al sitio de construcción."""
	if site.is_empty(): return
	if site.construction_state == "complete": return
	
	var delivered: Dictionary = site.resources_delivered
	var needed: Dictionary = site.resources_needed
	
	delivered[res_type] = delivered.get(res_type, 0) + amount
	site.resources_delivered = delivered
	
	var total_needed: int = 0
	var total_delivered: int = 0
	for res in needed:
		total_needed += needed[res]
		total_delivered += mini(delivered.get(res, 0), needed[res])
	
	if total_needed > 0:
		var ratio: float = float(total_delivered) / float(total_needed)
		var alpha: float = lerpf(0.25, 0.5, ratio)
		_set_alpha(site.node, alpha)
	var all_delivered: bool = true
	for res in needed:
		if delivered.get(res, 0) < needed[res]:
			all_delivered = false
			break
	
	if all_delivered:
		site.construction_state = "building"
		if site.node:
			BuildingVisuals.add_scaffolding(site.node)
		
		var gm = _gm
		if gm:
			gm.game_notification.emit("🔨 %s — recursos completos, iniciando construcción" % site.data.get("name", site.type), "success")

func add_build_progress(site, amount: float) -> void:
	"""Agregar progreso de construcción (0.0 a 1.0)."""
	if site.is_empty(): return
	if site.construction_state != "building": return
	
	site.build_progress = clampf(site.build_progress + amount, 0.0, 1.0)
	
	var alpha: float = lerpf(0.5, 1.0, site.build_progress)
	_set_alpha(site.node, alpha)
	
	if OS.is_debug_build():
		var p: int = int(site.build_progress * 100.0)
		if not site.has_meta("last_log_p") or p - site.get_meta("last_log_p") >= 10:
			site.set_meta("last_log_p", p)
	
	if site.build_progress >= 0.99:
		_complete_construction(site)

static func _set_wall_collision(node: Node3D, enabled: bool) -> void:
	if node == null: return
	for body_name in ["PalisadeCollision", "GateCollision"]:
		var body := node.get_node_or_null(body_name) as StaticBody3D
		if body == null: continue
		body.collision_layer = 4 if enabled else 0
		for sh in body.get_children():
			if sh is CollisionShape3D: (sh as CollisionShape3D).disabled = not enabled

func _complete_construction(site) -> void:
	"""Convertir sitio de construcción en edificio funcional."""
	site.construction_state = "complete"
	
	var vis_node: Node3D = site.node
	if vis_node:
		BuildingVisuals.remove_scaffolding(vis_node)
		var progress_ui = vis_node.get_node_or_null("ProgressUI")
		if progress_ui:
			progress_ui.queue_free()
	_set_alpha(vis_node, 1.0)
	_set_wall_collision(vis_node, true)
	if site.type == "palisade_gate" and vis_node:
		BuildingVisuals.set_gate_collision_enabled(vis_node, false)   # la puerta nace abierta
	
	var final_data: Dictionary = site.data.duplicate(true)
	if site.housing_total > 0:
		if not final_data.has("provides"):
			final_data["provides"] = {}
		final_data["provides"]["housing"] = site.housing_total
	
	var init_stored: Dictionary = {}
	var storage_def: Dictionary = final_data.get("storage", {})
	for key in storage_def:
		init_stored[key] = 0
	if init_stored.is_empty():
		init_stored = {"wood": 0, "stone": 0}
	
	var building := BuildingInstance.new()
	building.type = site.type
	building.position = site.position
	building.data = final_data
	building.active = true
	building.stored = init_stored
	building.node = vis_node
	building.rotation_y = site.rotation_y
	if site.housing_total > 0:
		building.housing_total = site.housing_total
	if site.is_plot and not site.plot_data.is_empty():
		building.plot_data = site.plot_data.duplicate(true)
	var whp: int = int(final_data.get("provides", {}).get("wall_hp", 0))
	if whp > 0:
		building.wall_hp = whp
	bm.placed_buildings.append(building)
	bm._index_add(building)
	bm.building_placed.emit(building)
	
	site.builders = []
	bm.construction_sites.erase(site)
	bm.construction_completed.emit(site)
	
	var gm = _gm
	var data: Dictionary = site.data
	var provides: Dictionary = final_data.get("provides", {})
	if provides.has("housing") and gm:
		gm.game_notification.emit("🏠 +%d viviendas disponibles" % provides["housing"], "success")
	if provides.has("water") and gm:
		gm.game_notification.emit("🪣 Pozo construido — agua fresca disponible", "success")
	
	if provides.has("food_storage") and gm:
		var bonus_cap: int = provides["food_storage"]
		gm.game_notification.emit("🌾 Granero: +%d almacenamiento de comida" % bonus_cap, "success")
	
	if provides.has("storage") and gm:
		var storage_bonus: int = provides["storage"]
		gm.game_notification.emit("📦 Almacén: +%d capacidad de materiales" % storage_bonus, "success")
	
	if gm:
		gm.game_notification.emit("✅ %s terminado" % data.get("name", site.type), "success")
	
	if site.type in ["palisade", "palisade_post"] and site.type != "palisade_gate":
		var nav_gen = bm.get_node_or_null("/root/Main/NavMeshGenerator")
		if nav_gen and nav_gen.has_method("invalidate_area"):
			var nav_radius: float = 1.5 if site.type == "palisade" else 0.5
			nav_gen.invalidate_area(site.position, nav_radius)
	
	if site.type == "palisade_gate":
		var gate_ctrl = bm.get_node_or_null("/root/Main/GateController")
		if gate_ctrl and gate_ctrl.has_method("open_gate"):
			gate_ctrl.open_gate(building)
	
	var workers_needed: int = final_data.get("workers", 0)
	if workers_needed > 0 and final_data.has("job_type"):
		if OS.is_debug_build():
			print("[🔧 CompleteConstruction] %s terminado — workers_needed=%d, job_type=%s → disparando auto_assign_worker" % [
				site.data.get("name", site.type), workers_needed, final_data.get("job_type", "?")])
		auto_assign_worker(building)

## Qué parte de lo entregado vuelve al cancelar: todo con la obra sin empezar, y
## baja hasta la mitad con la obra terminada (lo mismo que devuelve demoler). Antes,
## cancelar al 95 % devolvía el 100 %: convenía cancelar en vez de demoler.
static func refund_factor(progress: float) -> float:
	return lerpf(1.0, 0.5, clampf(progress, 0.0, 1.0))

func cancel_construction(site) -> void:
	"""Cancelar construcción y devolver recursos entregados."""
	if site.is_empty(): return
	
	var gm = _gm
	
	# Lo que no cabe en los almacenes queda en el suelo como pila (antes se perdía
	# aunque el aviso dijera "recursos devueltos").
	var delivered: Dictionary = site.resources_delivered
	var main := bm.get_tree().current_scene if bm.is_inside_tree() else null
	var factor: float = refund_factor(site.build_progress)
	for res in delivered:
		var amount: int = int(round(float(delivered.get(res, 0)) * factor))
		if amount <= 0 or gm == null: continue
		var left: int = gm.add_resource(res, amount)
		if left > 0 and main and main.has_method("create_pile"):
			main.create_pile("📦", res, left, site.position)
	
	var idle_state_class = _IdleStateClass
	for worker_list in [site.builders.duplicate(), site.haulers.duplicate()]:
		for v in worker_list:
			if is_instance_valid(v) and v.is_alive and v.has_method("_change_state"):
				if v.current_state and v.current_state.has_method("exit"):
					v.current_state.exit()
				v.state = v.State.IDLE
				v.current_state = idle_state_class.new(v)
				v.current_state.enter()
				v.state_timer = 2.0
				
	site.builders = []
	site.haulers = []
	site.construction_state = "cancelled"
	
	if site.node:
		site.node.queue_free()
	
	bm.construction_sites.erase(site)
	
	if gm:
		gm.game_notification.emit("🚫 %s cancelado — se devuelve el %d %% de lo entregado" % [
			site.data.get("name", site.type), int(round(factor * 100.0))], "warning")

func get_site_needing_resources():
	"""Encuentra el MEJOR sitio para entregar recursos.
	Prioriza: (1) sitios más cerca de completarse, (2) que tengan recursos disponibles."""
	var gm = _gm
	if not gm: return null
	
	var best_site = null
	var best_score: float = -1.0
	
	for site in bm.construction_sites:
		if site.construction_state != "delivering": continue
		var max_w: int = site.max_builders
		if max_w <= 0: continue
		# A una obra que dejaron tres acarreadores sin poder llegar no se manda a nadie
		# hasta el día siguiente (ConstructionState._mark_unreachable).
		if site.has_meta("sin_camino_hasta") and int(gm.day) < int(site.get_meta("sin_camino_hasta")): continue
		
		var haulers: Array = site.haulers
		var valid_haulers: Array = []
		for h in haulers:
			if not is_instance_valid(h) or not h.is_alive:
				continue
			if h.current_state and h.current_state is ConstructionState:
				valid_haulers.append(h)
		site.haulers = valid_haulers
		
		if valid_haulers.size() >= max_w:
			continue
		
		if valid_haulers.is_empty():
			var phantom_reserved: Dictionary = site.resources_reserved
			var has_phantom_reserve: bool = false
			for res in phantom_reserved:
				if phantom_reserved[res] > 0:
					has_phantom_reserve = true
					break
			if has_phantom_reserve:
				for res in phantom_reserved:
					phantom_reserved[res] = 0
				site.resources_reserved = phantom_reserved
		
		var needed: Dictionary = site.resources_needed
		var delivered: Dictionary = site.resources_delivered
		var reserved: Dictionary = site.resources_reserved
		
		var has_deliverable: bool = false
		var total_needed: int = 0
		var total_fulfilled: int = 0
		
		for res in needed:
			var still_needed: int = needed[res] - delivered.get(res, 0) - reserved.get(res, 0)
			total_needed += needed[res]
			total_fulfilled += mini(delivered.get(res, 0), needed[res])
			if still_needed > 0 and gm.resources.get(res, 0) > 0:
				has_deliverable = true
		
		if not has_deliverable:
			continue
		
		var completion_ratio: float = float(total_fulfilled) / float(maxi(total_needed, 1))
		var types_still_needed: int = 0
		for res in needed:
			if needed[res] - delivered.get(res, 0) > 0:
				types_still_needed += 1
		var focus_bonus: float = 0.0
		if types_still_needed == 1:
			focus_bonus = 0.3
		
		var score: float = completion_ratio + focus_bonus
		
		if score > best_score:
			best_score = score
			best_site = site
	
	return best_site

func get_site_needing_builders():
	for site in bm.construction_sites:
		if site.construction_state == "building":
			var max_w: int = site.max_builders
			if max_w <= 0: continue
			
			var builders: Array = site.builders
			var valid: Array = []
			for b in builders:
				if is_instance_valid(b) and b.is_alive:
					if b.current_state and b.current_state is ConstructionState:
						valid.append(b)
			site.builders = valid
			if valid.size() < max_w:
				return site
	return null

func set_max_builders(site, new_max: int) -> void:
	"""Cambiar el límite de constructores/haulers de un sitio (0-3)."""
	new_max = clampi(new_max, 0, 3)
	var old_max: int = site.max_builders
	site.max_builders = new_max
	
	var gm = _gm
	
	if new_max < old_max:
		_remove_excess_workers(site, new_max)
	
	if gm:
		var name_str: String = site.data.get("name", site.type)
		if new_max == 0:
			gm.game_notification.emit("⏸️ %s — construcción pausada" % name_str, "warning")
		else:
			gm.game_notification.emit("👷 %s — %d constructor(es) asignados" % [name_str, new_max], "info")

func _remove_excess_workers(site, max_allowed: int) -> void:
	"""Quitar trabajadores que excedan el nuevo máximo. Devolver materiales."""
	var idle_state_class = _IdleStateClass
	
	var haulers: Array = site.haulers
	var valid_haulers: Array = []
	for h_v in haulers:
		if is_instance_valid(h_v) and h_v.is_alive:
			valid_haulers.append(h_v)
	site.haulers = valid_haulers
	
	while valid_haulers.size() > max_allowed:
		var worker = valid_haulers.pop_back()
		_kick_worker(worker, site, idle_state_class)
	site.haulers = valid_haulers
	
	var builders: Array = site.builders
	var valid_builders: Array = []
	for b_v in builders:
		if is_instance_valid(b_v) and b_v.is_alive:
			valid_builders.append(b_v)
	
	while valid_builders.size() > max_allowed:
		var worker = valid_builders.pop_back()
		_kick_worker(worker, site, idle_state_class)
	site.builders = valid_builders

func _kick_worker(worker, _site, idle_cls) -> void:
	"""Sacar un trabajador de la construcción. Devolver material si cargaba."""
	if not is_instance_valid(worker): return
	if not worker.is_alive: return
	
	if worker.current_state and worker.current_state is ConstructionState:
		worker.current_state.exit()
	
	worker.state = worker.State.IDLE
	worker.current_state = idle_cls.new(worker)
	worker.current_state.enter()
	worker._state_time = 0.0
	worker.state_timer = randf_range(3.0, 8.0)
	
	var gm = _gm
	if gm:
		gm.game_notification.emit("👷 %s deja la construcción" % worker.villager_name, "info")

func register_hauler(site, villager) -> void:
	"""Registrar un aldeano como hauler de este sitio."""
	var haulers: Array = site.haulers
	if villager not in haulers:
		haulers.append(villager)
		site.haulers = haulers

func unregister_hauler(site, villager) -> void:
	"""Desregistrar un hauler al terminar o cancelar."""
	var haulers: Array = site.haulers
	if villager in haulers:
		haulers.erase(villager)

func reserve_resource(site, res_type: String, amount: int = 1) -> void:
	"""Reservar N unidades de recurso (en tránsito, no entregado aún)."""
	var reserved: Dictionary = site.resources_reserved
	reserved[res_type] = reserved.get(res_type, 0) + amount
	site.resources_reserved = reserved

func unreserve_resource(site, res_type: String, amount: int = 1) -> void:
	"""Cancelar reserva (si el hauler canceló o murió)."""
	var reserved: Dictionary = site.resources_reserved
	reserved[res_type] = maxi(reserved.get(res_type, 0) - amount, 0)
	site.resources_reserved = reserved

func _count_buildings(btype: String) -> int:
	"""Contar edificios activos + en construcción de un tipo."""
	var count: int = 0
	for b in bm.placed_buildings:
		if b.type == btype and b.active:
			count += 1
	for s in bm.construction_sites:
		if s.type == btype:
			count += 1
	return count

func auto_assign_worker(building) -> void:
	"""Asignar automáticamente un aldeano idle como trabajador del edificio."""
	var vm = _vm
	if not vm: return
	
	var data: Dictionary = building.data
	var job_type: String = data.get("job_type", "")
	var max_workers: int
	if building.has("max_workers_override"):
		max_workers = building["max_workers_override"]
	else:
		max_workers = data.get("workers", 0)
	var building_name: String = data.get("name", building.type)
	var building_icon: String = data.get("icon", "🏠")
	
	if job_type.is_empty(): return
	
	# ── LIMPIEZA: remover workers inválidos o muertos antes de contar ──
	var current_workers: Array = building.workers
	var cleaned: Array = []
	for w in current_workers:
		if is_instance_valid(w) and w.is_alive:
			cleaned.append(w)
		else:
			if OS.is_debug_build():
				print("[🔧 AutoAssign] %s — removiendo worker INVÁLIDO/MUERTO de la lista" % building_name)
	building.workers = cleaned
	current_workers = cleaned
	
	if OS.is_debug_build():
		var worker_names: Array = []
		for w in current_workers:
			worker_names.append(w.villager_name if is_instance_valid(w) else "<inválido>")
		print("[🔧 AutoAssign] %s — workers actuales: %s (%d/%d), job_type=%s" % [
			building_name, str(worker_names), current_workers.size(), max_workers, job_type])
		# Detectar duplicados
		var seen_ids: Dictionary = {}
		for w in current_workers:
			var wid: int = w.get_instance_id()
			if seen_ids.has(wid):
				print("[🔧 AutoAssign] ⚠️ DUPLICADO DETECTADO: %s (id=%d) aparece 2+ veces en workers de %s" % [w.villager_name, wid, building_name])
			seen_ids[wid] = true
		# Stack trace para saber QUIÉN llama
		var stack: Array = get_stack()
		var caller_info: String = ""
		for i in range(mini(stack.size(), 4)):
			var frame: Dictionary = stack[i]
			caller_info += "  [%d] %s:%d %s\n" % [i, frame.get("source", "?"), frame.get("line", 0), frame.get("function", "?")]
		print("[🔧 AutoAssign] Call stack:\n%s" % caller_info)
	
	if current_workers.size() >= max_workers:
		if OS.is_debug_build():
			print("[🔧 AutoAssign] %s — YA LLENO (%d/%d), no asignando más" % [building_name, current_workers.size(), max_workers])
		return
	
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v.job != "idle": continue
		if v.needs.age_category != "adult" or v.is_child(): continue
		
		# ── GUARD: evitar duplicados ──
		if v in current_workers:
			if OS.is_debug_build():
				print("[🔧 AutoAssign] ⚠️ %s YA está en workers de %s pero tenía job=idle — corrigiendo" % [v.villager_name, building_name])
			continue
		
		# ── GUARD: verificar que no tenga otro workplace ──
		if v.workplace_ref != null and v.workplace_ref != building:
			if OS.is_debug_build():
				var other_name: String = v.workplace_ref.data.get("name", v.workplace_ref.type) if v.workplace_ref else "null"
				print("[🔧 AutoAssign] ⚠️ %s tiene job=idle pero workplace_ref=%s — SKIP (inconsistente)" % [v.villager_name, other_name])
			continue
		
		v.job = job_type
		v.workplace_ref = building
		current_workers.append(v)
		
		if OS.is_debug_build():
			print("[🔧 AutoAssign] ✅ %s ASIGNADO a %s (ahora %d/%d workers)" % [
				v.villager_name, building_name, current_workers.size(), max_workers])
		
		if v._visual:
			match job_type:
				"lumberjack":
					v._visual.attach_axe()
				"watchman":
					pass
		
		var gm_node = _gm
		if gm_node:
			var fem: bool = v.gender == "female"
			gm_node.game_notification.emit("%s %s %s como %s" % [building_icon, v.villager_name,
				"asignada" if fem else "asignado", JobRegistry.job_name(job_type, fem)], "success")
		return
	
	var gm_warn = _gm
	# Un solo reintento pendiente por edificio: antes cada llamada abría otra cadena
	# de timers de 30 s y el aviso se repetía para siempre.
	if building.has_meta("assign_retry_pending"):
		return
	if gm_warn:
		gm_warn.game_notification.emit("⚠️ No hay aldeanos disponibles para %s" % building_name, "warning")
	
	if bm.is_inside_tree():
		building.set_meta("assign_retry_pending", true)
		var retry_building = building
		bm.get_tree().create_timer(30.0).timeout.connect(func():
			retry_building.remove_meta("assign_retry_pending")
			if retry_building.active and retry_building in bm.placed_buildings:
				if OS.is_debug_build():
					print("[🔧 AutoAssign] ⏰ RETRY TIMER disparado para %s" % retry_building.data.get("name", retry_building.type))
				var w: Array = retry_building.workers
				var valid: Array = []
				for wk in w:
					if is_instance_valid(wk) and wk.is_alive:
						valid.append(wk)
				retry_building.workers = valid
				var current_max: int = bm.get_max_workers(retry_building)
				if OS.is_debug_build():
					var vnames: Array = []
					for wk2 in valid:
						vnames.append(wk2.villager_name if is_instance_valid(wk2) else "?")
					print("[🔧 AutoAssign] ⏰ RETRY: workers=%s (%d/%d)" % [str(vnames), valid.size(), current_max])
				if valid.size() < current_max:
					auto_assign_worker(retry_building)
		)

func find_nearest_storehouse(pos: Vector3, res_type: String = "wood"):
	"""Encontrar el almacén más cercano con espacio para el recurso indicado."""
	var best = null
	var best_dist: float = 999.0
	for b in bm.get_buildings_of_type("storehouse"):
		if not b.active: continue
		var stored_amount: int = b.stored.get(res_type, 0)
		var max_amount: int = b.data.get("storage", {}).get(res_type, 50)
		if stored_amount >= max_amount: continue
		var d: float = pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best

func find_nearest_granary(pos: Vector3):
	"""Encontrar el granero más cercano activo."""
	var best = null
	var best_dist: float = 999.0
	for b in bm.get_buildings_of_type("granary"):
		if not b.active: continue
		var d: float = pos.distance_to(b.position)
		if d < best_dist:
			best = b
			best_dist = d
	return best
