extends SceneTree
## Compila todos los .gd del código nuevo (src/, test/, tools/sondas/) y cuenta fallas.
## No entra a legacy_reference/ (lo ignora Godot) ni a addons/.
var fallas := 0
var total := 0
func _initialize() -> void:
	for d in ["res://src", "res://test", "res://tools/sondas"]:
		_walk(d)
	print("COMPILADOS=%d FALLAS=%d" % [total, fallas])
	quit()
func _walk(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null: return
	for f in dir.get_files():
		if f.ends_with(".gd") and not f.begins_with("compilar_todo"):
			total += 1
			var s = load(path + "/" + f)
			if s == null or not (s is GDScript) or not s.can_instantiate() and not s.is_tool():
				if s == null: fallas += 1; print("FALLA ", path + "/" + f)
	for sub in dir.get_directories():
		_walk(path + "/" + sub)
