class_name LighthouseVisual
extends RefCounted
## Faro procedural: torre de piedra troncocónica con bandas, galería, linterna y
## cúpula. La versión en ruina es más baja, sin linterna y con escombros.
## Es provisorio (Fase 1): el faro definitivo se modela en Blender (ver la biblia,
## pieza héroe de 25k–40k triángulos).

const STONE := Color(0.62, 0.60, 0.55)
const STONE_DARK := Color(0.42, 0.41, 0.38)
const BAND := Color(0.72, 0.18, 0.14)
const LANTERN_GLASS := Color(1.0, 0.82, 0.48)
const ROOF := Color(0.18, 0.22, 0.24)

static func _mat(color: Color, rough: float = 0.9, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m

static func _cyl(parent: Node3D, bottom_r: float, top_r: float, h: float, y: float, mat: Material, sides: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = bottom_r
	cm.top_radius = top_r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position.y = y + h * 0.5
	parent.add_child(mi)
	return mi

const MODEL_LIGHTHOUSE := "res://assets/buildings/salmar/lighthouse.glb"
const MODEL_RUIN := "res://assets/buildings/salmar/lighthouse_ruin.glb"
## Centro del vidrio de la linterna en el modelo de Blender (tools/blender/faro.py).
const GLB_LANTERN_Y: float = 14.87

static func _find_named(node: Node, n: String) -> Node:
	if node.name == n: return node
	for c in node.get_children():
		var r := _find_named(c, n)
		if r: return r
	return null

## Construye el faro dentro de root. Usa el modelo de Blender si existe; si no,
## el procedural. Devuelve el nodo de la linterna (o null si es ruina).
static func build(root: Node3D, ruined: bool) -> Node3D:
	var path := MODEL_RUIN if ruined else MODEL_LIGHTHOUSE
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path)
		if scene:
			var inst := scene.instantiate()
			inst.name = "Modelo"
			root.add_child(inst)
			if ruined:
				_add_label(root, "🗼 Faro en ruinas", 11.0)
				return null
			var lantern := Node3D.new()
			lantern.name = "Lantern"
			lantern.position.y = GLB_LANTERN_Y
			root.add_child(lantern)
			var glass := _find_named(inst, "Glass") as MeshInstance3D
			if glass:
				var gm := _mat(LANTERN_GLASS, 0.15, LANTERN_GLASS, 0.0)
				gm.emission_enabled = true
				gm.emission_energy_multiplier = 0.0
				glass.material_override = gm
				root.set_meta("glass_mesh", glass)
			_add_label(root, "🗼 Faro", 21.0)
			return lantern
	var stone := _mat(STONE)
	var stone_dark := _mat(STONE_DARK)
	var band := _mat(BAND, 0.8)

	# Zócalo
	_cyl(root, 3.4, 3.2, 1.0, 0.0, stone_dark, 10)
	if ruined:
		_cyl(root, 2.5, 2.05, 7.5, 1.0, stone)
		_cyl(root, 2.33, 2.22, 0.6, 4.2, band)
		# Escombros alrededor de la base
		var rng := RandomNumberGenerator.new()
		rng.seed = 7741
		for i in range(9):
			var mi := MeshInstance3D.new()
			var bx := BoxMesh.new()
			var s := rng.randf_range(0.4, 1.1)
			bx.size = Vector3(s, s * 0.6, s * 0.8)
			mi.mesh = bx
			mi.material_override = stone_dark if i % 2 == 0 else stone
			var ang := rng.randf() * TAU
			var r := rng.randf_range(3.3, 5.5)
			mi.position = Vector3(cos(ang) * r, s * 0.3, sin(ang) * r)
			mi.rotation = Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)
			root.add_child(mi)
		_add_label(root, "🗼 Faro en ruinas", 9.5)
		return null

	_cyl(root, 2.5, 1.7, 13.0, 1.0, stone)
	_cyl(root, 2.33, 2.22, 0.7, 4.0, band)
	_cyl(root, 2.0, 1.92, 0.7, 8.5, band)
	# Galería
	_cyl(root, 2.4, 2.4, 0.35, 14.0, stone_dark, 16)
	# Linterna (emisiva: se enciende/apaga cambiando la energía)
	var lantern := Node3D.new()
	lantern.name = "Lantern"
	lantern.position.y = 14.35
	root.add_child(lantern)
	var glass_mat := _mat(LANTERN_GLASS, 0.2, LANTERN_GLASS, 0.0)
	# La emisión queda habilitada desde el inicio (en 0): set_lit solo cambia la energía.
	glass_mat.emission_enabled = true
	glass_mat.emission = LANTERN_GLASS
	glass_mat.emission_energy_multiplier = 0.0
	var glass := _cyl(lantern, 1.25, 1.25, 2.0, 0.0, glass_mat, 12)
	glass.name = "Glass"
	_cyl(lantern, 1.5, 0.15, 1.4, 2.0, _mat(ROOF, 0.6), 12)
	_add_label(root, "🗼 Faro", 18.5)
	return lantern

static func _add_label(root: Node3D, text: String, y: float) -> void:
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 48
	lbl.pixel_size = 0.01
	lbl.outline_size = 8
	lbl.position.y = y
	root.add_child(lbl)

## Prende o apaga la linterna y su haz giratorio.
static func set_lit(root: Node3D, lit: bool, radius: float) -> void:
	var lantern: Node3D = root.get_node_or_null("Lantern")
	if lantern == null: return
	var glass: MeshInstance3D = root.get_meta("glass_mesh") if root.has_meta("glass_mesh") else lantern.get_node_or_null("Glass")
	if glass and glass.material_override is StandardMaterial3D:
		(glass.material_override as StandardMaterial3D).emission_energy_multiplier = 12.0 if lit else 0.0
	var pivot: Node3D = lantern.get_node_or_null("BeamPivot")
	if lit and pivot == null:
		pivot = Node3D.new()
		pivot.name = "BeamPivot"
		pivot.position.y = 0.0 if root.has_meta("glass_mesh") else 1.0
		lantern.add_child(pivot)
		var beam := SpotLight3D.new()
		beam.name = "Beam"
		beam.light_color = LANTERN_GLASS
		beam.light_energy = 30.0
		beam.spot_range = radius
		beam.spot_angle = 9.0
		beam.shadow_enabled = true
		beam.light_volumetric_fog_energy = 4.0
		beam.rotation.x = deg_to_rad(-6.0)
		pivot.add_child(beam)
		var glow := OmniLight3D.new()
		glow.name = "Glow"
		glow.light_color = LANTERN_GLASS
		glow.light_energy = 6.0
		glow.omni_range = 28.0
		pivot.add_child(glow)
		# Cono visible del haz (ver haz_faro.gdshader): sigue la orientación del SpotLight.
		var length: float = clampf(radius * 0.55, 30.0, 80.0)
		var cone := MeshInstance3D.new()
		cone.name = "BeamCone"
		var cm := CylinderMesh.new()
		cm.bottom_radius = 0.45            # −Y local: la linterna
		cm.top_radius = length * 0.16      # +Y local: la punta, abierta
		cm.height = length
		cm.radial_segments = 16
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		var sm := ShaderMaterial.new()
		sm.shader = load("res://assets/shaders/haz_faro.gdshader")
		sm.set_shader_parameter("color", LANTERN_GLASS)
		sm.set_shader_parameter("half_len", length * 0.5)
		cone.material_override = sm
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.rotation.x = -PI / 2         # +Y del cilindro → −Z del foco
		cone.position.z = -length * 0.5
		beam.add_child(cone)
	if pivot:
		pivot.visible = lit

## Fuerza del cono visible del haz (LighthouseSystem lo pone según la hora).
static func set_beam_strength(root: Node3D, strength: float) -> void:
	var cone := root.find_child("BeamCone", true, false) as MeshInstance3D
	if cone and cone.material_override is ShaderMaterial:
		(cone.material_override as ShaderMaterial).set_shader_parameter("intensity", strength)
