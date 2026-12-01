extends Node3D

var _mm_male: MultiMeshInstance3D
var _mm_female: MultiMeshInstance3D
var _mesh_male: Mesh = null
var _mesh_female: Mesh = null

const VILLAGER_SCALE: float = Villager3D.MODEL_SCALE
const MAX_INSTANCES: int = 500

func _ready() -> void:
	# Mallas estáticas en Idle (tools/blender/aldeano_estatico.py): la del rig es la pose
	# de reposo, casi arrodillada, y de lejos los aldeanos parecían agachados.
	_mesh_male = _extract_mesh("res://assets/characters/aldeano_estatico.glb")
	_mesh_female = _extract_mesh("res://assets/characters/aldeana_estatica.glb")
	
	_mm_male = _create_mm_instance(_mesh_male, "MMI_Male")
	_mm_female = _create_mm_instance(_mesh_female, "MMI_Female")

func _extract_mesh(path: String) -> Mesh:
	"""Extraer el primer Mesh encontrado en una escena .glb."""
	var packed = load(path)
	if not packed: return null
	var temp = packed.instantiate()
	var mesh: Mesh = null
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
	mm.instance_count = 0
	mm.visible_instance_count = 0
	if mesh:
		mm.mesh = mesh
	
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func update_instances(villagers: Array) -> void:
	"""Actualizar posiciones de MultiMesh con aldeanos LOD 2.
	LOD 1 usa modelo real animado — MultiMesh solo para aldeanos muy lejanos (LOD 2)."""
	var males: Array = []
	var females: Array = []
	
	for v in villagers:
		if not is_instance_valid(v) or not v.is_alive: continue
		if v._lod_level != 2: continue  # solo LOD 2 — modelo invisible
		
		if v.gender == "female":
			females.append(v)
		else:
			males.append(v)
	
	_update_mm(_mm_male, males)
	_update_mm(_mm_female, females)
	
	if _mm_male: _mm_male.visible = not males.is_empty()
	if _mm_female: _mm_female.visible = not females.is_empty()

func _update_mm(mmi: MultiMeshInstance3D, vlist: Array) -> void:
	if not mmi or not mmi.multimesh or not mmi.multimesh.mesh: return
	var mm: MultiMesh = mmi.multimesh
	var count: int = vlist.size()
	
	if mm.instance_count < count:
		mm.instance_count = maxi(count, mm.instance_count * 2)
	
	mm.visible_instance_count = count
	
	for i in count:
		var v = vlist[i]
		var t := Transform3D()
		t = t.scaled(Vector3.ONE * VILLAGER_SCALE)
		var dir_flat := Vector3(v.velocity.x, 0, v.velocity.z)
		if dir_flat.length_squared() > 0.01:
			t.basis = Basis.looking_at(dir_flat.normalized(), Vector3.UP, true).scaled(Vector3.ONE * VILLAGER_SCALE)   # el modelo mira a +Z: sin use_model_front caminaban de espaldas
		else:
			var rot_y: float = v.rotation.y if is_finite(v.rotation.y) else 0.0
			t.basis = Basis(Vector3.UP, rot_y).scaled(Vector3.ONE * VILLAGER_SCALE)
		t.origin = v.global_position
		mm.set_instance_transform(i, t)
