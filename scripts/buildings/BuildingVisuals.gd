class_name BuildingVisuals
extends RefCounted

const MODEL_LUMBERJACK: String = "res://assets/buildings/lumberjack_hut.glb"
const MODEL_HOUSE: String = "res://assets/buildings/medieval_house.glb"
const MODEL_WELL: String = "res://assets/buildings/well.glb"
const MODEL_STOREHOUSE: String = "res://assets/buildings/storehouse.glb"
const MODEL_GRANARY: String = "res://assets/buildings/granary.glb"
const MODEL_FORAGER: String = "res://assets/buildings/forager_hut.glb"
const MODEL_HUT: String = "res://assets/buildings/hut.glb"
## Kit de Salmar (tools/blender/salmar_kit.py): misma paleta y escala real en metros.
const MODEL_SALMAR_HUT: String = "res://assets/buildings/salmar/hut.glb"
const MODEL_SALMAR_HOUSE: String = "res://assets/buildings/salmar/house.glb"
const MODEL_SALMAR_STONE_HOUSE: String = "res://assets/buildings/salmar/stone_house.glb"
const MODEL_MINER_HUT: String = "res://assets/buildings/miner_hut.glb"
const MODEL_PALISADE: String = "res://assets/buildings/palisade.glb"
const MODEL_PALISADE_DESTROYED: String = "res://assets/buildings/palisade_destroyed.glb"
const MODEL_PALISADE_POST: String = "res://assets/buildings/palisade_post.glb"
const MODEL_PALISADE_GATE: String = "res://assets/buildings/palisade_gate.glb"
const MODEL_CAMP_TENT: String = "res://assets/kenney/tent_detailedOpen.glb"
const MODEL_CAMP_FIRE: String = "res://assets/kenney/campfire_stones.glb"
## Campamento del naufragio en el estilo nuevo (salmar_kit.py: la vela sobre un remo y la
## fogata con trípode). Si faltan, quedan la carpa y la fogata de Kenney.
const MODEL_SALMAR_CAMP_TENT: String = "res://assets/buildings/salmar/camp_tent.glb"
const MODEL_SALMAR_CAMP_FIRE: String = "res://assets/buildings/salmar/camp_fire.glb"

## Kit de Salmar: si existe assets/buildings/salmar/<tipo>.glb se usa ese modelo
## (tools/blender/salmar_kit.py). Faro y campamento tienen su propia lógica.
const SALMAR_DIR: String = "res://assets/buildings/salmar/"
const SALMAR_SKIP: Array[String] = ["lighthouse", "lighthouse_ruin", "camp"]

static func create_building_visual(btype: String, pos: Vector3, data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.name = "Building_%s" % btype
	if not btype in SALMAR_SKIP and ResourceLoader.exists(SALMAR_DIR + btype + ".glb"):
		_try_load_model(root, SALMAR_DIR + btype + ".glb", 1.0)
		if root.get_child_count() > 0:
			_attach_kit_animation(root)
			_add_building_label(root, btype, data)
			return root
	
	match btype:
		"hut":
			_try_load_model(root, MODEL_SALMAR_HUT, 1.0)
			if root.get_child_count() == 0:
				_try_load_model(root, MODEL_HUT, 0.75)
			if root.get_child_count() == 0:
				make_cabin(root, Color(0.65, 0.5, 0.3))
		"house":
			_try_load_model(root, MODEL_SALMAR_HOUSE, 1.0)
			if root.get_child_count() == 0:
				_try_load_model(root, MODEL_HOUSE, 0.8)
			if root.get_child_count() == 0:
				make_house(root, Color(0.85, 0.7, 0.4))
		"stone_house":
			_try_load_model(root, MODEL_SALMAR_STONE_HOUSE, 1.0)
			if root.get_child_count() == 0:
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
			_try_load_model(root, MODEL_PALISADE, 1.0)
			if root.get_child_count() == 0:
				make_palisade(root)
			_add_palisade_collision(root)
		"palisade_post":
			_try_load_model(root, MODEL_PALISADE_POST, 1.0)
			if root.get_child_count() == 0:
				_make_fallback_post(root)
			_add_palisade_collision(root)
		"palisade_gate":
			_try_load_model(root, MODEL_PALISADE_GATE, 1.0)
			if root.get_child_count() == 0:
				make_palisade_gate_fallback(root)
			_add_gate_collision(root)
		"blacksmith":
			make_blacksmith(root)
		"hunter_hut":
			make_hunter_hut(root)
		"mill":
			make_mill(root)
		"bakery":
			make_bakery(root)
		"tannery":
			make_tannery(root)
		"lighthouse":
			LighthouseVisual.build(root, false)
		"saltworks":
			SalmarVisuals.make_saltworks(root)
		"latrine":
			SalmarVisuals.make_latrine(root)
		"herbalist":
			SalmarVisuals.make_herbalist(root)
		"dock":
			make_dock(root)
		"camp":
			_make_camp_visual(root)
		_:
			make_house(root, data.get("color", Color(0.5, 0.5, 0.5)))
	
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


## Etiqueta de los modelos del kit (más altos que los procedurales).
static func _add_building_label(root: Node3D, btype: String, data: Dictionary) -> void:
	var lbl := Label3D.new()
	lbl.text = "%s %s" % [data.get("icon", "🏠"), data.get("name", btype)]
	lbl.position.y = 7.0
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.8)
	lbl.name = "Label"
	root.add_child(lbl)

static func make_dock(parent: Node3D) -> void:
	## Muelle medieval procedural:
	##   - Plataforma de tablones (8m x 3m) que se extiende hacia el mar (+Z)
	##   - 3 filas de 2 pilotes cada una (sumergidos en el agua)
	##   - 2 bollards de amarre en el extremo distal
	##   - Escalera de madera hacia el agua en el lado
	##   - Farol al final del muelle
	var wood_dark := Color(0.32, 0.22, 0.10)
	var wood_mid  := Color(0.42, 0.30, 0.16)
	var wood_wet  := Color(0.28, 0.18, 0.08)  ## Pilotes en el agua
	var stone_col := Color(0.55, 0.52, 0.50)

	# ── Plataforma principal (tablones) ──────────────────────────────
	# 3 segmentos de 8m de largo x 1m cada uno para simular tablones individuales
	for tx in range(3):
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.92, 0.12, 8.0)
		plank.mesh = pm
		plank.position = Vector3(-0.96 + tx * 0.96, 0.26, 4.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_mid.lightened(tx * 0.04)
		mat.roughness = 0.9
		plank.material_override = mat
		parent.add_child(plank)

	# ── Vigas transversales (corren en X, cada 2m a lo largo de Z) ───
	for vz in [0.5, 2.0, 4.0, 6.2, 7.8]:
		var viga := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(3.0, 0.14, 0.22)
		viga.mesh = vm
		viga.position = Vector3(0, 0.16, vz)
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = wood_dark
		vmat.roughness = 0.92
		viga.material_override = vmat
		parent.add_child(viga)

	# ── Pilotes (6 postes sumergidos) ────────────────────────────────
	var pile_positions: Array = [
		Vector3(-1.2, -1.5, 1.5), Vector3(1.2, -1.5, 1.5),
		Vector3(-1.2, -1.5, 4.0), Vector3(1.2, -1.5, 4.0),
		Vector3(-1.2, -1.5, 7.0), Vector3(1.2, -1.5, 7.0),
	]
	for pp in pile_positions:
		var pile := MeshInstance3D.new()
		var pcm := CylinderMesh.new()
		pcm.top_radius    = 0.12
		pcm.bottom_radius = 0.15
		pcm.height        = 3.5
		pcm.radial_segments = 6
		pile.mesh = pcm
		pile.position = pp
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = wood_wet
		pmat.roughness = 0.95
		pile.material_override = pmat
		parent.add_child(pile)

	# ── Pasamanos laterales ─────────────────────────────────────────
	for side in [-1.35, 1.35]:
		# Postes del pasamanos
		for pz in [0.3, 2.0, 4.0, 6.5, 7.6]:
			var rp := MeshInstance3D.new()
			var rpm := CylinderMesh.new()
			rpm.top_radius = 0.04
			rpm.bottom_radius = 0.04
			rpm.height = 1.0
			rpm.radial_segments = 5
			rp.mesh = rpm
			rp.position = Vector3(side, 0.8, pz)
			var rpmat := StandardMaterial3D.new()
			rpmat.albedo_color = wood_mid.lightened(0.1)
			rp.material_override = rpmat
			parent.add_child(rp)
		# Rail horizontal
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.05, 0.05, 7.0)
		rail.mesh = rm
		rail.position = Vector3(side, 1.25, 4.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = wood_mid
		rail.material_override = rmat
		parent.add_child(rail)

	# ── Bollards de amarre (extremo del muelle, lado mar) ───────────
	for bx in [-0.9, 0.9]:
		var bollard := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius    = 0.16
		bm.bottom_radius = 0.14
		bm.height        = 0.65
		bm.radial_segments = 8
		bollard.mesh = bm
		bollard.position = Vector3(bx, 0.6, 7.8)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = stone_col
		bollard.material_override = bmat
		parent.add_child(bollard)
		# Sombrero del bollard
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius    = 0.22
		cap_mesh.bottom_radius = 0.18
		cap_mesh.height        = 0.12
		cap_mesh.radial_segments = 8
		cap.mesh = cap_mesh
		cap.position = Vector3(bx, 0.97, 7.8)
		cap.material_override = bmat
		parent.add_child(cap)

	# ── Farol al final del muelle ──────────────────────────────────
	var lamp_pole := MeshInstance3D.new()
	var lp_mesh := CylinderMesh.new()
	lp_mesh.top_radius = 0.03
	lp_mesh.bottom_radius = 0.04
	lp_mesh.height = 2.2
	lamp_pole.mesh = lp_mesh
	lamp_pole.position = Vector3(0, 1.5, 7.6)
	var lp_mat := StandardMaterial3D.new()
	lp_mat.albedo_color = stone_col.darkened(0.2)
	lamp_pole.material_override = lp_mat
	parent.add_child(lamp_pole)

	var lantern := MeshInstance3D.new()
	var ln_mesh := BoxMesh.new()
	ln_mesh.size = Vector3(0.25, 0.28, 0.25)
	lantern.mesh = ln_mesh
	lantern.position = Vector3(0, 2.75, 7.6)
	var ln_mat := StandardMaterial3D.new()
	ln_mat.albedo_color = Color(0.92, 0.78, 0.30)
	ln_mat.emission_enabled = true
	ln_mat.emission = Color(1.0, 0.85, 0.40)
	ln_mat.emission_energy_multiplier = 1.5
	ln_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ln_mat.albedo_color.a = 0.85
	lantern.material_override = ln_mat
	parent.add_child(lantern)

	# ── Rampa de tierra (pequeño escalón de piedra al inicio) ──────
	var ramp := MeshInstance3D.new()
	var ramp_mesh := BoxMesh.new()
	ramp_mesh.size = Vector3(2.8, 0.25, 1.2)
	ramp.mesh = ramp_mesh
	ramp.position = Vector3(0, 0.1, -0.2)
	var ramp_mat := StandardMaterial3D.new()
	ramp_mat.albedo_color = stone_col.darkened(0.15)
	ramp_mat.roughness = 0.95
	ramp.material_override = ramp_mat
	parent.add_child(ramp)

	# ── Señal de muelle (poste + tablilla) ─────────────────────────
	var sign_pole := MeshInstance3D.new()
	var sp_mesh := CylinderMesh.new()
	sp_mesh.top_radius = 0.025
	sp_mesh.bottom_radius = 0.025
	sp_mesh.height = 1.5
	sign_pole.mesh = sp_mesh
	sign_pole.position = Vector3(-1.4, 1.05, 0.0)
	sign_pole.material_override = _cached_mat(wood_dark)
	parent.add_child(sign_pole)

	var sign_board := MeshInstance3D.new()
	var sb_mesh := BoxMesh.new()
	sb_mesh.size = Vector3(0.6, 0.3, 0.04)
	sign_board.mesh = sb_mesh
	sign_board.position = Vector3(-1.4, 1.75, 0.0)
	var sb_mat := StandardMaterial3D.new()
	sb_mat.albedo_color = Color(0.6, 0.45, 0.20)
	sign_board.material_override = sb_mat
	parent.add_child(sign_board)

static func _add_chimney_smoke(parent: Node3D, btype: String) -> void:
	"""Agregar partículas de humo encima de la chimenea."""
	var particles := GPUParticles3D.new()
	particles.name = "ChimneySmoke"
	particles.amount = 20
	particles.lifetime = 3.0
	particles.emitting = true
	particles.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	
	match btype:
		"hut": particles.position = Vector3(0.6, 2.0, 0.0)
		"house": particles.position = Vector3(1.2, 3.8, 0.0)
		"stone_house": particles.position = Vector3(1.3, 4.2, 0.0)
	
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 15.0
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 0.6
	mat.gravity = Vector3(0.2, 0.1, 0)
	mat.damping_min = 1.0
	mat.damping_max = 2.0
	
	mat.scale_min = 0.2
	mat.scale_max = 0.4
	mat.scale_curve = _create_smoke_scale_curve()
	
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.7, 0.7, 0.7, 0.35))
	g.add_point(0.5, Color(0.75, 0.75, 0.75, 0.2))
	g.set_color(1, Color(0.8, 0.8, 0.8, 0.0))
	grad.gradient = g
	mat.color_ramp = grad
	
	particles.process_material = mat
	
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

static var _model_cache: Dictionary = {}

## Piezas animadas del kit: el script de Blender las deja como nodos propios
## con el pivote en su eje (hoy, las aspas del molino).
static func _attach_kit_animation(root: Node3D) -> void:
	var aspas := root.find_child("Aspas", true, false) as Node3D
	if aspas:
		var spin = load("res://scripts/buildings/SpinningPart.gd").new()
		spin.name = "GiroAspas"
		spin.target = aspas
		spin.axis = Vector3.FORWARD
		root.add_child(spin)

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
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.0, 1.8, 2.2)
	body.mesh = mesh
	body.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.40, 0.28, 0.15)
	body.material_override = mat
	parent.add_child(body)
	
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
	r_mat.albedo_color = Color(0.30, 0.18, 0.08)
	roof.material_override = r_mat
	parent.add_child(roof)
	
	var door := MeshInstance3D.new()
	var d_mesh := BoxMesh.new()
	d_mesh.size = Vector3(0.6, 1.2, 0.05)
	door.mesh = d_mesh
	door.position = Vector3(0, 0.6, 1.11)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color(0.18, 0.12, 0.06)
	door.material_override = d_mat
	parent.add_child(door)
	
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
	
	var post_r := MeshInstance3D.new()
	post_r.mesh = pl_mesh
	post_r.position = Vector3(1.8, 0.6, -0.5)
	post_r.material_override = post_mat
	parent.add_child(post_r)
	
	var bar := MeshInstance3D.new()
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.05, 0.05, 1.2)
	bar.mesh = bar_mesh
	bar.position = Vector3(1.8, 1.1, 0)
	bar.material_override = post_mat
	parent.add_child(bar)
	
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
	
	var flag := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(0.4, 0.3, 0.02)
	flag.mesh = f_mesh
	flag.position = Vector3(0, 3.0, 0)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.7, 0.15, 0.1)
	flag.material_override = f_mat
	parent.add_child(flag)

static func make_watchtower(parent: Node3D) -> void:
	"""Torre de Vigilancia: estructura alta con plataforma y techo."""
	var wood_color := Color(0.45, 0.32, 0.18)
	var dark_wood := Color(0.30, 0.20, 0.10)
	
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
	
	var platform := MeshInstance3D.new()
	var pl_mesh := BoxMesh.new()
	pl_mesh.size = Vector3(1.6, 0.1, 1.6)
	platform.mesh = pl_mesh
	platform.position.y = 3.0
	var pl_mat := StandardMaterial3D.new()
	pl_mat.albedo_color = dark_wood
	platform.material_override = pl_mat
	parent.add_child(platform)
	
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
	
	var flag := MeshInstance3D.new()
	var f_mesh := BoxMesh.new()
	f_mesh.size = Vector3(0.3, 0.2, 0.02)
	flag.mesh = f_mesh
	flag.position = Vector3(0.15, 4.3, 0)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.85, 0.75, 0.20)
	flag.material_override = f_mat
	parent.add_child(flag)
	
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
	"""Empalizada: muro sólido de madera con puntas afiladas arriba."""
	var wood_color := Color(0.42, 0.30, 0.16)
	var dark_wood := Color(0.32, 0.22, 0.10)
	var section_width: float = 2.0
	
	var wall := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(section_width + 0.1, 2.2, 0.28)
	wall.mesh = wm
	wall.position = Vector3(0, 1.1, 0)
	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = wood_color
	w_mat.roughness = 0.85
	wall.material_override = w_mat
	parent.add_child(wall)
	
	var num_tips: int = 8
	var tip_spacing: float = section_width / float(num_tips - 1)
	for i in range(num_tips):
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		var h_var: float = randf_range(-0.08, 0.08)
		tm.top_radius = 0.0
		tm.bottom_radius = 0.11 + randf_range(-0.015, 0.015)
		tm.height = 0.6 + h_var
		tm.radial_segments = 5
		tip.mesh = tm
		tip.position = Vector3(
			-section_width / 2.0 + i * tip_spacing,
			2.2 + (0.6 + h_var) / 2.0,
			0
		)
		tip.rotation.z = randf_range(-0.04, 0.04)
		var t_mat := StandardMaterial3D.new()
		t_mat.albedo_color = wood_color.darkened(randf_range(0, 0.15))
		t_mat.roughness = 0.85
		tip.material_override = t_mat
		parent.add_child(tip)
	
	for y_pos in [0.6, 1.6]:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(section_width + 0.2, 0.12, 0.12)
		beam.mesh = bm
		beam.position = Vector3(0, y_pos, -0.18)
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = dark_wood.lightened(0.05)
		b_mat.roughness = 0.9
		beam.material_override = b_mat
		parent.add_child(beam)
	
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(section_width + 0.15, 0.1, 0.30)
	base.mesh = base_mesh
	base.position = Vector3(0, 0.05, 0)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = dark_wood
	base_mat.roughness = 0.95
	base.material_override = base_mat
	parent.add_child(base)

static func _make_fallback_post(parent: Node3D) -> void:
	"""Poste procedural (fallback si no hay palisade_post.glb)."""
	var wood_color := Color(0.35, 0.24, 0.12)
	
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.13
	cm.bottom_radius = 0.16
	cm.height = 2.7
	cm.radial_segments = 8
	trunk.mesh = cm
	trunk.position = Vector3(0, 1.35, 0)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = wood_color
	t_mat.roughness = 0.90
	trunk.material_override = t_mat
	parent.add_child(trunk)
	
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0
	tm.bottom_radius = 0.13
	tm.height = 0.5
	tm.radial_segments = 8
	tip.mesh = tm
	tip.position = Vector3(0, 2.7 + 0.25, 0)
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(0.52, 0.40, 0.22)
	tip_mat.roughness = 0.78
	tip.material_override = tip_mat
	parent.add_child(tip)

static func create_ghost(btype: String, data: Dictionary) -> Node3D:
	"""Reutiliza create_building_visual en vez de duplicar el match."""
	var ghost := create_building_visual(btype, Vector3.ZERO, data)
	ghost.name = "BuildGhost"
	var lbl: Label3D = ghost.get_node_or_null("Label")
	if lbl:
		lbl.position.y = 3.0
		lbl.font_size = 24
		lbl.modulate = Color(1, 1, 1, 0.7)
	return ghost

static func set_transparency(node: Node3D, alpha: float) -> void:
	"""Ajustar transparencia de todos los meshes de un edificio (recursivo)."""
	if not node: return
	_set_transparency_recursive(node, alpha)

static func _set_transparency_recursive(node: Node, alpha: float) -> void:
	# Se usa la transparencia de la INSTANCIA (GeometryInstance3D.transparency), no la
	# del material: los materiales están cacheados y compartidos entre edificios, y
	# cambiarles el alfa dejaba translúcidos los techos de todos los edificios
	# terminados. Además así funciona con los modelos .glb, que no tienen override.
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = clampf(1.0 - alpha, 0.0, 1.0) if alpha < 0.99 else 0.0
	for child in node.get_children():
		_set_transparency_recursive(child, alpha)

static func apply_material_to_meshes(node: Node3D, mat: StandardMaterial3D) -> void:
	"""Aplicar un material a todos los meshes de un nodo (recursivo)."""
	if not node: return
	_apply_material_recursive(node, mat)

static func _apply_material_recursive(node: Node, mat: StandardMaterial3D) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for child in node.get_children():
		_apply_material_recursive(child, mat)

static func add_scaffolding(parent: Node3D) -> Node3D:
	"""Agregar andamios de madera alrededor del edificio."""
	var scaffold := Node3D.new()
	scaffold.name = "Scaffolding"
	
	var wood_color := Color(0.45, 0.32, 0.18)
	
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

static func _add_palisade_collision(parent: Node3D) -> void:
	"""Agregar colisión física a la empalizada (bloquea aldeanos/entidades)."""
	var body := StaticBody3D.new()
	body.name = "PalisadeCollision"
	body.collision_layer = 4
	body.collision_mask = 0
	
	var shape := CollisionShape3D.new()
	shape.name = "WallShape"
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 3.0, 0.8)
	shape.shape = box
	shape.position = Vector3(0, 1.5, 0)
	
	body.add_child(shape)
	parent.add_child(body)

static func destroy_palisade(parent: Node3D) -> void:
	"""Reemplazar empalizada intacta por modelo destruido y quitar colisión."""
	var collision = parent.get_node_or_null("PalisadeCollision")
	if collision:
		collision.queue_free()
	
	var children_to_remove: Array = []
	for child in parent.get_children():
		if child.name == "PalisadeCollision": continue
		if child is Label3D: continue
		if child.name == "ProgressUI": continue
		children_to_remove.append(child)
	
	for child in children_to_remove:
		child.queue_free()
	
	if not _model_cache.has(MODEL_PALISADE_DESTROYED):
		if ResourceLoader.exists(MODEL_PALISADE_DESTROYED):
			_model_cache[MODEL_PALISADE_DESTROYED] = load(MODEL_PALISADE_DESTROYED)
		else:
			_model_cache[MODEL_PALISADE_DESTROYED] = null
	
	var packed: PackedScene = _model_cache.get(MODEL_PALISADE_DESTROYED)
	if packed:
		var destroyed_model: Node3D = packed.instantiate()
		destroyed_model.name = "DestroyedModel"
		parent.add_child(destroyed_model)
	else:
		var fallback := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2.0, 0.3, 0.3)
		fallback.mesh = mesh
		fallback.position = Vector3(0, 0.15, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.2, 0.15, 0.08)
		mat.roughness = 0.95
		fallback.material_override = mat
		fallback.name = "DestroyedModel"
		parent.add_child(fallback)
	
	var lbl: Label3D = null
	for child in parent.get_children():
		if child is Label3D:
			lbl = child
			break
	if lbl:
		lbl.text = "💀 Empalizada (destruida)"
		lbl.position.y = 1.5
		lbl.modulate = Color(0.8, 0.3, 0.2, 0.7)

static func make_palisade_gate_fallback(parent: Node3D) -> void:
	"""Puerta fallback procedural (si no hay palisade_gate.glb)."""
	var wood_color := Color(0.42, 0.30, 0.16)
	var dark_wood := Color(0.32, 0.22, 0.10)
	
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.16
		pm.bottom_radius = 0.20
		pm.height = 2.8
		pm.radial_segments = 6
		post.mesh = pm
		post.position = Vector3(side * 1.2, 1.4, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_color
		post.material_override = mat
		parent.add_child(post)
		
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.14
		tm.height = 0.5
		tm.radial_segments = 6
		tip.mesh = tm
		tip.position = Vector3(side * 1.2, 3.05, 0)
		tip.material_override = _cached_mat(Color(0.58, 0.45, 0.25))
		parent.add_child(tip)
	
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(2.8, 0.14, 0.14)
	lintel.mesh = lm
	lintel.position = Vector3(0, 2.5, 0)
	lintel.material_override = _cached_mat(dark_wood)
	parent.add_child(lintel)
	
	for side_idx in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		var leaf_mesh := BoxMesh.new()
		leaf_mesh.size = Vector3(1.0, 2.2, 0.12)
		leaf.mesh = leaf_mesh
		leaf.position = Vector3(side_idx * 0.55, 1.1, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = wood_color.lightened(0.05)
		leaf.material_override = mat
		parent.add_child(leaf)

static func _add_gate_collision(parent: Node3D) -> void:
	"""Colisión para la puerta. Se desactiva completamente cuando se abre."""
	var body := StaticBody3D.new()
	body.name = "GateCollision"
	body.collision_layer = 4
	body.collision_mask = 0
	
	var shape := CollisionShape3D.new()
	shape.name = "GateShape"
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.0, 0.8)
	shape.shape = box
	shape.position = Vector3(0, 1.5, 0)
	
	body.add_child(shape)
	parent.add_child(body)

static func set_gate_collision_enabled(parent: Node3D, enabled: bool) -> void:
	"""Activar/desactivar TODA la colisión de la puerta (layer + shape disabled)."""
	var body = parent.get_node_or_null("GateCollision")
	if body:
		body.collision_layer = 4 if enabled else 0
		var shape = body.get_node_or_null("GateShape")
		if shape:
			shape.disabled = not enabled

static func find_gate_animation_player(parent: Node3D) -> AnimationPlayer:
	"""Buscar AnimationPlayer dentro del modelo .glb de la puerta (recursivo)."""
	return _find_anim_player_recursive(parent)

static func _find_anim_player_recursive(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var result := _find_anim_player_recursive(child)
		if result:
			return result
	return null
static func make_blacksmith(parent: Node3D) -> void:
	"""Herrería medieval: paredes de piedra oscura, chimenea y yunque."""
	var stone_color := Color(0.32, 0.28, 0.25)
	var dark_stone  := Color(0.22, 0.18, 0.16)
	var iron_color  := Color(0.30, 0.30, 0.32)

	# Cuerpo principal — piedra oscura y ancha
	var body := MeshInstance3D.new()
	var bm   := BoxMesh.new()
	bm.size = Vector3(2.2, 1.5, 1.8)
	body.mesh = bm
	body.position.y = 0.75
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = stone_color
	b_mat.roughness = 0.95
	body.material_override = b_mat
	parent.add_child(body)

	# Techo bajo — tablas oscuras
	var roof := MeshInstance3D.new()
	var rm   := CylinderMesh.new()
	rm.top_radius  = 0.0
	rm.bottom_radius = 1.5
	rm.height = 0.7
	rm.radial_segments = 4
	roof.mesh = rm
	roof.position.y = 1.85
	roof.rotation.y = PI * 0.25
	roof.material_override = _cached_mat(Color(0.20, 0.14, 0.08))
	parent.add_child(roof)

	# Chimenea de piedra — característica de herrería
	var chimney := MeshInstance3D.new()
	var cm      := BoxMesh.new()
	cm.size = Vector3(0.35, 1.0, 0.35)
	chimney.mesh = cm
	chimney.position = Vector3(0.55, 2.0, 0.3)
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = dark_stone
	c_mat.roughness = 0.98
	chimney.material_override = c_mat
	parent.add_child(chimney)

	# Yunque pequeño frente al edificio
	var anvil_base := MeshInstance3D.new()
	var ab_mesh    := BoxMesh.new()
	ab_mesh.size = Vector3(0.35, 0.15, 0.22)
	anvil_base.mesh = ab_mesh
	anvil_base.position = Vector3(0.8, 0.08, 0.7)
	anvil_base.material_override = _cached_mat(iron_color)
	parent.add_child(anvil_base)

	var anvil_top := MeshInstance3D.new()
	var at_mesh   := BoxMesh.new()
	at_mesh.size = Vector3(0.28, 0.12, 0.18)
	anvil_top.mesh = at_mesh
	anvil_top.position = Vector3(0.8, 0.20, 0.68)
	anvil_top.material_override = _cached_mat(iron_color.lightened(0.1))
	parent.add_child(anvil_top)

	# Puerta negra de hierro
	var door := MeshInstance3D.new()
	var dm   := BoxMesh.new()
	dm.size = Vector3(0.55, 1.1, 0.05)
	door.mesh = dm
	door.position = Vector3(0, 0.55, 0.91)
	door.material_override = _cached_mat(Color(0.12, 0.10, 0.09))
	parent.add_child(door)
static func make_hunter_hut(parent: Node3D) -> void:
	"""Cabaña del cazador: estructura de madera oscura con piel colgada y arco decorativo."""
	var wood_color  := Color(0.35, 0.22, 0.13)
	var dark_wood   := Color(0.22, 0.14, 0.08)
	var hide_color  := Color(0.72, 0.58, 0.38)

	# Cabaña principal — madera rústica oscura
	var body := MeshInstance3D.new()
	var bm   := BoxMesh.new()
	bm.size = Vector3(1.5, 1.1, 1.4)
	body.mesh = bm
	body.position.y = 0.55
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = wood_color
	b_mat.roughness = 0.92
	body.material_override = b_mat
	parent.add_child(body)

	# Techo de paja / madera oscura
	var roof := MeshInstance3D.new()
	var rm   := CylinderMesh.new()
	rm.top_radius    = 0.0
	rm.bottom_radius = 1.1
	rm.height        = 0.65
	rm.radial_segments = 4
	roof.mesh = rm
	roof.position.y  = 1.43
	roof.rotation.y  = PI * 0.25
	roof.material_override = _cached_mat(dark_wood)
	parent.add_child(roof)

	# Piel colgada en la fachada (hide decorativa)
	var hide := MeshInstance3D.new()
	var hm   := BoxMesh.new()
	hm.size = Vector3(0.30, 0.55, 0.04)
	hide.mesh = hm
	hide.position = Vector3(0.28, 0.72, 0.71)
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = hide_color
	h_mat.roughness = 0.85
	hide.material_override = h_mat
	parent.add_child(hide)

	# Poste con arco cruzado (decorativo)
	var post := MeshInstance3D.new()
	var pm   := CylinderMesh.new()
	pm.top_radius = 0.025
	pm.bottom_radius = 0.03
	pm.height = 1.6
	pm.radial_segments = 5
	post.mesh = pm
	post.position = Vector3(-0.55, 0.8, 0.72)
	post.material_override = _cached_mat(wood_color.lightened(0.1))
	parent.add_child(post)

	var bow := MeshInstance3D.new()
	var bow_m := BoxMesh.new()
	bow_m.size = Vector3(0.06, 0.65, 0.04)
	bow.mesh = bow_m
	bow.position = Vector3(-0.55, 1.05, 0.75)
	bow.rotation.z = 0.2
	bow.material_override = _cached_mat(Color(0.30, 0.20, 0.10))
	parent.add_child(bow)

static func make_mill(parent: Node3D) -> void:
	"""Molino: base de piedra cilíndrica con techo cónico y aspas."""
	var stone_color := Color(0.58, 0.52, 0.42)
	var wood_color := Color(0.45, 0.32, 0.18)

	# Base cilíndrica de piedra
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.7
	bm.bottom_radius = 0.85
	bm.height = 2.2
	bm.radial_segments = 10
	base.mesh = bm
	base.position.y = 1.1
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = stone_color
	b_mat.roughness = 0.95
	base.material_override = b_mat
	parent.add_child(base)

	# Techo cónico
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 0.85
	rm.height = 0.8
	rm.radial_segments = 10
	roof.mesh = rm
	roof.position.y = 2.6
	roof.material_override = _cached_mat(Color(0.35, 0.22, 0.10))
	parent.add_child(roof)

	# Eje central de las aspas
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.08
	hm.bottom_radius = 0.08
	hm.height = 0.15
	hm.radial_segments = 6
	hub.mesh = hm
	hub.position = Vector3(0, 2.0, 0.72)
	hub.rotation.x = PI * 0.5
	hub.material_override = _cached_mat(wood_color)
	parent.add_child(hub)

	# 4 aspas del molino
	for i in range(4):
		var blade := MeshInstance3D.new()
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.12, 1.1, 0.03)
		blade.mesh = blade_mesh
		var angle: float = i * TAU / 4.0
		blade.position = Vector3(
			sin(angle) * 0.55,
			2.0 + cos(angle) * 0.55,
			0.75
		)
		blade.rotation.z = angle
		var bl_mat := StandardMaterial3D.new()
		bl_mat.albedo_color = wood_color.lightened(0.15)
		bl_mat.roughness = 0.85
		blade.material_override = bl_mat
		parent.add_child(blade)

	# Puerta
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.45, 0.9, 0.05)
	door.mesh = dm
	door.position = Vector3(0, 0.45, 0.84)
	door.material_override = _cached_mat(Color(0.22, 0.15, 0.08))
	parent.add_child(door)

static func make_bakery(parent: Node3D) -> void:
	"""Panadería: edificio cálido con horno de piedra y chimenea humeante."""
	var wall_color := Color(0.72, 0.58, 0.32)
	var stone_color := Color(0.48, 0.42, 0.35)

	# Cuerpo principal — madera y adobe cálido
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.0, 1.4, 1.6)
	body.mesh = bm
	body.position.y = 0.7
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = wall_color
	b_mat.roughness = 0.88
	body.material_override = b_mat
	parent.add_child(body)

	# Techo
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 1.4
	rm.height = 0.7
	rm.radial_segments = 4
	roof.mesh = rm
	roof.position.y = 1.75
	roof.rotation.y = PI * 0.25
	roof.material_override = _cached_mat(Color(0.45, 0.28, 0.12))
	parent.add_child(roof)

	# Horno de piedra exterior (lateral)
	var oven := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = 0.35
	om.bottom_radius = 0.45
	om.height = 0.9
	om.radial_segments = 8
	oven.mesh = om
	oven.position = Vector3(1.2, 0.45, 0.0)
	var o_mat := StandardMaterial3D.new()
	o_mat.albedo_color = stone_color
	o_mat.roughness = 0.98
	oven.material_override = o_mat
	parent.add_child(oven)

	# Chimenea del horno
	var chimney := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.25, 0.8, 0.25)
	chimney.mesh = cm
	chimney.position = Vector3(1.2, 1.3, 0.0)
	chimney.material_override = _cached_mat(stone_color.darkened(0.2))
	parent.add_child(chimney)

	# Puerta con arco
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.5, 1.0, 0.05)
	door.mesh = dm
	door.position = Vector3(0, 0.5, 0.81)
	door.material_override = _cached_mat(Color(0.30, 0.20, 0.10))
	parent.add_child(door)

	# Letrero decorativo
	var sign_board := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.35, 0.25, 0.03)
	sign_board.mesh = sm
	sign_board.position = Vector3(-0.4, 1.2, 0.82)
	sign_board.material_override = _cached_mat(Color(0.55, 0.40, 0.18))
	parent.add_child(sign_board)

static func make_tannery(parent: Node3D) -> void:
	"""Curtiembre: estructura abierta con bastidores de pieles y tinas."""
	var wood_color := Color(0.40, 0.28, 0.15)
	var hide_color := Color(0.65, 0.50, 0.30)
	var dark_wood := Color(0.25, 0.17, 0.10)

	# Cobertizo principal — estructura abierta
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 1.2, 1.6)
	body.mesh = bm
	body.position.y = 0.6
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = wood_color
	b_mat.roughness = 0.92
	body.material_override = b_mat
	parent.add_child(body)

	# Techo plano bajo de madera
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(2.6, 0.12, 1.9)
	roof.mesh = rm
	roof.position.y = 1.26
	roof.material_override = _cached_mat(dark_wood)
	parent.add_child(roof)

	# Bastidor con pieles colgadas (2 bastidores)
	for side in [-0.5, 0.5]:
		# Postes del bastidor
		for px in [-0.3, 0.3]:
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.025
			pm.bottom_radius = 0.03
			pm.height = 1.3
			pm.radial_segments = 5
			post.mesh = pm
			post.position = Vector3(side * 2.0, 0.65, px)
			post.material_override = _cached_mat(wood_color.lightened(0.1))
			parent.add_child(post)

		# Barra horizontal
		var bar := MeshInstance3D.new()
		var bar_m := BoxMesh.new()
		bar_m.size = Vector3(0.04, 0.04, 0.7)
		bar.mesh = bar_m
		bar.position = Vector3(side * 2.0, 1.2, 0.0)
		bar.material_override = _cached_mat(wood_color)
		parent.add_child(bar)

		# Piel colgada
		var hide := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.04, 0.6, 0.45)
		hide.mesh = hm
		hide.position = Vector3(side * 2.0, 0.85, 0.0)
		var h_mat := StandardMaterial3D.new()
		h_mat.albedo_color = hide_color.darkened(side * 0.1 + 0.1)
		h_mat.roughness = 0.80
		hide.material_override = h_mat
		parent.add_child(hide)

	# Tina de curtido (frente)
	var tub := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.35
	tm.bottom_radius = 0.30
	tm.height = 0.4
	tm.radial_segments = 8
	tub.mesh = tm
	tub.position = Vector3(0, 0.2, 1.0)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.30, 0.22, 0.12)
	t_mat.roughness = 0.90
	tub.material_override = t_mat
	parent.add_child(tub)

## La carpa del modelo Kenney es rosa: se recolorea como lona de vela cruda,
## que es lo que se rescató del barco. Solo cambia las superficies rojizas.
static func _recolor_canvas(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		for i in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m: Material = mi.get_active_material(i)
			if m is StandardMaterial3D:
				var c: Color = (m as StandardMaterial3D).albedo_color
				if c.r > c.g * 1.25 and c.r > c.b * 1.25:
					var canvas := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					canvas.albedo_color = Color(0.80, 0.74, 0.62)
					canvas.roughness = 0.95
					mi.set_surface_override_material(i, canvas)
	for ch in node.get_children():
		_recolor_canvas(ch)

static func _make_camp_visual(parent: Node3D) -> void:
	"""Campamento inicial: la carpa y la fogata (del kit, o las de Kenney si faltan) más
	las partículas y la luz del fuego."""
	var kit_tent := ResourceLoader.exists(MODEL_SALMAR_CAMP_TENT)
	if kit_tent:
		_try_load_model(parent, MODEL_SALMAR_CAMP_TENT, 1.0)
	else:
		# Tienda Kenney (escalada grande para que se vea como campamento principal)
		_try_load_model(parent, MODEL_CAMP_TENT, 2.5)
	var tent: Node3D = null
	for child in parent.get_children():
		tent = child
	if tent:
		tent.position = Vector3(-3.0, 0, 0)
		tent.rotation.y = PI * 0.25
		if not kit_tent:
			_recolor_canvas(tent)
	
	# Fogata
	var fire_container := Node3D.new()
	fire_container.name = "Campfire"
	fire_container.position = Vector3(1.5, 0, 1.5)
	parent.add_child(fire_container)
	if ResourceLoader.exists(MODEL_SALMAR_CAMP_FIRE):
		_try_load_model(fire_container, MODEL_SALMAR_CAMP_FIRE, 1.0)
	else:
		_try_load_model(fire_container, MODEL_CAMP_FIRE, 2.0)
	
	# Partículas de fuego
	var particles := GPUParticles3D.new()
	particles.name = "FireParticles"
	particles.amount = 30
	particles.lifetime = 1.2
	particles.emitting = true
	particles.position = Vector3(0, 0.4, 0)
	particles.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 15.0
	mat.initial_velocity_min = 0.5
	mat.initial_velocity_max = 1.2
	mat.gravity = Vector3(0, -0.5, 0)
	mat.damping_min = 2.0
	mat.damping_max = 4.0
	mat.scale_min = 0.15
	mat.scale_max = 0.35
	
	var grad := GradientTexture1D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.9, 0.2, 0.9))
	g.add_point(0.3, Color(1.0, 0.5, 0.1, 0.8))
	g.add_point(0.7, Color(0.8, 0.2, 0.05, 0.5))
	g.set_color(1, Color(0.3, 0.1, 0.05, 0.0))
	grad.gradient = g
	mat.color_ramp = grad
	
	particles.process_material = mat
	
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var quad_mat := StandardMaterial3D.new()
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.vertex_color_use_as_albedo = true
	quad.material = quad_mat
	particles.draw_pass_1 = quad
	fire_container.add_child(particles)
	
	# Luz cálida
	var light := OmniLight3D.new()
	light.name = "FireLight"
	light.position = Vector3(0, 1.0, 0)
	light.light_color = Color(1.0, 0.7, 0.3)
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.omni_attenuation = 1.5
	light.shadow_enabled = false
	fire_container.add_child(light)
