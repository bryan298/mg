class_name WeaponMeshes
extends RefCounted

const WOOD_COLOR := Color(0.45, 0.30, 0.12)
const DARK_WOOD := Color(0.30, 0.18, 0.08)
const METAL_COLOR := Color(0.65, 0.65, 0.68)
const DARK_METAL := Color(0.40, 0.40, 0.45)
const LEATHER_COLOR := Color(0.50, 0.35, 0.18)
const STRING_COLOR := Color(0.70, 0.65, 0.50)

# ── Armas de bloques (arte nuevo, tools/blender/salmar_armas.py) ───────────
## Cuelgan del hueso de la mano como el hacha del leñador: el puño en (0, 0,07, 0) y
## el arma hacia −Z. Espada, espada de sal y garrote llevan escudo en la izquierda,
## con el blasón del color del bando.
const BLOCKY := {"spear": "lanza", "sword": "espada", "salt_sword": "espada_sal", "club": "garrote"}
const SHIELDED := ["sword", "salt_sword", "club"]
const ARMAS_DIR := "res://assets/armas/"

static func attach_blocky(model: Node3D, weapon_id: String, banner: Color) -> Node3D:
	if model == null or not BLOCKY.has(weapon_id): return null
	var path: String = ARMAS_DIR + String(BLOCKY[weapon_id]) + ".glb"
	if not ResourceLoader.exists(path): return null
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return null
	var sk: Skeleton3D = sks[0]
	var w := _hold(sk, "mixamorigRightHand", "MilitiaWeapon", path, Color(0, 0, 0, 0))
	if weapon_id in SHIELDED and ResourceLoader.exists(ARMAS_DIR + "escudo.glb"):
		_hold(sk, "mixamorigLeftHand", "MilitiaShield", ARMAS_DIR + "escudo.glb", banner)
	return w

static func detach_blocky(model: Node3D) -> void:
	if model == null: return
	for n in ["MilitiaWeapon", "MilitiaShield"]:
		var old := model.find_child(n, true, false)
		if old:
			old.get_parent().remove_child(old)
			old.queue_free()

static func _hold(sk: Skeleton3D, bone: String, node_name: String, path: String, banner: Color) -> Node3D:
	var old := sk.find_child(node_name, false, false)
	if old:
		sk.remove_child(old); old.queue_free()
	if sk.find_bone(bone) < 0: return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone
	sk.add_child(ba)
	var grip := Node3D.new()
	grip.position = Vector3(0.0, 0.07, 0.0)
	ba.add_child(grip)
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	grip.add_child(inst)
	if banner.a > 0.0:
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			for i in m.mesh.get_surface_count():
				var base := m.mesh.surface_get_material(i)
				if base and base.resource_name == "blason":
					var paint := StandardMaterial3D.new()
					paint.albedo_color = banner
					paint.roughness = 0.8
					m.set_surface_override_material(i, paint)
	return ba

static func create_weapon(weapon_id: String) -> Node3D:
	"""Crear modelo procedural de un arma. Retorna Node3D listo para attach."""
	match weapon_id:
		"club": return _make_club()
		"spear": return _make_spear()
		"sword": return _make_sword()
		"bow": return _make_bow()
		_: return null

static func create_shield() -> Node3D:
	"""Escudo pequeño procedural (opcional, para milicia con espada)."""
	return _make_shield()

static func _make_club() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Club"
	
	var handle := MeshInstance3D.new()
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 0.02
	h_mesh.bottom_radius = 0.025
	h_mesh.height = 0.5
	h_mesh.radial_segments = 6
	handle.mesh = h_mesh
	handle.position.y = 0.25
	handle.material_override = _mat(WOOD_COLOR)
	root.add_child(handle)
	
	var head := MeshInstance3D.new()
	var head_mesh := CylinderMesh.new()
	head_mesh.top_radius = 0.04
	head_mesh.bottom_radius = 0.05
	head_mesh.height = 0.15
	head_mesh.radial_segments = 5
	head.mesh = head_mesh
	head.position.y = 0.55
	head.material_override = _mat(DARK_WOOD)
	root.add_child(head)
	
	return root

static func _make_spear() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Spear"
	
	var shaft := MeshInstance3D.new()
	var s_mesh := CylinderMesh.new()
	s_mesh.top_radius = 0.015
	s_mesh.bottom_radius = 0.018
	s_mesh.height = 1.0
	s_mesh.radial_segments = 6
	shaft.mesh = s_mesh
	shaft.position.y = 0.5
	shaft.material_override = _mat(WOOD_COLOR)
	root.add_child(shaft)
	
	var tip := MeshInstance3D.new()
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.0
	t_mesh.bottom_radius = 0.03
	t_mesh.height = 0.12
	t_mesh.radial_segments = 4
	tip.mesh = t_mesh
	tip.position.y = 1.06
	tip.material_override = _mat(METAL_COLOR, 0.3)
	root.add_child(tip)
	
	return root

static func _make_sword() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Sword"
	
	var handle := MeshInstance3D.new()
	var h_mesh := CylinderMesh.new()
	h_mesh.top_radius = 0.018
	h_mesh.bottom_radius = 0.02
	h_mesh.height = 0.15
	h_mesh.radial_segments = 6
	handle.mesh = h_mesh
	handle.position.y = 0.075
	handle.material_override = _mat(DARK_WOOD)
	root.add_child(handle)
	
	var guard := MeshInstance3D.new()
	var g_mesh := BoxMesh.new()
	g_mesh.size = Vector3(0.10, 0.02, 0.02)
	guard.mesh = g_mesh
	guard.position.y = 0.16
	guard.material_override = _mat(DARK_METAL, 0.3)
	root.add_child(guard)
	
	var blade := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(0.04, 0.45, 0.008)
	blade.mesh = b_mesh
	blade.position.y = 0.395
	blade.material_override = _mat(METAL_COLOR, 0.2)
	root.add_child(blade)
	
	var tip := MeshInstance3D.new()
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.0
	t_mesh.bottom_radius = 0.02
	t_mesh.height = 0.06
	t_mesh.radial_segments = 4
	tip.mesh = t_mesh
	tip.position.y = 0.65
	tip.material_override = _mat(METAL_COLOR, 0.2)
	root.add_child(tip)
	
	return root

static func _make_bow() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Bow"
	
	var bow_body := MeshInstance3D.new()
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.012
	b_mesh.bottom_radius = 0.015
	b_mesh.height = 0.7
	b_mesh.radial_segments = 6
	bow_body.mesh = b_mesh
	bow_body.position.y = 0.35
	bow_body.rotation.z = 0.15
	bow_body.material_override = _mat(WOOD_COLOR)
	root.add_child(bow_body)
	
	var top := MeshInstance3D.new()
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.006
	t_mesh.bottom_radius = 0.012
	t_mesh.height = 0.12
	t_mesh.radial_segments = 4
	top.mesh = t_mesh
	top.position = Vector3(0.02, 0.72, 0)
	top.material_override = _mat(WOOD_COLOR)
	root.add_child(top)
	
	var string := MeshInstance3D.new()
	var str_mesh := CylinderMesh.new()
	str_mesh.top_radius = 0.003
	str_mesh.bottom_radius = 0.003
	str_mesh.height = 0.65
	str_mesh.radial_segments = 3
	string.mesh = str_mesh
	string.position = Vector3(-0.04, 0.35, 0)
	string.material_override = _mat(STRING_COLOR)
	root.add_child(string)
	
	return root

static func _make_shield() -> Node3D:
	var root := Node3D.new()
	root.name = "Shield"
	
	var disc := MeshInstance3D.new()
	var d_mesh := CylinderMesh.new()
	d_mesh.top_radius = 0.18
	d_mesh.bottom_radius = 0.18
	d_mesh.height = 0.03
	d_mesh.radial_segments = 12
	disc.mesh = d_mesh
	disc.rotation.x = PI * 0.5
	disc.material_override = _mat(WOOD_COLOR)
	root.add_child(disc)
	
	var boss := MeshInstance3D.new()
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.04
	b_mesh.height = 0.06
	b_mesh.radial_segments = 8
	b_mesh.rings = 4
	boss.mesh = b_mesh
	boss.position.z = 0.02
	boss.material_override = _mat(DARK_METAL, 0.3)
	root.add_child(boss)
	
	return root

static func get_armor_tint(armor_id: String) -> Color:
	"""Retornar un color/tinte para modificar la apariencia del aldeano."""
	match armor_id:
		"leather": return LEATHER_COLOR
		"chainmail": return METAL_COLOR
		_: return Color.WHITE

static func _mat(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	"""Crear material simple con roughness alto (look medieval)."""
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.metallic = metallic
	return mat
