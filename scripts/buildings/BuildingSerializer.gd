class_name BuildingSerializer
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingSerializer.gd — Serialización de edificios
##  Extraído de BuildingManager3D para separar responsabilidades
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")
const _PlotVisuals = preload("res://scripts/buildings/PlotVisuals.gd")

var _bm: Node3D  # Referencia a BuildingManager3D


func _init(bm: Node3D) -> void:
	_bm = bm


func serialize() -> Dictionary:
	var buildings_data: Array = []
	for b in _bm.placed_buildings:
		# Los caminos se serializan en RoadPlacement, no aquí
		if b.type == "road": continue
		var bd_entry: Dictionary = {
			"type": b.type,
			"position": {"x": b.position.x, "y": b.position.y, "z": b.position.z},
			"rotation_y": b.rotation_y,
			"active": b.active,
			"stored": b.stored.duplicate(),
			"pantry": b.pantry.duplicate(),
		}
		# Guardar housing_total con bonus de parcela incluido
		var housing: int = b.housing_total if b.housing_total > 0 else b.data.get("provides", {}).get("housing", 0)
		if housing > 0:
			bd_entry["housing_total"] = housing
		# Guardar override de trabajadores
		if b.max_workers_override >= 0:
			bd_entry["max_workers_override"] = b.max_workers_override
		# Guardar wall_hp de empalizadas
		if b.wall_hp >= 0:
			bd_entry["wall_hp"] = b.wall_hp
		# Guardia nocturna (torre vigía)
		if b.night_guard:
			bd_entry["night_guard"] = true
		# Guardar plot_data para restaurar cercas
		if not b.plot_data.is_empty():
			bd_entry["plot_data"] = _serialize_plot_data(b.plot_data)
		buildings_data.append(bd_entry)
	
	var sites_data: Array = []
	for s in _bm.construction_sites:
		var site_entry: Dictionary = {
			"type": s.type,
			"position": {"x": s.position.x, "y": s.position.y, "z": s.position.z},
			"rotation_y": s.rotation_y,
			"build_progress": s.build_progress,
			"resources_delivered": s.resources_delivered.duplicate(),
			"resources_needed": s.resources_needed.duplicate(),
			"construction_state": s.construction_state,
			"max_builders": s.max_builders,
		}
		# Guardar housing_total de parcela en sitios de construcción
		if s.housing_total > 0:
			site_entry["housing_total"] = s.housing_total
		sites_data.append(site_entry)
	
	return {
		"placed_buildings": buildings_data,
		"construction_sites": sites_data,
	}


func deserialize(data: Dictionary) -> void:
	# ── Limpiar nodos visuales existentes ANTES de restaurar ──
	for b in _bm.placed_buildings:
		var node = b.node
		if node and is_instance_valid(node):
			node.queue_free()
	for s in _bm.construction_sites:
		var node = s.node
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
		
		var btype: String = bd.get("type", "")
		# Roads se restauran via RoadPlacement.deserialize()
		if btype == "road": continue
		var bdata: Dictionary = BD.get_building(btype)
		# Restaurar housing_total si fue guardado
		var final_bdata: Dictionary = bdata.duplicate(true)
		if bd.has("housing_total") and bd["housing_total"] > 0:
			if not final_bdata.has("provides"):
				final_bdata["provides"] = {}
			final_bdata["provides"]["housing"] = bd["housing_total"]
		
		var building := BuildingInstance.new()
		building.type = btype
		building.position = pos
		building.data = final_bdata
		building.active = bd.get("active", true)
		building.stored = bd.get("stored", {"wood": 0, "stone": 0})
		building.pantry = bd.get("pantry", _bm._make_pantry(btype))
		building.rotation_y = bd.get("rotation_y", 0.0)
		
		# Crear visual
		if btype != "camp":
			# Si tiene plot_data, recrear con PlotVisuals (casa + cerca)
			if bd.has("plot_data"):
				var pd: Dictionary = _deserialize_plot_data(bd["plot_data"])
				building.plot_data = pd
				var node: Node3D = _PlotVisuals.create_plot(pd, _bm._world)
				node.rotation.y = bd.get("rotation_y", 0.0)
				_bm.add_child(node)
				building.node = node
			else:
				var node := BuildingVisuals.create_building_visual(btype, pos, bdata)
				node.rotation.y = bd.get("rotation_y", 0.0)
				_bm.add_child(node)
				building.node = node
		
		# Restaurar override de trabajadores
		if bd.has("max_workers_override"):
			building.max_workers_override = bd["max_workers_override"]
		
		# Preservar housing_total para parcelas con bonus
		if bd.has("housing_total"):
			building.housing_total = bd["housing_total"]
		
		# Restaurar wall_hp de empalizadas
		if bd.has("wall_hp"):
			building.wall_hp = bd["wall_hp"]
		
		# Guardia nocturna (torre vigía)
		if bd.get("night_guard", false):
			building.night_guard = true
		
		_bm.placed_buildings.append(building)
		_bm.building_placed.emit(building)
	
	# Rebuild index after loading all buildings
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
		var site := ConstructionSite.new()
		site.type = btype
		site.position = pos
		site.data = bdata
		site.build_progress = sd.get("build_progress", 0.0)
		site.resources_delivered = sd.get("resources_delivered", {})
		site.resources_needed = sd.get("resources_needed", bdata.get("cost", {}).duplicate())
		site.construction_state = sd.get("construction_state", "delivering")
		site.max_builders = sd.get("max_builders", 3)
		site.housing_total = sd.get("housing_total", 0)
		# Inicializar reservas en 0
		for res in site.resources_needed:
			site.resources_reserved[res] = 0
		
		# Crear visual de construcción
		var node := BuildingVisuals.create_building_visual(btype, pos, bdata)
		if sd.has("rotation_y"):
			node.rotation.y = sd["rotation_y"]
			site.rotation_y = sd["rotation_y"]
		_bm.add_child(node)
		site.node = node
		
		# B-02 FIX: Aplicar transparencia según progreso
		if site.construction_state == "delivering":
			var total_needed: int = 0
			var total_delivered: int = 0
			for res_key in site.resources_needed:
				total_needed += site.resources_needed[res_key]
				total_delivered += mini(site.resources_delivered.get(res_key, 0), site.resources_needed[res_key])
			var ratio: float = float(total_delivered) / float(maxi(total_needed, 1))
			var alpha: float = lerpf(0.25, 0.5, ratio)
			if _bm._construction:
				_bm._construction._set_alpha(node, alpha)
		elif site.construction_state == "building":
			var build_alpha: float = lerpf(0.5, 1.0, site.build_progress)
			if _bm._construction:
				_bm._construction._set_alpha(node, build_alpha)
				BuildingVisuals.add_scaffolding(node)
		
		_bm.construction_sites.append(site)
		_bm.construction_started.emit(site)
	
	if OS.is_debug_build():
		print("[Build] Deserializado: %d edificios, %d sitios" % [_bm.placed_buildings.size(), _bm.construction_sites.size()])


## ═══ Helpers para serializar plot_data (Vector3 <-> Dict) ═══

static func _serialize_plot_data(pd: Dictionary) -> Dictionary:
	"""Convierte plot_data con Vector3 a formato JSON-safe."""
	var result: Dictionary = {}
	# Corners
	if pd.has("corners"):
		var corners_arr: Array = []
		for c in pd["corners"]:
			if c is Vector3:
				corners_arr.append({"x": c.x, "y": c.y, "z": c.z})
		result["corners"] = corners_arr
	# house_pos
	if pd.has("house_pos") and pd["house_pos"] is Vector3:
		var hp: Vector3 = pd["house_pos"]
		result["house_pos"] = {"x": hp.x, "y": hp.y, "z": hp.z}
	# front_dir
	if pd.has("front_dir") and pd["front_dir"] is Vector3:
		var fd: Vector3 = pd["front_dir"]
		result["front_dir"] = {"x": fd.x, "y": fd.y, "z": fd.z}
	# Copiar otros campos simples
	for key in pd:
		if key not in ["corners", "house_pos", "front_dir"]:
			result[key] = pd[key]
	return result


static func _deserialize_plot_data(sd: Dictionary) -> Dictionary:
	"""Convierte plot_data serializado de vuelta a Vector3."""
	var result: Dictionary = {}
	# Corners
	if sd.has("corners"):
		var corners: Array = []
		for c in sd["corners"]:
			corners.append(Vector3(c.get("x", 0), c.get("y", 0), c.get("z", 0)))
		result["corners"] = corners
	# house_pos
	if sd.has("house_pos"):
		var hp = sd["house_pos"]
		result["house_pos"] = Vector3(hp.get("x", 0), hp.get("y", 0), hp.get("z", 0))
	# front_dir
	if sd.has("front_dir"):
		var fd = sd["front_dir"]
		result["front_dir"] = Vector3(fd.get("x", 0), fd.get("y", 0), fd.get("z", 0))
	# Copiar otros campos simples
	for key in sd:
		if key not in ["corners", "house_pos", "front_dir"]:
			result[key] = sd[key]
	return result
