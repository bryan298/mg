extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Un modelo por foto (10-dic, para los lotes de Gemini): cada modelo solo, en el terreno y con la luz del juego, con la
## cámara a tres cuartos encuadrada a su tamaño. Corrida en el juego de antes y en el de después, da el antes y el después
## de cada edificio. Lo que el juego esconde o mueve por código (la luz de la ventana, los niveles de un puesto) sale como
## viene en el .glb.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_modelo.gd -- modelos=ayuntamiento_1,porton [carpeta=assets/buildings/salmar]
var OUT: String = _fotos() + "/salmar_sondas/reinicio/modelo/"
var fase := 0
var t0 := 0
var m = null
var t = null
var base := Vector3.INF
var models: Array = []
var folder := "res://assets/buildings/salmar/"
var node: Node3D = null
var cam: Camera3D = null

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("modelos="): models = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("carpeta="): folder = "res://" + a.get_slice("=", 1).trim_suffix("/") + "/"
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms

## La caja del modelo en el mundo (todas sus mallas).
func _box(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.people_view.visible = false
			base = t.spawn + Vector3(-30, 0, 30)
			base.y = t.ground_height(base.x, base.z)
			cam = Camera3D.new()
			m.add_child(cam)
			cam.fov = 40.0
			cam.current = true
			fase = 1
		1:
			if models.is_empty():
				print("SONDA_MODELO OK")
				quit()
				return false
			if node: node.queue_free()
			var path: String = folder + String(models[0]) + ".glb"
			if not ResourceLoader.exists(path):
				print("FALLA falta ", path)
				models.pop_front()
				return false
			node = (load(path) as PackedScene).instantiate()
			m.add_child(node)
			node.global_position = base
			t0 = Reloj.ms()
			fase = 2
		2:
			if _wait(400): return false
			var box := _box(node)
			var c := box.get_center()
			var r := maxf(box.size.length() * 0.5, 0.5)
			cam.global_position = c + Vector3(0.75, 0.55, 1.0).normalized() * r / tan(deg_to_rad(cam.fov * 0.5)) * 1.05   # tres cuartos, de arriba
			cam.look_at(c, Vector3.UP)
			fase = 3
			t0 = Reloj.ms()
		3:
			if _wait(400): return false
			_shot("%s.png" % models.pop_front())
			fase = 1
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
