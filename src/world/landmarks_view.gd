class_name LandmarksView
extends Node3D
## Dibuja los hitos grandes que reparte LandmarkPlanner: la ruina del faro y el galeón
## naufragado (tools/blender/salmar_hitos.py). Los círculos de piedras y los restos del
## naufragio van con la vegetación, por MultiMesh.

const RUIN := "res://assets/buildings/salmar/ruina_faro.glb"
const WRECK := "res://assets/boats/naufragio.glb"
const WRECK_STRIP: Array[String] = []

func build(hitos: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	if hitos.has("faro_ruina"): _place(RUIN, "RuinaFaro", hitos["faro_ruina"], [])
	if hitos.has("naufragio"): _place(WRECK, "Naufragio", hitos["naufragio"], WRECK_STRIP)

func _place(path: String, node_name: String, xf: Transform3D, strip: Array[String]) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("Hitos: falta el modelo %s" % path)
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.name = node_name
	n.transform = xf
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) in strip: mi.queue_free()
	add_child(n)
	return n
