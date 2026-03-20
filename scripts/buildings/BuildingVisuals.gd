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
			_try_load_model(root, MODEL_HUT, 0.75)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.65, 0.5, 0.3))
		"house":
			_try_load_model(root, MODEL_HOUSE, 0.8)
			if root.get_child_count() == 0:
				make_house(root, Color(0.85, 0.7, 0.4))
		"stone_house":
			_try_load_model(root, MODEL_HOUSE, 0.9)
			if root.get_child_count() == 0:
				make_house(root, Color(0.75, 0.72, 0.68))
		"lumberjack":
			_try_load_model(root, MODEL_LUMBERJACK, 0.85)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.4, 0.25, 0.12))
		"miner_hut":
			_try_load_model(root, MODEL_MINER_HUT, 0.8)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.45, 0.42, 0.48))
		"well":
			_try_load_model(root, MODEL_WELL, 0.7)
			if root.get_child_count() == 0:
				make_well(root)
		"storehouse":
			_try_load_model(root, MODEL_STOREHOUSE, 0.7)
			if root.get_child_count() == 0:
				make_barn(root, Color(0.6, 0.45, 0.25), true)
		"granary":
			_try_load_model(root, MODEL_GRANARY, 0.4)
			if root.get_child_count() == 0:
				make_barn(root, Color(0.75, 0.65, 0.25), false)
		"forager":
			_try_load_model(root, MODEL_FORAGER, 0.75)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.35, 0.30, 0.15))
		"farm":
			make_farmhouse(root)
		"barracks":
			make_barracks(root)
		"watchtower":
			make_watchtower(root)
		"palisade":
			make_palisade(root)
		_:
			make_house(root, data.get("color", Color(0.5, 0.5, 0.5)))
	
	# Etiqueta
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", btype)]
	lbl.position.y = 3.2
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.8)
	lbl.name = "Label"
	root.add_child(lbl)
	
	return root


static func _add_chimney_smoke(parent: Node3D, btype: String) -> void:
	"""Agregar partículas de humo encima de la chimenea."""
	var particles := GPUParticles3D.new()
	particles.name = "ChimneySmoke"
	particles.amount = 20
	particles.lifetime = 3.0
	particles.emitting = true
	particles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	
	# Posición según tipo de casa (en la chimenea, no el centro)
	match btype:
		"hut": particles.position = Vector3(0.6, 2.0, 0.0)
		"house": particles.position = Vector3(1.2, 3.8, 0.0)
		"stone_house": particles.position = Vector3(1.3, 4.2, 0.0)
	
	# Material de partículas
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 15.0
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 0.6
	mat.gravity = Vector3(0.2, 0.1, 0)  # Deriva lateral (viento)
	mat.damping_min = 1.0
	mat.damping_max = 2.0
	
	# Escala: crecen al subir
	mat.scale_min = 0.2
	mat.scale_max = 0.4
	mat.scale_curve = _create_smoke_scale_curve()
	
	# Color: gris translúcido que se desvanece
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.7, 0.7, 0.35))
	g.add_point(0.5, Color(0.75, 0.75, 0.75, 0.2))
	g.set_color(1, Color(0.8, 0.8, 0.8, 0.0))
	grad.gradient = g
	mat.color_ramp = grad
	
	particles.process_material = mat
	
	# Mesh de la partícula (quad billboard)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var quad_mat := StandardMaterial3D.new()
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.albedo_color = Color(1, 1, 1, 1)
	quad_mat.vertex_color_use_as_albedo = true
	quad.material = quad_mat
	particles.draw_pass_1 = quad
	
	parent.add_child(particles)


static func _create_smoke_scale_curve() -> CurveTexture:
	"""Curva de escala: partículas crecen al subir."""
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(0.3, 0.7))
	curve.add_point(Vector2(0.7, 1.0))
	curve.add_point(Vector2(1.0, 1.2))
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex


## ═══════════════════════════════════════════════════════════
##  CARGA DE MODELOS .glb
## ═══════════════════════════════════════════════════════════

# Cache estático de modelos para evitar load() síncrono cada vez
static var _model_cache: Dictionary = {}

static func _try_load_model(parent: Node3D, model_path: String, model_scale: float = 1.0) -> void:
	"""Intentar cargar modelo 3D desde .glb (con caché)."""
	if not _model_cache.has(model_path):
		if not ResourceLoader.exists(model_path):
			_model_cache[model_path] = null
			push_warning("[BuildingVisuals] Modelo no encontrado: %s" % model_path)
			return
		_model_cache[model_path] = load(model_path)
	var packed: PackedScene = _model_cache[model_path]
	if not packed: return
	var instance := packed.instantiate()
	instance.scale = Vector3.ONE * model_scale
	parent.add_child(instance)


## ═══════════════════════════════════════════════════════════
##  MESHES DE EDIFICIOS (fallback procedural)
## ═══════════════════════════════════════════════════════════

# Cache estático de materiales para colores fijos (techos, etc.)
static var _mat_cache: Dictionary = {}

static func _cached_mat(color: Color) -> StandardMaterial3D:
	"""Obtener o crear un material cacheado por color."""
	if _mat_cache.has(color):
		return _mat_cache[color]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	_mat_cache[color] = mat
	return mat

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
	roof.material_override = _cached_mat(Color(0.5, 0.2, 0.1))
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
	roof.material_override = _cached_mat(Color(0.3, 0.2, 0.1))
	parent.add_child(roof)



static func make_well(parent: Node3D) -> void:
	var base := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.6
	mesh.bottom_radius = 0.7
	mesh.height = 0.6
	base.mesh = mesh
	base.position.y = 0.3
	base.material_override = _cached_mat(Color(0.5, 0.5, 0.55))
	parent.add_child(base)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 0.5
	r_mesh.height = 0.6
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 1.2
	roof.material_override = _cached_mat(Color(0.45, 0.3, 0.15))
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

static func make_barracks(parent: Node3D) -> void:
	"""Cuartel: edificio militar grande con rack de armas."""
	# Cuerpo principal (más grande que una casa normal)
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.0, 1.8, 2.2)
	body.mesh = mesh
	body.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.40, 0.28, 0.15)  # Madera oscura militar
	body.material_override = mat
	parent.add_child(body)
	
	# Techo a dos aguas (pirámide 4 lados)
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 2.2
	r_mesh.height = 1.2
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 2.4
	roof.rotation.y = PI * 0.25
	var r_mat := StandardMaterial3D.new()
	r_mat.albedo_color = Color(0.30, 0.18, 0.08)  # Techo oscuro
	roof.material_override = r_mat
	parent.add_child(roof)
	
	# Puerta (rectángulo oscuro al frente)
	var door := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(0.6, 1.2, 0.05)
	door.mesh = d_mesh
	door.position = Vector3(0, 0.6, 1.11)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.18, 0.12, 0.06)
	door.material_override = d_mat
	parent.add_child(door)
	
	# Rack de armas decorativo (al lado del edificio)
	# Poste vertical izquierdo
	var post_l := MeshInstance3D.new()
	var pl_mesh := CylinderMesh.new()
	pl_mesh.top_radius = 0.03
	pl_mesh.bottom_radius = 0.04
	pl_mesh.height = 1.2
	pl_mesh.radial_segments = 5
	post_l.mesh = pl_mesh
	post_l.position = Vector3(1.8, 0.6, 0.5)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.35, 0.22, 0.10)
	post_l.material_override = post_mat
	parent.add_child(post_l)
	
	# Poste vertical derecho
	var post_r := MeshInstance3D.new()
	post_r.mesh = pl_mesh
	post_r.position = Vector3(1.8, 0.6, -0.5)
	post_r.material_override = post_mat
	parent.add_child(post_r)
	
	# Travesaño horizontal del rack
	var bar := MeshInstance3D.new()
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.05, 0.05, 1.2)
	bar.mesh = bar_mesh
	bar.position = Vector3(1.8, 1.1, 0)
	bar.material_override = post_mat
	parent.add_child(bar)
	
	# 3 "armas" colgando del rack (cilindros finos como lanzas)
	for i in range(3):
		var spear := MeshInstance3D.new()
		var s_mesh := CylinderMesh.new()
		s_mesh.top_radius = 0.01
		s_mesh.bottom_radius = 0.015
		s_mesh.height = 0.9
		s_mesh.radial_segments = 4
		spear.mesh = s_mesh
		spear.position = Vector3(1.8, 0.55, -0.35 + i * 0.35)
		spear.rotation.x = 0.1
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = Color(0.5, 0.35, 0.15)
		spear.material_override = s_mat
		parent.add_child(spear)
	
	# Bandera/estandarte (triángulo pequeño arriba)
	var flag := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(0.4, 0.3, 0.02)
	flag.mesh = f_mesh
	flag.position = Vector3(0, 3.0, 0)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.7, 0.15, 0.1)  # Bandera roja
	flag.material_override = f_mat
	parent.add_child(flag)


static func make_watchtower(parent: Node3D) -> void:
	"""Torre de Vigilancia: estructura alta con plataforma y techo."""
	var wood_color := Color(0.45, 0.32, 0.18)
	var dark_wood := Color(0.30, 0.20, 0.10)
	
	# 4 pilares verticales
	for i in range(4):
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.06
		pm.bottom_radius = 0.08
		pm.height = 3.5
		pm.radial_segments = 5
		post.mesh = pm
		var angle: float = i * TAU / 4.0 + PI * 0.25
		post.position = Vector3(cos(angle) * 0.6, 1.75, sin(angle) * 0.6)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_color
		post.material_override = mat
		parent.add_child(post)
	
	# Plataforma (caja plana elevada)
	var platform := MeshInstance3D.new()
	var pl_mesh := BoxMesh.new()
	pl_mesh.size = Vector3(1.6, 0.1, 1.6)
	platform.mesh = pl_mesh
	platform.position.y = 3.0
	var pl_mat := StandardMaterial3D.new()
	pl_mat.albedo_color = dark_wood
	platform.material_override = pl_mat
	parent.add_child(platform)
	
	# Barandal (4 lados)
	for i in range(4):
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(1.5, 0.4, 0.05) if i % 2 == 0 else Vector3(0.05, 0.4, 1.5)
		rail.mesh = rm
		var angle: float = i * TAU / 4.0
		var px: float = cos(angle) * 0.75 if i % 2 != 0 else 0.0
		var pz: float = sin(angle) * 0.75 if i % 2 == 0 else 0.0
		rail.position = Vector3(px, 3.25, pz)
		match i:
			0: rail.position.z = 0.75
			1: rail.position.x = 0.75
			2: rail.position.z = -0.75
			3: rail.position.x = -0.75
		var r_mat := StandardMaterial3D.new()
		r_mat.albedo_color = wood_color.lightened(0.1)
		rail.material_override = r_mat
		parent.add_child(rail)
	
	# Techo cónico
	var roof := MeshInstance3D.new()
	var r_mesh := CylinderMesh.new()
	r_mesh.top_radius = 0.0
	r_mesh.bottom_radius = 1.2
	r_mesh.height = 0.8
	r_mesh.radial_segments = 4
	roof.mesh = r_mesh
	roof.position.y = 3.85
	roof.rotation.y = PI * 0.25
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.35, 0.22, 0.10)
	roof.material_override = roof_mat
	parent.add_child(roof)
	
	# Bandera amarilla en la punta
	var flag := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(0.3, 0.2, 0.02)
	flag.mesh = f_mesh
	flag.position = Vector3(0.15, 4.3, 0)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.85, 0.75, 0.20)  # Bandera amarilla
	flag.material_override = f_mat
	parent.add_child(flag)
	
	# Asta de la bandera
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.015
	pole_mesh.bottom_radius = 0.015
	pole_mesh.height = 0.6
	pole_mesh.radial_segments = 4
	pole.mesh = pole_mesh
	pole.position = Vector3(0, 4.2, 0)
	pole.material_override = roof_mat
	parent.add_child(pole)


static func make_palisade(parent: Node3D) -> void:
	"""Empalizada: muralla de troncos afilados estilo fortaleza medieval."""
	var wood_color := Color(0.42, 0.30, 0.16)
	var dark_wood := Color(0.32, 0.22, 0.10)
	
	# 10 troncos verticales gruesos y altos con punta afilada
	var num_logs: int = 10
	var section_width: float = 2.0
	var spacing: float = section_width / float(num_logs - 1)
	
	for i in range(num_logs):
		var trunk := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		# Variación de altura para look orgánico (como la imagen)
		var h_var: float = randf_range(-0.15, 0.15)
		var log_height: float = 2.8 + h_var
		var log_radius: float = 0.14 + randf_range(-0.02, 0.02)
		lm.top_radius = 0.0       # Punta afilada
		lm.bottom_radius = log_radius
		lm.height = log_height
		lm.radial_segments = 6
		trunk.mesh = lm
		var x_pos: float = -section_width / 2.0 + i * spacing
		trunk.position = Vector3(x_pos, log_height / 2.0, 0)
		# Leve inclinación aleatoria (natural)
		trunk.rotation.z = randf_range(-0.03, 0.03)
		trunk.rotation.x = randf_range(-0.02, 0.02)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_color.darkened(randf_range(0, 0.2))
		mat.roughness = 0.85
		trunk.material_override = mat
		parent.add_child(trunk)
	
	# 2 travesaños horizontales gruesos (refuerzo interior)
	for y_pos in [0.7, 1.8]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(section_width + 0.2, 0.12, 0.12)
		beam.mesh = bm
		beam.position = Vector3(0, y_pos, -0.08)
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = dark_wood.lightened(0.05)
		b_mat.roughness = 0.9
		beam.material_override = b_mat
		parent.add_child(beam)
	
	# Base/cimiento: tronco horizontal en el suelo
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(section_width + 0.3, 0.1, 0.25)
	base.mesh = base_mesh
	base.position = Vector3(0, 0.05, 0)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = dark_wood
	base_mat.roughness = 0.95
	base.material_override = base_mat
	parent.add_child(base)


## ═══════════════════════════════════════════════════════════
##  GHOST MESHES (para BuildPlacement)
## ═══════════════════════════════════════════════════════════

static func create_ghost(btype: String, data: Dictionary) -> Node3D:
	"""Reutiliza create_building_visual en vez de duplicar el match."""
	var ghost := create_building_visual(btype, Vector3.ZERO, data)
	ghost.name = "BuildGhost"
	# Sobreescribir label para ghost (más grande y transparente)
	var lbl: Label3D = ghost.get_node_or_null("Label")
	if lbl:
		lbl.position.y = 3.0
		lbl.font_size = 24
		lbl.modulate = Color(1, 1, 1, 0.7)
	return ghost


## ═══════════════════════════════════════════════════════════
##  TRANSPARENCIA
## ═══════════════════════════════════════════════════════════

static func set_transparency(node: Node3D, alpha: float) -> void:
	"""Ajustar transparencia de todos los meshes de un edificio (recursivo)."""
	if not node: return
	# Recorrer recursivamente para encontrar MeshInstance3D dentro de modelos .glb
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
	# Recursivo para modelos .glb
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
