class_name StiltsVisual
extends RefCounted
## Pilotes debajo de un edificio levantado (FloodDefense): el modelo sube
## `building.stilts` metros y se le ponen postes en las esquinas y a los lados,
## con riostras en cruz, hundidos un poco en el suelo.

const POST_RADIUS: float = 0.11
const BURY: float = 0.35

static func apply(building) -> void:
	var node: Node3D = building.node
	if node == null or not is_instance_valid(node) or building.stilts <= 0.0: return
	if node.has_meta("stilts_done"): return
	node.set_meta("stilts_done", true)
	var h: float = building.stilts
	# Lo que se ve del edificio, en el espacio del nodo, antes de subirlo
	var box := _local_aabb(node)
	for c in node.get_children():
		if c is Node3D:
			(c as Node3D).position.y += h
	var root := Node3D.new()
	root.name = "Pilotes"
	node.add_child(root)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.22, 0.15)
	mat.roughness = 0.9
	var x0: float = box.position.x + 0.25
	var x1: float = box.end.x - 0.25
	var z0: float = box.position.z + 0.25
	var z1: float = box.end.z - 0.25
	var xs := [x0, (x0 + x1) * 0.5, x1]
	var zs := [z0, (z0 + z1) * 0.5, z1]
	for x in xs:
		for z in zs:
			if x == xs[1] and z == zs[1]: continue
			_post(root, Vector3(x, 0.0, z), h, mat)
	# Riostras en cruz en los dos lados largos
	for z in [z0, z1]:
		_brace(root, Vector3(x0, 0.0, z), Vector3(x1, 0.0, z), h, mat)
	for x in [x0, x1]:
		_brace(root, Vector3(x, 0.0, z0), Vector3(x, 0.0, z1), h, mat)

static func _post(root: Node3D, at: Vector3, h: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = POST_RADIUS
	c.bottom_radius = POST_RADIUS * 1.15
	c.height = h + BURY
	c.radial_segments = 8
	m.mesh = c
	m.material_override = mat
	m.position = at + Vector3(0.0, (h - BURY) * 0.5, 0.0)
	root.add_child(m)

static func _brace(root: Node3D, a: Vector3, b: Vector3, h: float, mat: Material) -> void:
	for flip in [false, true]:
		var p0 := a + Vector3(0.0, 0.15 if not flip else h - 0.1, 0.0)
		var p1 := b + Vector3(0.0, h - 0.1 if not flip else 0.15, 0.0)
		var m := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.07, 0.07, p0.distance_to(p1))
		m.mesh = bx
		m.material_override = mat
		m.position = (p0 + p1) * 0.5
		m.look_at_from_position(m.position, p1, Vector3.UP if absf((p1 - p0).normalized().y) < 0.99 else Vector3.RIGHT)
		root.add_child(m)

## Caja que ocupa el modelo, en el espacio local del nodo (por las mallas visibles).
static func _local_aabb(node: Node3D) -> AABB:
	var acc := AABB()
	var first := true
	var inv := node.global_transform.affine_inverse()
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var t := inv * m.global_transform
		var a := t * m.mesh.get_aabb()
		if first: acc = a; first = false
		else: acc = acc.merge(a)
	if first:
		return AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 2, 3))
	return acc
