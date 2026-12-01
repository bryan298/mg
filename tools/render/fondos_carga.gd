extends SceneTree
## Renderiza las pantallas de carga desde el cabo del menú (MenuFaroScene).
##   Godot --path . --resolution 1920x1080 -s tools/render/fondos_carga.gd
## Escribe assets/ui/carga_faro_1..3.png. Necesita ventana (no headless): el render
## real con niebla volumétrica y sombras.
const OUT := "res://assets/ui/carga_faro_%d.png"
## ang, dist, altura, corrimiento de la mirada, haz, mirar a (sobre la base del faro)
const SHOTS: Array = [
	[150.0, 60.0, 14.0, 0.0, 200.0, 12.0],    # cerca, el faro contra el ocaso, el haz hacia la cámara
	[250.0, 125.0, 26.0, -8.0, 60.0, 6.0],    # del lado del mar, con el ocaso de frente sobre los acantilados
	[60.0, 120.0, 3.5, -10.0, 300.0, 8.0],    # a ras del agua, desde el lado del sol
]
var scene: Node3D
var t := 0.0
var shot := 0
var wait := 0.0
func _initialize() -> void:
	scene = load("res://scripts/ui/MenuFaroScene.gd").new()
	root.add_child(scene)
func _process(delta: float) -> bool:
	t += delta
	if t < 2.0: return false
	if shot >= SHOTS.size():
		quit(); return false
	var s: Array = SHOTS[shot]
	if wait == 0.0:
		scene.frame(s[0], s[1], s[2], s[3], s[4], s[5])
		wait = t + 1.6          # que la niebla volumétrica se asiente
		return false
	if t < wait: return false
	var img := root.get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT % (shot + 1))
	img.save_png(path)
	print("FONDO ", path, " ", img.get_size())
	shot += 1
	wait = 0.0
	return false
