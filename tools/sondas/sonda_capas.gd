extends SceneTree
## ¿De lejos se ve igual que de cerca? (paso 7.2 de docs/ALDEANOS.md). Con el juego en pausa,
## la misma foto con todos en la capa de cerca (esqueletos) y con todos en la de lejos
## (MultiMesh con la textura de huesos), caminando y quietos. Tienen que dar la misma pose, el
## mismo lugar y el mismo aspecto; la diferencia entre las fotos se mide.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var shots := {}
var fails := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> Image:
	RenderingServer.force_draw(true, 0.0)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OUT + n)
	print("FOTO ", n)
	return img
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			m.camera_rig.dof_enabled = false
			m.camera_rig.yaw = 0.7
			m.camera_rig.focus(t.spawn, 16.0)
			_next()
		1:
			if _wait(5000): return false   # que caminen un rato
			clock.set_speed(0.0)           # todo quieto: poses congeladas
			m.people_view.force_tier = "cerca"
			_next()
		2:
			if _wait(800): return false
			shots.cerca = _shot("capas_01_cerca.png")
			var walking := 0
			for p in m.people.all(): if m.people_sim.is_walking(p.id): walking += 1
			print("caminando %d de %d" % [walking, m.people.count()])
			m.people_view.force_tier = "lejos"
			_next()
		3:
			if _wait(800): return false
			shots.lejos = _shot("capas_02_lejos.png")
			var met: Dictionary = shots.cerca.compute_image_metrics(shots.lejos, true)
			print("CERCA vs LEJOS: diferencia media %.2f / 255 · máxima %.0f · rms %.2f" % [met.mean, met.max, met.root_mean_squared])
			_check("de lejos se ve como de cerca (misma pose y lugar)", met.mean < 1.5, "%.2f" % met.mean)
			m.people_view.force_tier = ""
			clock.set_speed(1.0)
			print("CAPAS: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
