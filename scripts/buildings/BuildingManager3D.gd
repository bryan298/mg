extends Node3D
## ═══════════════════════════════════════════════════════════
##  BuildingManager3D.gd — Construir y gestionar edificios 3D
##  El camp usa el modelo del WorldGenerator (tent + fogata)
## ═══════════════════════════════════════════════════════════

const BD = preload("res://scripts/buildings/BuildingData3D.gd")

var placed_buildings: Array[Dictionary] = []
var _world: Node3D = null

signal building_placed(building: Dictionary)
@warning_ignore("unused_signal")
signal building_destroyed(building: Dictionary)


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_world = get_tree().get_first_node_in_group("world")
	if not _world:
		_world = get_node_or_null("/root/Main/WorldGenerator")
	
	# Registrar el campamento en la posición de la TIENDA (no el centro)
	if _world:
		var center: Vector3 = _world.get_center()
		# La tienda está en center + (4, 0, -3) según WorldGenerator._build_camp
		var tent_x: float = center.x + 4
		var tent_z: float = center.z - 3
		var camp_pos: Vector3 = Vector3(tent_x, _world.get_height(tent_x, tent_z), tent_z)
		_register_camp(camp_pos)


func _register_camp(pos: Vector3) -> void:
	"""Registrar el camp existente del WorldGenerator (SIN crear visual duplicada)."""
	var data: Dictionary = BD.get_building("camp")
	var building: Dictionary = {
		"type": "camp",
		"position": pos,
		"data": data,
		"active": true,
		"stored": {"wood": 0, "stone": 0},
		"workers": [] as Array,
		"occupants": [] as Array,
		"pantry": {"water": 10, "firewood": 0, "food": 2},
		"node": null,  # Usa el del WorldGenerator
	}
	placed_buildings.append(building)
	building_placed.emit(building)
	print("[Build] ⛺ Campamento registrado (visual del WorldGenerator)")


func _make_pantry(btype: String) -> Dictionary:
	"""Crear pantry con capacidad de comida según el tipo de edificio."""
	var food_cap: int = 0
	match btype:
		"house": food_cap = 4
		"stone_house": food_cap = 6
		"well": food_cap = 0
		_: food_cap = 0
	return {"water": 0, "firewood": 0, "food": food_cap}


func _register_building(btype: String, pos: Vector3) -> Dictionary:
	var data: Dictionary = BD.get_building(btype)
	var building: Dictionary = {
		"type": btype,
		"position": pos,
		"data": data,
		"active": true,
		"stored": {"wood": 0, "stone": 0},
		"workers": [] as Array,
		"occupants": [] as Array,
		"pantry": _make_pantry(btype),
		"node": null,
	}
	
	# Solo crear visual para edificios NUEVOS (no camp)
	var node := _create_building_visual(btype, pos, data)
	building["node"] = node
	
	placed_buildings.append(building)
	building_placed.emit(building)
	print("[Build] 🏗️ %s construido en (%.0f, %.0f)" % [data.get("name", btype), pos.x, pos.z])
	return building


func _create_building_visual(btype: String, pos: Vector3, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.name = "Building_%s" % btype
	
	match btype:
		"house":
			_make_house(root, Color(0.85, 0.7, 0.4))
		"lumberjack":
			_make_cabin(root, Color(0.45, 0.3, 0.15))
		"well":
			_make_well(root)
		"storehouse":
			_make_barn(root, Color(0.6, 0.45, 0.25))
		"granary":
			_make_barn(root, Color(0.75, 0.65, 0.25))
		_:
			_make_house(root, data.get("color", Color(0.5, 0.5, 0.5)))
	
	# Etiqueta
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", btype)]
	lbl.position.y = 2.5
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.8)
	root.add_child(lbl)
	
	add_child(root)
	return root


func _make_house(parent: Node3D, wall_color: Color) -> void:
	var walls := MeshInstance3D.new()
	var w_mesh := BoxMesh.new()
	w_mesh.size = Vector3(1.8, 1.4, 1.8)
	walls.mesh = w_mesh
	walls.position.y = 0.7
	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = wall_color
	walls.material_override = w_mat
	parent.add_child(walls)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 1.4
	r_mesh.height = 1.0
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 1.9
	roof.rotation.y = PI * 0.25
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.5, 0.2, 0.1)
	roof.material_override = r_mat
	parent.add_child(roof)


func _make_cabin(parent: Node3D, color: Color) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.4, 1.0, 1.4)
	body.mesh = mesh
	body.position.y = 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	body.material_override = mat
	parent.add_child(body)
	var roof := MeshInstance3D.new()
	var r_mesh := BoxMesh.new()
	r_mesh.size = Vector3(1.6, 0.15, 1.6)
	roof.mesh = r_mesh
	roof.position.y = 1.07
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.3, 0.2, 0.1)
	roof.material_override = r_mat
	parent.add_child(roof)


func _make_well(parent: Node3D) -> void:
	var base := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 0.7
	mesh.height = 0.6
	base.mesh = mesh
	base.position.y = 0.3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.5, 0.55)
	base.material_override = mat
	parent.add_child(base)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 0.5
	r_mesh.height = 0.6
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 1.2
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.45, 0.3, 0.15)
	roof.material_override = r_mat
	parent.add_child(roof)


func _make_barn(parent: Node3D, color: Color) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, 1.6, 1.8)
	body.mesh = mesh
	body.position.y = 0.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	body.material_override = mat
	parent.add_child(body)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 1.6
	r_mesh.height = 0.8
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 2.0
	roof.rotation.y = PI * 0.25
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = color.darkened(0.3)
	roof.material_override = r_mat
	parent.add_child(roof)


## ═══ API ═══════════════════════════════════════════════════

func place_building(btype: String, pos: Vector3) -> bool:
	"""Construir edificio: verificar recursos y colocar."""
	var data: Dictionary = BD.get_building(btype)
	if data.is_empty(): return false
	
	var gm = get_node_or_null("/root/GameManager3D")
	if not gm: return false
	
	var cost: Dictionary = data.get("cost", {})
	for res in cost:
		if gm.resources.get(res, 0) < cost[res]:
			gm.emit_signal("notification",
				"❌ No hay suficiente %s (necesitas %d)" % [res, cost[res]], "danger")
			return false
	
	for res in cost:
		gm.spend_resource(res, cost[res])
	
	if _world:
		pos.y = _world.get_height(pos.x, pos.z)
	
	var _building: Dictionary = _register_building(btype, pos)
	
	# Housing: casa da +4, pozo da agua, etc.
	var provides: Dictionary = data.get("provides", {})
	if provides.has("housing"):
		gm.emit_signal("notification",
			"🏠 +%d viviendas disponibles" % provides["housing"], "success")
	if provides.has("water"):
		gm.emit_signal("notification",
			"🪣 Pozo construido — agua fresca disponible", "success")
	
	gm.emit_signal("notification",
		"🏗️ %s construido" % data.get("name", btype), "success")
	return true


func get_nearest_building(pos: Vector3, btype: String = "") -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = INF
	for b in placed_buildings:
		if not b["active"]: continue
		if btype != "" and b["type"] != btype: continue
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best


func get_camp_pos() -> Vector3:
	for b in placed_buildings:
		if b["type"] == "camp" and b["active"]:
			return b["position"]
	if _world:
		return _world.get_center()
	return Vector3(100, 0, 100)


func has_well() -> bool:
	for b in placed_buildings:
		if b["type"] == "well" and b["active"]: return true
	return false


func get_well_pos() -> Vector3:
	for b in placed_buildings:
		if b["type"] == "well" and b["active"]:
			return b["position"]
	return Vector3.ZERO


func get_housing_cap() -> int:
	var cap: int = 0
	for b in placed_buildings:
		if not b["active"]: continue
		cap += b["data"].get("provides", {}).get("housing", 0)
	return cap


func get_building_at(pos: Vector3, max_dist: float = 4.0) -> Dictionary:
	"""Buscar edificio cerca de una posición (para click UI)."""
	var best: Dictionary = {}
	var best_dist: float = max_dist
	for b in placed_buildings:
		if not b["active"]: continue
		var d: float = pos.distance_to(b["position"])
		if d < best_dist:
			best = b
			best_dist = d
	return best
