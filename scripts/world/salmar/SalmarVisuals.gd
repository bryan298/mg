class_name SalmarVisuals
extends RefCounted
## Modelos procedurales provisorios de los edificios nuevos de Salmar.
## Se reemplazan por modelos de Blender en la Fase 2 de arte.

static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rough: float = 0.9) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

## Salinas: tres eras poco profundas con sal blanca, un caldero y un cobertizo.
static func make_saltworks(root: Node3D) -> void:
	var wood := Color(0.48, 0.34, 0.22)
	var salt := Color(0.95, 0.95, 0.92)
	var brine := Color(0.55, 0.75, 0.78)
	for i in range(3):
		var x := -2.6 + i * 2.6
		_box(root, Vector3(2.3, 0.18, 3.2), Vector3(x, 0.09, 0.8), wood)
		_box(root, Vector3(2.0, 0.06, 2.9), Vector3(x, 0.19, 0.8), salt if i != 1 else brine, 0.3)
	# Cobertizo del caldero
	_box(root, Vector3(2.6, 1.8, 2.0), Vector3(0.0, 0.9, -2.3), wood)
	_box(root, Vector3(3.0, 0.2, 2.4), Vector3(0.0, 1.9, -2.3), Color(0.30, 0.22, 0.16))
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55; cm.bottom_radius = 0.45; cm.height = 0.6
	pot.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.2, 0.2, 0.22); pm.metallic = 0.6; pm.roughness = 0.5
	pot.material_override = pm
	pot.position = Vector3(1.9, 0.3, -1.0)
	root.add_child(pot)
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🧂 Salinas"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 40
	lbl.pixel_size = 0.01
	lbl.outline_size = 8
	lbl.position.y = 3.0
	root.add_child(lbl)

## Letrina: caseta de tablas con techo a un agua y media luna en la puerta.
static func make_latrine(root: Node3D) -> void:
	var wood := Color(0.50, 0.37, 0.24)
	_box(root, Vector3(1.3, 2.0, 1.3), Vector3(0, 1.0, 0), wood)
	var roof := _box(root, Vector3(1.6, 0.12, 1.7), Vector3(0, 2.12, 0), Color(0.32, 0.24, 0.17))
	roof.rotation.x = deg_to_rad(-10)
	_box(root, Vector3(0.9, 1.7, 0.05), Vector3(0, 0.9, 0.67), Color(0.42, 0.30, 0.19))
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🚽"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 36
	lbl.pixel_size = 0.01
	lbl.position.y = 2.8
	root.add_child(lbl)

## Curandera: cabaña baja con techo verde de musgo y manojos de hierbas colgando.
static func make_herbalist(root: Node3D) -> void:
	_box(root, Vector3(3.2, 2.0, 2.6), Vector3(0, 1.0, 0), Color(0.52, 0.40, 0.27))
	var roof := _box(root, Vector3(3.8, 0.35, 3.2), Vector3(0, 2.2, 0), Color(0.30, 0.45, 0.24))
	roof.rotation.z = deg_to_rad(4)
	for i in range(4):
		_box(root, Vector3(0.18, 0.5, 0.18), Vector3(-1.2 + i * 0.8, 1.6, 1.4), Color(0.45, 0.62, 0.30))
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🌿 Curandera"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 40
	lbl.pixel_size = 0.01
	lbl.outline_size = 8
	lbl.position.y = 3.2
	root.add_child(lbl)
