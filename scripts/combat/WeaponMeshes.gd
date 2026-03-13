class_name WeaponMeshes
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WeaponMeshes.gd — Modelos procedurales de armas
##  Modelos sencillos para desarrollo. Reemplazar con GLB después.
## ═══════════════════════════════════════════════════════════


## Colores reutilizables
const WOOD_COLOR := Color(0.45, 0.30, 0.12)
const DARK_WOOD := Color(0.30, 0.18, 0.08)
const METAL_COLOR := Color(0.65, 0.65, 0.68)
const DARK_METAL := Color(0.40, 0.40, 0.45)
const LEATHER_COLOR := Color(0.50, 0.35, 0.18)
const STRING_COLOR := Color(0.70, 0.65, 0.50)


static func create_weapon(weapon_id: String) -> Node3D:
	"""Crear modelo procedural de un arma. Retorna Node3D listo para attach."""
	match weapon_id:
		"club": return _make_club()
		"spear": return _make_spear()
		"sword": return _make_sword()
		"bow": return _make_bow()
		_: return null  # "fists" no tiene mesh


static func create_shield() -> Node3D:
	"""Escudo pequeño procedural (opcional, para milicia con espada)."""
	return _make_shield()


## ═══════════════════════════════════════════════════════════
##  GARROTE — Palo grueso de madera
## ═══════════════════════════════════════════════════════════

static func _make_club() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Club"
	
	# Mango (cilindro delgado)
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
	
	# Cabeza (más gruesa, irregular)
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


## ═══════════════════════════════════════════════════════════
##  LANZA — Palo largo con punta metálica
## ═══════════════════════════════════════════════════════════

static func _make_spear() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Spear"
	
	# Asta larga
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
	
	# Punta metálica (cono)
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


## ═══════════════════════════════════════════════════════════
##  ESPADA — Hoja metálica con mango de madera
## ═══════════════════════════════════════════════════════════

static func _make_sword() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Sword"
	
	# Mango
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
	
	# Guarda (crossguard)
	var guard := MeshInstance3D.new()
	var g_mesh := BoxMesh.new()
	g_mesh.size = Vector3(0.10, 0.02, 0.02)
	guard.mesh = g_mesh
	guard.position.y = 0.16
	guard.material_override = _mat(DARK_METAL, 0.3)
	root.add_child(guard)
	
	# Hoja (box aplanado que se angosta hacia la punta)
	var blade := MeshInstance3D.new()
	var b_mesh := BoxMesh.new()
	b_mesh.size = Vector3(0.04, 0.45, 0.008)
	blade.mesh = b_mesh
	blade.position.y = 0.395
	blade.material_override = _mat(METAL_COLOR, 0.2)
	root.add_child(blade)
	
	# Punta (triángulo aplanado)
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


## ═══════════════════════════════════════════════════════════
##  ARCO — Arco curvo con cuerda
## ═══════════════════════════════════════════════════════════

static func _make_bow() -> Node3D:
	var root := Node3D.new()
	root.name = "Weapon_Bow"
	
	# Cuerpo del arco (semicírculo grueso)
	# Usamos un TorusMesh parcial simulado con un cilindro curvo
	var bow_body := MeshInstance3D.new()
	var b_mesh := CylinderMesh.new()
	b_mesh.top_radius = 0.012
	b_mesh.bottom_radius = 0.015
	b_mesh.height = 0.7
	b_mesh.radial_segments = 6
	bow_body.mesh = b_mesh
	bow_body.position.y = 0.35
	bow_body.rotation.z = 0.15  # Ligeramente curvado
	bow_body.material_override = _mat(WOOD_COLOR)
	root.add_child(bow_body)
	
	# Extremo superior (más delgado)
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
	
	# Cuerda (cilindro muy fino)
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


## ═══════════════════════════════════════════════════════════
##  ESCUDO — Escudo redondo pequeño
## ═══════════════════════════════════════════════════════════

static func _make_shield() -> Node3D:
	var root := Node3D.new()
	root.name = "Shield"
	
	# Disco de madera
	var disc := MeshInstance3D.new()
	var d_mesh := CylinderMesh.new()
	d_mesh.top_radius = 0.18
	d_mesh.bottom_radius = 0.18
	d_mesh.height = 0.03
	d_mesh.radial_segments = 12
	disc.mesh = d_mesh
	disc.rotation.x = PI * 0.5  # Horizontal → vertical
	disc.material_override = _mat(WOOD_COLOR)
	root.add_child(disc)
	
	# Centro metálico (umbo)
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


## ═══════════════════════════════════════════════════════════
##  ARMADURA VISUAL (efecto en el aldeano)
## ═══════════════════════════════════════════════════════════

static func get_armor_tint(armor_id: String) -> Color:
	"""Retornar un color/tinte para modificar la apariencia del aldeano."""
	match armor_id:
		"leather": return LEATHER_COLOR
		"chainmail": return METAL_COLOR
		_: return Color.WHITE  # Sin cambio


## ═══════════════════════════════════════════════════════════
##  HELPERS
## ═══════════════════════════════════════════════════════════

static func _mat(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	"""Crear material simple con roughness alto (look medieval)."""
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.metallic = metallic
	return mat
