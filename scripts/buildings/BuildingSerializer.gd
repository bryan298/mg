class_name BuildingSerializer
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingSerializer.gd — Serialización de edificios
##  Extraído de BuildingManager3D para separar responsabilidades
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

var _bm: Node3D  # Referencia a BuildingManager3D


func _init(bm: Node3D) -> void:
	_bm = bm


func serialize() -> Dictionary:
	var buildings_data: Array = []
	for b in _bm.placed_buildings:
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
	for s in _bm.construction_sites:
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
	for b in _bm.placed_buildings:
		var node = b.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	for s in _bm.construction_sites:
		var node = s.get("node")
		if node and is_instance_valid(node):
			node.queue_free()
	
	_bm.placed_buildings.clear()
	_bm.construction_sites.clear()
	
	# Obtener referencia al mundo para recalcular alturas
	if not _bm._world:
		_bm._world = _bm.get_tree().get_first_node_in_group("world")
	if not _bm._world:
		_bm._world = _bm.get_node_or_null("/root/Main/WorldGenerator")
	
	var buildings_data: Array = data.get("placed_buildings", [])
	
	for bd in buildings_data:
		var pos_d: Dictionary = bd.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", 0), pos_d.get("y", 0), pos_d.get("z", 0))
		
		# Recalcular Y del terreno (el terreno regenerado puede variar)
		if _bm._world and _bm._world.has_method("get_height"):
			var terrain_y: float = _bm._world.get_height(pos.x, pos.z)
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
			"pantry": bd.get("pantry", _bm._make_pantry(btype)),
			"node": null,
			"rotation_y": bd.get("rotation_y", 0.0), # Bug #74 fix
		}
		
		# Crear visual para edificios NO-camp (camp no tiene visual)
		if btype != "camp":
			var node := BuildingVisuals.create_building_visual(btype, pos, bdata)
			node.rotation.y = bd.get("rotation_y", 0.0) # Bug #74 fix: restaurar rotación
			_bm.add_child(node)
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
		
		_bm.placed_buildings.append(building)
		_bm.building_placed.emit(building)
	
	# SCALE-1: rebuild index after loading all buildings
	_bm._index_rebuild()
	
	# ── Restaurar sitios de construcción ──
	var sites_data: Array = data.get("construction_sites", [])
	for sd in sites_data:
		var pos_d: Dictionary = sd.get("position", {})
		var pos: Vector3 = Vector3(pos_d.get("x", 0), pos_d.get("y", 0), pos_d.get("z", 0))
		
		if _bm._world and _bm._world.has_method("get_height"):
			var terrain_y: float = _bm._world.get_height(pos.x, pos.z)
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
		_bm.add_child(node)
		site["node"] = node
		
		# Aplicar transparencia según progreso
		var c_state: String = site["construction_state"]
		if c_state == "delivering":
			# Calcular alpha basado en recursos entregados
			var total_needed: int = 0
			var total_delivered: int = 0
			var needed: Dictionary = site["resources_needed"]
			var delivered: Dictionary = site["resources_delivered"]
			for res_key in needed:
				total_needed += needed[res_key]
				total_delivered += mini(delivered.get(res_key, 0), needed[res_key])
			var ratio: float = float(total_delivered) / float(maxi(total_needed, 1))
			var alpha: float = lerpf(0.25, 0.5, ratio)
			if _bm._construction:
				_bm._construction._set_alpha(node, alpha)
		# Bug #85 fix: elif estaba indentado dentro del if delivering
		elif c_state == "building":
			var alpha: float = lerpf(0.5, 1.0, site["build_progress"])
			if _bm._construction:
				_bm._construction._set_alpha(node, alpha)
				BuildingVisuals.add_scaffolding(node)
		
		_bm.construction_sites.append(site)
		_bm.construction_started.emit(site)
	
	if OS.is_debug_build():
		print("[Build] Deserializado: %d edificios, %d sitios" % [_bm.placed_buildings.size(), _bm.construction_sites.size()])
