class_name BuildingVisuals
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  BuildingVisuals.gd — Creación de meshes y visuales de edificios
##  Separado del BuildingManager para mantener archivos < 500 líneas
## ═══════════════════════════════════════════════════════════

# Rutas a modelos .glb de Blender
const MODEL_LUMBERJACK: String = "res://assets/buildings/lumberjack_hut.glb"
const MODEL_HOUSE: String = "res://assets/buildings/medieval_house.glb"
const MODEL_WELL: String = "res://assets/buildings/well.glb"
const MODEL_STOREHOUSE: String = "res://assets/buildings/storehouse.glb"
const MODEL_GRANARY: String = "res://assets/buildings/granary.glb"
const MODEL_FORAGER: String = "res://assets/buildings/forager_hut.glb"
const MODEL_HUT: String = "res://assets/buildings/hut.glb"
const MODEL_MINER_HUT: String = "res://assets/buildings/miner_hut.glb"


static func create_building_visual(btype: String, pos: Vector3, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.name = "Building_%s" % btype
	
	match btype:
		"hut":
			_try_load_model(root, MODEL_HUT, 0.5)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.65, 0.5, 0.3))
		"house":
			_try_load_model(root, MODEL_HOUSE, 0.5)
			if root.get_child_count() == 0:
				make_house(root, Color(0.85, 0.7, 0.4))
		"stone_house":
			_try_load_model(root, MODEL_HOUSE, 0.65)
			if root.get_child_count() == 0:
				make_house(root, Color(0.75, 0.72, 0.68))
		"lumberjack":
			_try_load_model(root, MODEL_LUMBERJACK, 0.6)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.4, 0.25, 0.12))
		"miner_hut":
			_try_load_model(root, MODEL_MINER_HUT, 0.55)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.45, 0.42, 0.48))
		"well":
			_try_load_model(root, MODEL_WELL, 0.5)
			if root.get_child_count() == 0:
				make_well(root)
		"storehouse":
			_try_load_model(root, MODEL_STOREHOUSE, 0.45)
			if root.get_child_count() == 0:
				make_barn(root, Color(0.6, 0.45, 0.25), true)
		"granary":
			_try_load_model(root, MODEL_GRANARY, 0.25)
			if root.get_child_count() == 0:
				make_barn(root, Color(0.75, 0.65, 0.25), false)
		"forager":
			_try_load_model(root, MODEL_FORAGER, 0.5)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.35, 0.30, 0.15))
		"farm":
			make_farmhouse(root)
		_:
			make_house(root, data.get("color", Color(0.5, 0.5, 0.5)))
	
	# Etiqueta
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", btype)]
	lbl.position.y = 2.5
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.8)
	lbl.name = "Label"
	root.add_child(lbl)
	
	return root


## ═══════════════════════════════════════════════════════════
##  CARGA DE MODELOS .glb
## ═══════════════════════════════════════════════════════════

static func _try_load_model(parent: Node3D, model_path: String, model_scale: float = 1.0) -> void:
	"""Intentar cargar modelo 3D desde .glb"""
	if not ResourceLoader.exists(model_path):
		push_warning("[BuildingVisuals] Modelo no encontrado: %s" % model_path)
		return
	var packed: PackedScene = load(model_path)
	if not packed:
		push_warning("[BuildingVisuals] No se pudo cargar: %s" % model_path)
		return
	var instance := packed.instantiate()
	instance.scale = Vector3.ONE * model_scale
	parent.add_child(instance)


## ═══════════════════════════════════════════════════════════
##  MESHES DE EDIFICIOS (fallback procedural)
## ═══════════════════════════════════════════════════════════

static func make_house(parent: Node3D, wall_color: Color) -> void:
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


static func make_cabin(parent: Node3D, color: Color) -> void:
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



static func make_well(parent: Node3D) -> void:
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


static func make_barn(parent: Node3D, color: Color, large: bool = true) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.4, 1.6, 1.8) if large else Vector3(2.0, 1.4, 1.6)
	body.mesh = mesh
	body.position.y = 0.8 if large else 0.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	body.material_override = mat
	parent.add_child(body)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 1.6 if large else 1.3
	r_mesh.height = 0.8
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 2.0 if large else 1.8
	roof.rotation.y = PI * 0.25
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = color.darkened(0.3)
	roof.material_override = r_mat
	parent.add_child(roof)


static func make_farmhouse(parent: Node3D) -> void:
	"""Granja: cabaña de madera con techo de paja y cercas decorativas."""
	# Cuerpo principal (madera rústica)
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(2.0, 1.2, 1.6)
	body.mesh = mesh
	body.position.y = 0.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.4, 0.15)
	mat.roughness = 0.85
	body.material_override = mat
	parent.add_child(body)
	# Techo de paja (triángulo aplanado)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 1.5
	r_mesh.height = 0.7
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 1.55
	roof.rotation.y = PI * 0.25
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.6, 0.5, 0.2)
	r_mat.roughness = 0.95
	roof.material_override = r_mat
	parent.add_child(roof)
	# Cerca decorativa (4 postes con travesaños)
	var fence_color := Color(0.42, 0.3, 0.14)
	var fence_positions: Array = [
		Vector3(-1.8, 0, -1.5), Vector3(1.8, 0, -1.5),
		Vector3(-1.8, 0, 1.5), Vector3(1.8, 0, 1.5),
		Vector3(0.0, 0, -1.5), Vector3(0.0, 0, 1.5),
	]
	for fp in fence_positions:
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.03
		pm.bottom_radius = 0.04
		pm.height = 0.7
		pm.radial_segments = 4
		post.mesh = pm
		post.position = fp + Vector3(0, 0.35, 0)
		var f_mat := StandardMaterial3D.new()
		f_mat.albedo_color = fence_color
		post.material_override = f_mat
		parent.add_child(post)
	# Travesaño horizontal (2 lados)
	for z_pos in [-1.5, 1.5]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.6, 0.05, 0.05)
		beam.mesh = bm
		beam.position = Vector3(0, 0.45, z_pos)
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = fence_color.lightened(0.1)
		beam.material_override = b_mat
		parent.add_child(beam)


## ═══════════════════════════════════════════════════════════
##  GHOST MESHES (para BuildPlacement)
## ═══════════════════════════════════════════════════════════

static func create_ghost(btype: String, data: Dictionary) -> Node3D:
	var ghost := Node3D.new()
	ghost.name = "BuildGhost"
	
	match btype:
		"hut":
			_try_load_model(ghost, MODEL_HUT, 0.5)
			if ghost.get_child_count() == 0:
				make_cabin(ghost, Color(0.65, 0.5, 0.3))
		"house":
			make_house(ghost, Color(0.85, 0.7, 0.4))
		"stone_house":
			_try_load_model(ghost, MODEL_HOUSE, 0.65)
			if ghost.get_child_count() == 0:
				make_house(ghost, Color(0.75, 0.72, 0.68))
		"lumberjack":
			_try_load_model(ghost, MODEL_LUMBERJACK, 0.6)
			if ghost.get_child_count() == 0:
				make_cabin(ghost, Color(0.4, 0.25, 0.12))
		"miner_hut":
			_try_load_model(ghost, MODEL_MINER_HUT, 0.55)
			if ghost.get_child_count() == 0:
				make_cabin(ghost, Color(0.45, 0.42, 0.48))
		"well":
			make_well(ghost)
		"storehouse":
			_try_load_model(ghost, MODEL_STOREHOUSE, 0.45)
			if ghost.get_child_count() == 0:
				make_barn(ghost, Color(0.6, 0.45, 0.25), true)
		"granary":
			_try_load_model(ghost, MODEL_GRANARY, 0.25)
			if ghost.get_child_count() == 0:
				make_barn(ghost, Color(0.75, 0.65, 0.25), false)
		"forager":
			_try_load_model(ghost, MODEL_FORAGER, 0.5)
			if ghost.get_child_count() == 0:
				make_cabin(ghost, Color(0.35, 0.30, 0.15))
		"farm":
			make_farmhouse(ghost)
		_:
			make_house(ghost, data.get("color", Color(0.5, 0.5, 0.5)))
	
	# Etiqueta flotante
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", btype)]
	lbl.position.y = 3.0
	lbl.font_size = 24
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.7)
	lbl.name = "Label"
	ghost.add_child(lbl)
	
	return ghost


## ═══════════════════════════════════════════════════════════
##  TRANSPARENCIA
## ═══════════════════════════════════════════════════════════

static func set_transparency(node: Node3D, alpha: float) -> void:
	"""Ajustar transparencia de todos los meshes de un edificio (recursivo)."""
	if not node: return
	# Bug #112 fix: recorrer recursivamente para encontrar MeshInstance3D dentro de modelos .glb
	_set_transparency_recursive(node, alpha)


static func _set_transparency_recursive(node: Node, alpha: float) -> void:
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
		_set_transparency_recursive(child, alpha)


static func apply_material_to_meshes(node: Node3D, mat: StandardMaterial3D) -> void:
	"""Aplicar un material a todos los meshes de un nodo (recursivo)."""
	if not node: return
	# Bug #112 fix: recursivo para modelos .glb
	_apply_material_recursive(node, mat)


static func _apply_material_recursive(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for child in node.get_children():
		_apply_material_recursive(child, mat)


## ═══════════════════════════════════════════════════════════
##  ANDAMIOS (scaffolding) — durante fase de construcción
## ═══════════════════════════════════════════════════════════

static func add_scaffolding(parent: Node3D) -> Node3D:
	"""Agregar andamios de madera alrededor del edificio."""
	var scaffold := Node3D.new()
	scaffold.name = "Scaffolding"
	
	var wood_color := Color(0.45, 0.32, 0.18)
	
	# Postes verticales (4 esquinas)
	for offset in [Vector3(-1.2, 0, -1.2), Vector3(1.2, 0, -1.2),
					Vector3(-1.2, 0, 1.2), Vector3(1.2, 0, 1.2)]:
		var pole := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.04
		mesh.bottom_radius = 0.04
		mesh.height = 2.8
		pole.mesh = mesh
		pole.position = offset + Vector3(0, 1.4, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_color
		pole.material_override = mat
		scaffold.add_child(pole)
	
	# Travesaños horizontales (2 niveles)
	for y_level in [0.8, 1.8]:
		for pair in [[Vector3(-1.2, y_level, -1.2), Vector3(1.2, y_level, -1.2)],
					 [Vector3(-1.2, y_level, 1.2), Vector3(1.2, y_level, 1.2)],
					 [Vector3(-1.2, y_level, -1.2), Vector3(-1.2, y_level, 1.2)],
					 [Vector3(1.2, y_level, -1.2), Vector3(1.2, y_level, 1.2)]]:
			var beam := MeshInstance3D.new()
			var b_mesh := BoxMesh.new()
			var start: Vector3 = pair[0]
			var end: Vector3 = pair[1]
			var mid: Vector3 = (start + end) / 2.0
			var length: float = start.distance_to(end)
			if abs(start.x - end.x) > 0.1:
				b_mesh.size = Vector3(length, 0.06, 0.06)
			else:
				b_mesh.size = Vector3(0.06, 0.06, length)
			beam.mesh = b_mesh
			beam.position = mid
			var mat := StandardMaterial3D.new()
			mat.albedo_color = wood_color.lightened(0.1)
			beam.material_override = mat
			scaffold.add_child(beam)
	
	parent.add_child(scaffold)
	return scaffold


static func remove_scaffolding(parent: Node3D) -> void:
	"""Quitar andamios al completar la construcción."""
	var scaffold = parent.get_node_or_null("Scaffolding")
	if scaffold:
		scaffold.queue_free()
