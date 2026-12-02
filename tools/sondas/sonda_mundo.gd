extends SceneTree
## Ojo (para todas las sondas): este script se compila ANTES de que existan los autoloads
## (Clock, Events, Game). No nombrar tipos del juego (RtsCamera, TerrainData…) ni los
## autoloads directo: variables sin tipo y root.get_node("/root/Game").
## El mundo del reinicio: isla, terreno, mar, cielo y cámara. Fotos desde el campamento
## a distintas horas, la colina del faro, la costa y la isla entera desde lo alto.
## Uso: Godot --audio-driver Dummy --resolution 1600x900 --path . -s tools/sondas/sonda_mundo.gd [-- semilla=N]
const OUT := "/tmp/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m: Node = null
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")   # la semilla: "-- semilla=N" (por defecto, al azar)
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n, " FPS ", Engine.get_frames_per_second())
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _view(p: Vector3, zoom: float, yaw: float, hour: float) -> void:
	var cam = m.camera_rig
	cam.yaw = yaw
	cam.focus(p, zoom)
	m.atmosphere.apply_hour(hour)
	root.get_node("/root/Clock").hour = hour
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 120000: print("TIMEOUT"); quit(); return false
	m = current_scene
	if m == null or not "camera_rig" in m or m.camera_rig == null: return false
	var t = root.get_node("/root/Game").terrain
	if t == null: return false
	if fase == 0: root.get_node("/root/Clock").running = false   # la hora la fija la sonda
	match fase:
		0:
			_view(t.spawn, 55.0, 0.6, 10.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("01_campamento_manana.png")
			_view(t.spawn, 22.0, 2.2, 17.5)
			_next()
		2:
			if _wait(1500): return false
			_shot("02_campamento_cerca_tarde.png")
			_view(t.landmarks["faro"], 70.0, 1.0, 12.0)
			_next()
		3:
			if _wait(1500): return false
			_shot("03_colina_del_faro.png")
			# La costa más cercana al campamento
			var c: Vector3 = t.spawn
			var best: Vector3 = c
			for a in 32:
				for r in range(60, 420, 6):
					var p: Vector3 = c + Vector3(cos(a * TAU / 32.0), 0, sin(a * TAU / 32.0)) * r
					if t.is_water(p.x, p.z):
						if best == c or p.distance_to(c) < best.distance_to(c): best = p
						break
			_view(best, 45.0, 0.3, 9.0)
			_next()
		4:
			if _wait(1500): return false
			_shot("04_costa.png")
			_view(Vector3(t.world_size() * 0.5, 0, t.world_size() * 0.5), 170.0, 0.0, 13.0)
			m.camera_rig.dof_enabled = false
			_next()
		5:
			if _wait(1500): return false
			_shot("05_isla_desde_arriba.png")
			m.camera_rig.dof_enabled = true
			_view(t.spawn, 60.0, 0.6, 22.5)
			_next()
		6:
			if _wait(1500): return false
			_shot("06_noche.png")
			quit()
	return false
