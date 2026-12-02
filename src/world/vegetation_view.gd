class_name VegetationView
extends Node3D
## Dibuja lo que reparte VegetationPlanner: un MultiMesh por modelo, por parte del
## modelo (tronco, copa…) y por trozo del mundo, para que Godot descarte lo que no está
## en cámara. Lo chico (flores, helechos, piedritas) desaparece de lejos.
## Los modelos salen de assets/trees/salmar y assets/ground/salmar (arte de bloques).

const TREE_DIR := "res://assets/trees/salmar/"
const GROUND_DIR := "res://assets/ground/salmar/"
const CHUNK_BIG: float = 256.0      ## árboles y rocas
const CHUNK_SMALL: float = 128.0    ## flores, helechos, matas
## tipo (prefijo) → [distancia de visibilidad (0 = siempre), sombra]
const KINDS: Dictionary = {
	"pine": [0.0, true], "oak": [0.0, true], "birch": [0.0, true],
	"roca": [600.0, true], "piedra_grande": [600.0, true],
	"mata": [380.0, true], "helecho": [200.0, false], "flores": [170.0, false],
	"piedra_chica": [220.0, true], "tronco_deriva": [260.0, true],
}

var instance_count: int = 0
var node_count: int = 0
var _parts_cache: Dictionary = {}

func build(plan: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	instance_count = 0
	node_count = 0
	for kind in plan:
		if kind == "grass": continue
		var parts := _parts(kind)
		if parts.is_empty(): continue
		var cfg: Array = _cfg(kind)
		var chunk: float = CHUNK_BIG if cfg[0] == 0.0 or kind.begins_with("roca") else CHUNK_SMALL
		var groups := {}
		for xf in plan[kind]:
			var key := Vector2i(int(xf.origin.x / chunk), int(xf.origin.z / chunk))
			if not groups.has(key): groups[key] = []
			groups[key].append(xf)
		for key in groups:
			var xfs: Array = groups[key]
			instance_count += xfs.size()
			for part in parts:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part[0]
				mm.instance_count = xfs.size()
				var local: Transform3D = part[1]
				for i in xfs.size():
					mm.set_instance_transform(i, xfs[i] * local)
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cfg[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if cfg[0] > 0.0:
					mmi.visibility_range_end = cfg[0]
					mmi.visibility_range_end_margin = cfg[0] * 0.1
					mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				add_child(mmi)
				node_count += 1

func _cfg(kind: String) -> Array:
	for pre in KINDS:
		if kind.begins_with(pre): return KINDS[pre]
	return [300.0, true]

## Las mallas de un modelo con su transform local: [[Mesh, Transform3D], …].
func _parts(kind: String) -> Array:
	if _parts_cache.has(kind): return _parts_cache[kind]
	var path := TREE_DIR + kind + ".glb"
	if not ResourceLoader.exists(path): path = GROUND_DIR + kind + ".glb"
	var out: Array = []
	if ResourceLoader.exists(path):
		var root: Node3D = (load(path) as PackedScene).instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			out.append([m.mesh, _local_to(root, m)])
		root.free()
	else:
		push_warning("Vegetación: falta el modelo %s" % kind)
	_parts_cache[kind] = out
	return out

func _local_to(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
