extends SceneTree
# Carga cada .gd del proyecto (fuera de addons) para forzar su compilación.
var total := 0
var fallas: Array[String] = []
func _recorrer(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for sub in d.get_directories():
		# addons: de terceros; sondas: este script está ahí y cargarse a sí mismo mientras
		# corre hace caer a Godot (señal 11).
		if sub == "addons" or sub == "sondas" or sub.begins_with("."): continue
		_recorrer(dir.path_join(sub))
	for f in d.get_files():
		if f.ends_with(".gd"):
			total += 1
			var p := dir.path_join(f)
			var s = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
			if s == null or not (s is GDScript) or not s.can_instantiate():
				fallas.append(p)
func _init() -> void:
	_recorrer("res://")
	print("COMPILADOS=%d FALLAS=%d" % [total, fallas.size()])
	for f in fallas: print("FALLA ", f)
	quit()
