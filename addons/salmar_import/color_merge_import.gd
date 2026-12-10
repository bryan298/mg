@tool
extends EditorScenePostImportPlugin
## Al importar un .glb de assets/buildings/ junta los colores lisos de cada malla (ColorMerge), ANTES de
## que Godot genere los niveles de detalle y las mallas de sombra (_pre_process). Cada archivo tiene la
## opción "salmar/juntar_colores" en su panel de importación: prendida para los edificios, apagada para
## el resto. Un edificio nuevo de Gemini queda optimizado al copiarlo en la carpeta y reimportar.

const DIRS := ["res://assets/buildings/", "res://assets/roads/"]
const OPTION := "salmar/juntar_colores"
const MATTE := "salmar/mate_desde"   ## los caminos: lo mate se junta aunque la rugosidad difiera (ColorMerge.key_of)

func _get_import_options(path: String) -> void:
	var on := false
	for d in DIRS: on = on or path.begins_with(d)
	add_import_option(OPTION, on)
	add_import_option(MATTE, 0.55 if path.begins_with("res://assets/roads/") else 2.0)

func _pre_process(scene: Node) -> void:
	if not bool(get_option_value(OPTION)): return
	var before := 0
	var after := 0
	for n in scene.find_children("*", "ImporterMeshInstance3D", true, false):
		var mi := n as ImporterMeshInstance3D
		var mesh := mi.mesh
		if mesh == null or mesh.get_blend_shape_count() > 0: continue
		var surfaces: Array = []
		for i in mesh.get_surface_count():
			surfaces.append({"primitive": mesh.get_surface_primitive_type(i), "arrays": mesh.get_surface_arrays(i),
				"material": mesh.get_surface_material(i), "name": mesh.get_surface_name(i)})
		var merged := ColorMerge.merge(surfaces, float(get_option_value(MATTE)))
		before += surfaces.size()
		after += merged.size()
		if merged.size() == surfaces.size(): continue
		var out := ImporterMesh.new()
		out.resource_name = mesh.resource_name
		for s in merged:
			out.add_surface(int(s.primitive), s.arrays, [], {}, s.material, String(s.name))
		mi.mesh = out
	if before != after: print("[salmar_import] %s: %d superficies → %d" % [scene.name, before, after])
