class_name FarmVisuals
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  FarmVisuals.gd — Generación procedural de meshes agrícolas
##  Cada parcela tiene un visual según su estado (FALLOW→READY)
##  Usa meshes procedurales low-poly para combinar con Kenney
## ═══════════════════════════════════════════════════════════

## Cache de meshes compartidas (no crear duplicados)
static var _soil_mesh: PlaneMesh
static var _ridge_mesh: BoxMesh
static var _seedling_mesh: SphereMesh
static var _stalk_mesh: CylinderMesh
static var _fruit_mesh: SphereMesh

## Materiales por fase (se crean una sola vez)
static var _mat_fallow: StandardMaterial3D
static var _mat_tilled: StandardMaterial3D
static var _mat_soil_wet: StandardMaterial3D


static func _ensure_meshes() -> void:
	"""Crear meshes compartidas si no existen (lazy init)."""
	if _soil_mesh: return
	
	# Parcela de tierra
	_soil_mesh = PlaneMesh.new()
	_soil_mesh.size = Vector2(1.0, 1.0)
	
	# Surco de arado (rectángulo fino)
	_ridge_mesh = BoxMesh.new()
	_ridge_mesh.size = Vector3(0.8, 0.06, 0.12)
	
	# Brote (esferita verde)
	_seedling_mesh = SphereMesh.new()
	_seedling_mesh.radius = 0.04
	_seedling_mesh.height = 0.08
	_seedling_mesh.radial_segments = 5
	_seedling_mesh.rings = 3
	
	# Tallo (cilindro fino)
	_stalk_mesh = CylinderMesh.new()
	_stalk_mesh.top_radius = 0.015
	_stalk_mesh.bottom_radius = 0.02
	_stalk_mesh.height = 0.3
	_stalk_mesh.radial_segments = 5
	
	# Fruto (esfera)
	_fruit_mesh = SphereMesh.new()
	_fruit_mesh.radius = 0.06
	_fruit_mesh.height = 0.12
	_fruit_mesh.radial_segments = 6
	_fruit_mesh.rings = 4
	
	# Materiales
	_mat_fallow = StandardMaterial3D.new()
	_mat_fallow.albedo_color = Color(0.4, 0.3, 0.18)
	_mat_fallow.roughness = 0.95
	
	_mat_tilled = StandardMaterial3D.new()
	_mat_tilled.albedo_color = Color(0.32, 0.22, 0.12)
	_mat_tilled.roughness = 0.9
	
	_mat_soil_wet = StandardMaterial3D.new()
	_mat_soil_wet.albedo_color = Color(0.22, 0.15, 0.08)
	_mat_soil_wet.roughness = 0.85


## ═══ API PRINCIPAL ═══

static func create_farm_node(farm: Dictionary, world: Node3D) -> Node3D:
	"""Crear nodo visual completo de una granja (parcelas + cerca)."""
	_ensure_meshes()
	
	var root := Node3D.new()
	root.name = "Farm_%d" % farm.get("farm_idx", 0)
	root.position = farm.get("position", Vector3.ZERO)
	
	# Crear cada parcela
	var plots: Array = farm.get("plots", [])
	for i in plots.size():
		var plot: Dictionary = plots[i]
		var plot_node: Node3D = _create_plot_node(plot, i)
		root.add_child(plot_node)
	
	# Crear cerca alrededor
	_create_fence(root, farm, world)
	
	# Label con nombre
	var lbl := Label3D.new()
	lbl.name = "FarmLabel"
	lbl.text = "🌾 Granja"
	lbl.position = Vector3(0, 2.0, 0)
	lbl.font_size = 18
	lbl.pixel_size = 0.005
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.75)
	root.add_child(lbl)
	
	return root


static func _create_plot_node(plot: Dictionary, plot_idx: int) -> Node3D:
	"""Crear nodo visual de una parcela individual."""
	var node := Node3D.new()
	node.name = "Plot_%d" % plot_idx
	
	# Posición local dentro del campo
	var local_pos: Vector3 = plot.get("local_pos", Vector3.ZERO)
	node.position = local_pos
	
	# Base de tierra (siempre visible)
	var soil := MeshInstance3D.new()
	soil.name = "Soil"
	soil.mesh = _soil_mesh
	soil.material_override = _mat_fallow
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	soil.position.y = 0.01
	node.add_child(soil)
	
	# Contenedor para crops (se actualiza según estado)
	var crop_container := Node3D.new()
	crop_container.name = "CropVisual"
	node.add_child(crop_container)
	
	return node


static func update_plot_visual(plot_node: Node3D, plot: Dictionary) -> void:
	"""Actualizar visual de una parcela según su estado actual.
	Diseño: dirty flag — solo se llama cuando plot['dirty'] == true."""
	if not is_instance_valid(plot_node): return
	
	_ensure_meshes()
	
	var soil: MeshInstance3D = plot_node.get_node_or_null("Soil")
	var crop_visual: Node3D = plot_node.get_node_or_null("CropVisual")
	if not soil or not crop_visual: return
	
	# Limpiar visuals anteriores
	for child in crop_visual.get_children():
		child.queue_free()
	
	var state: int = plot.get("state", 0)  # PlotState enum
	var moisture: int = plot.get("moisture", 50)
	
	# Pre-declarar variables reutilizadas en múltiples ramas del match
	# (GDScript no permite re-declarar var dentro de match branches)
	var crop_data: Dictionary = {}
	var crop_color: Color = Color.WHITE
	var crop_height: float = 0.4
	if plot.get("crop_type", "") != "":
		crop_data = CropDatabase.get_crop(plot.get("crop_type", ""))
	
	match state:
		0:  # FALLOW
			soil.material_override = _mat_fallow
		
		1:  # TILLED
			soil.material_override = _mat_tilled if moisture < 60 else _mat_soil_wet
			# Surcos visuales
			for i in range(3):
				var ridge := MeshInstance3D.new()
				ridge.mesh = _ridge_mesh
				ridge.material_override = _mat_tilled
				ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ridge.position = Vector3(0, 0.03, -0.25 + i * 0.25)
				crop_visual.add_child(ridge)
		
		2:  # PLANTED
			soil.material_override = _mat_soil_wet if moisture >= 40 else _mat_tilled
			# Surcos + puntos verdes (semillas brotando)
			_add_seedlings(crop_visual, Color(0.2, 0.45, 0.15), 0.03)
		
		3:  # GROWING
			soil.material_override = _mat_soil_wet if moisture >= 40 else _mat_tilled
			var grow_days: int = crop_data.get("grow_days", 5)
			var growth_day: int = plot.get("growth_day", 0)
			var progress: float = clampf(float(growth_day) / float(maxi(grow_days, 1)), 0.0, 1.0)
			crop_color = crop_data.get("color_growing", Color(0.2, 0.5, 0.15))
			crop_height = crop_data.get("visual_height", 0.4)
			_add_growing_plants(crop_visual, crop_color, progress, crop_height)
		
		4:  # READY
			soil.material_override = _mat_tilled
			crop_color = crop_data.get("color_ready", Color(0.8, 0.7, 0.2))
			crop_height = crop_data.get("visual_height", 0.4)
			_add_ready_plants(crop_visual, crop_color, crop_height, plot.get("crop_type", ""))
		
		5:  # ROTTEN
			soil.material_override = _mat_fallow
			crop_color = crop_data.get("color_rotten", Color(0.3, 0.2, 0.1))
			_add_rotten_plants(crop_visual, crop_color)


static func _add_seedlings(container: Node3D, col: Color, scale_y: float) -> void:
	"""Brotes pequeñitos."""
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.7
	for i in range(6):
		var s := MeshInstance3D.new()
		s.mesh = _seedling_mesh
		s.material_override = mat
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = Vector3(
			randf_range(-0.35, 0.35),
			scale_y,
			randf_range(-0.35, 0.35)
		)
		container.add_child(s)


static func _add_growing_plants(container: Node3D, col: Color, progress: float, max_height: float) -> void:
	"""Tallos creciendo — escala proporcional al progreso."""
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.6
	var h: float = max_height * maxf(progress, 0.15)
	for i in range(5):
		var stalk := MeshInstance3D.new()
		stalk.mesh = _stalk_mesh
		stalk.material_override = mat
		stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stalk.scale = Vector3(1.0, h / 0.3, 1.0)
		stalk.position = Vector3(
			randf_range(-0.3, 0.3),
			h * 0.5,
			randf_range(-0.3, 0.3)
		)
		container.add_child(stalk)


static func _add_ready_plants(container: Node3D, col: Color, height: float, crop_type: String) -> void:
	"""Plantas listas para cosechar — tallos + frutos coloreados."""
	var stalk_mat := StandardMaterial3D.new()
	stalk_mat.albedo_color = Color(0.3, 0.5, 0.15)
	stalk_mat.roughness = 0.6
	
	var fruit_mat := StandardMaterial3D.new()
	fruit_mat.albedo_color = col
	fruit_mat.roughness = 0.5
	fruit_mat.emission_enabled = true
	fruit_mat.emission = col * 0.3
	fruit_mat.emission_energy_multiplier = 0.2
	
	for i in range(4):
		var plant := Node3D.new()
		plant.position = Vector3(
			randf_range(-0.3, 0.3),
			0,
			randf_range(-0.3, 0.3)
		)
		# Tallo
		var stalk := MeshInstance3D.new()
		stalk.mesh = _stalk_mesh
		stalk.material_override = stalk_mat
		stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stalk.scale = Vector3(1.0, height / 0.3, 1.0)
		stalk.position.y = height * 0.5
		plant.add_child(stalk)
		
		# Fruto en la punta
		var fruit := MeshInstance3D.new()
		fruit.mesh = _fruit_mesh
		fruit.material_override = fruit_mat
		fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Escala del fruto según tipo
		var fruit_scale: float = 1.0
		match crop_type:
			"pumpkin": fruit_scale = 2.5
			"cabbage": fruit_scale = 1.8
			"wheat": fruit_scale = 0.7
		fruit.scale = Vector3.ONE * fruit_scale
		fruit.position.y = height
		plant.add_child(fruit)
		
		container.add_child(plant)


static func _add_rotten_plants(container: Node3D, col: Color) -> void:
	"""Plantas podridas — marchitas, caídas."""
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	for i in range(3):
		var stalk := MeshInstance3D.new()
		stalk.mesh = _stalk_mesh
		stalk.material_override = mat
		stalk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stalk.scale = Vector3(1.0, 0.5, 1.0)
		stalk.rotation.x = randf_range(-0.4, -0.8)  # Inclinados (marchitos)
		stalk.position = Vector3(
			randf_range(-0.3, 0.3),
			0.05,
			randf_range(-0.3, 0.3)
		)
		container.add_child(stalk)


static func _create_fence(root: Node3D, farm: Dictionary, world: Node3D) -> void:
	"""Crear cerca simple alrededor del campo con primitivas."""
	var size_x: int = farm.get("size_x", 4)
	var size_z: int = farm.get("size_z", 4)
	var spacing: float = farm.get("spacing", 1.2)
	var half_x: float = size_x * spacing * 0.5 + 0.3
	var half_z: float = size_z * spacing * 0.5 + 0.3
	
	var fence_mat := StandardMaterial3D.new()
	fence_mat.albedo_color = Color(0.5, 0.35, 0.15)
	fence_mat.roughness = 0.85
	
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.03
	post_mesh.bottom_radius = 0.04
	post_mesh.height = 0.6
	post_mesh.radial_segments = 5
	
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(spacing, 0.04, 0.03)
	
	# Postes en las esquinas y a lo largo del perímetro
	var positions: Array[Vector3] = []
	# Bordes X (frente y atrás)
	for i in range(size_x + 1):
		var x: float = -half_x + i * spacing + spacing * 0.1
		positions.append(Vector3(x, 0.3, -half_z))
		positions.append(Vector3(x, 0.3, half_z))
	# Bordes Z (lados)
	for i in range(1, size_z):
		var z: float = -half_z + i * spacing + spacing * 0.1
		positions.append(Vector3(-half_x, 0.3, z))
		positions.append(Vector3(half_x, 0.3, z))
	
	for pos in positions:
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.material_override = fence_mat
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		post.position = pos
		root.add_child(post)
	
	# Rieles horizontales entre postes (simplificado: solo bordes)
	for i in range(size_x):
		var x: float = -half_x + (i + 0.5) * spacing + spacing * 0.1
		for z_edge in [-half_z, half_z]:
			var rail := MeshInstance3D.new()
			rail.mesh = rail_mesh
			rail.material_override = fence_mat
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail.position = Vector3(x, 0.35, z_edge)
			root.add_child(rail)
			# Segundo riel más bajo
			var rail2 := MeshInstance3D.new()
			rail2.mesh = rail_mesh
			rail2.material_override = fence_mat
			rail2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rail2.position = Vector3(x, 0.2, z_edge)
			root.add_child(rail2)
