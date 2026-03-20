extends Node3D
## ═══════════════════════════════════════════════════════════
##  VillagerMultiMesh.gd — Batched rendering for LOD 1 villagers
##  Replaces 100+ individual models with 2 draw calls (male/female)
## ═══════════════════════════════════════════════════════════

var _mm_male: MultiMeshInstance3D
var _mm_female: MultiMeshInstance3D
var _mesh_male: Mesh = null
var _mesh_female: Mesh = null

const VILLAGER_SCALE: float = 0.5
const MAX_INSTANCES: int = 500 # Max LOD 1 villagers per gender


func _ready() -> void:
	# Extraer meshes de los modelos de aldeano
	_mesh_male = _extract_mesh("res://assets/characters/medieval_villager.glb")
	_mesh_female = _extract_mesh("res://assets/characters/medieval_villager_female.glb")
	
	# Crear MultiMeshInstance3D para cada género
	_mm_male = _create_mm_instance(_mesh_male, "MMI_Male")
	_mm_female = _create_mm_instance(_mesh_female, "MMI_Female")


func _extract_mesh(path: String) -> Mesh:
	"""Extraer el primer Mesh encontrado en una escena .glb."""
	var packed = load(path)
	if not packed: return null
	var temp = packed.instantiate()
	var mesh: Mesh = null
	# Buscar recursivamente el primer MeshInstance3D
	mesh = _find_mesh_recursive(temp)
	temp.queue_free()
	return mesh


func _find_mesh_recursive(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh:
		return node.mesh
	for child in node.get_children():
		var result = _find_mesh_recursive(child)
		if result: return result
	return null


func _create_mm_instance(mesh: Mesh, inst_name: String) -> MultiMeshInstance3D:
	var mmi = MultiMeshInstance3D.new()
	mmi.name = inst_name
	
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 0 # Start empty, resize dynamically
	mm.visible_instance_count = 0
	if mesh:
		mm.mesh = mesh
	
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # LOD 1 no necesita sombras
	add_child(mmi)
	return mmi


func update_instances(villagers: Array) -> void:
	"""Actualizar posiciones de MultiMesh con aldeanos LOD 1."""
	var males: Array = []
	var females: Array = []
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v._lod_level != 1: continue
		
		if v.gender == "female":
			females.append(v)
		else:
			males.append(v)
	
	_update_mm(_mm_male, males)
	_update_mm(_mm_female, females)
	
	# M-13: Ocultar si no hay instancias para evitar draw calls vacías
	if _mm_male: _mm_male.visible = not males.is_empty()
	if _mm_female: _mm_female.visible = not females.is_empty()


func _update_mm(mmi: MultiMeshInstance3D, vlist: Array) -> void:
	if not mmi or not mmi.multimesh or not mmi.multimesh.mesh: return
	var mm: MultiMesh = mmi.multimesh
	var count: int = vlist.size()
	
	# Redimensionar solo si necesario (evitar allocaciones constantes)
	if mm.instance_count < count:
		mm.instance_count = maxi(count, mm.instance_count * 2) # Grow factor 2x
	
	mm.visible_instance_count = count
	
	for i in count:
		var v = vlist[i]
		var t := Transform3D()
		t = t.scaled(Vector3.ONE * VILLAGER_SCALE)
		# Rotar el modelo para que mire en la dirección correcta
		var dir_flat := Vector3(v.velocity.x, 0, v.velocity.z)
		if dir_flat.length_squared() > 0.01:
			t.basis = Basis.looking_at(dir_flat.normalized(), Vector3.UP).scaled(Vector3.ONE * VILLAGER_SCALE)
		else:
			# Preservar rotación del aldeano cuando está parado
			var rot_y: float = v.rotation.y if is_finite(v.rotation.y) else 0.0
			t.basis = Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * VILLAGER_SCALE)
		t.origin = v.global_position
		mm.set_instance_transform(i, t)
