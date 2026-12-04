extends SceneTree
## Ojo (para todas las sondas): este script se compila ANTES de que existan los autoloads
## (Clock, Events, Game). No nombrar tipos del juego (RtsCamera, TerrainData…) ni los
## autoloads directo: variables sin tipo y root.get_node("/root/Game").
## El mundo del reinicio: isla, terreno, mar, cielo y cámara. Fotos desde el campamento
## a distintas horas, la colina del faro, la costa y la isla entera desde lo alto.
## Uso: Godot --audio-driver Dummy --resolution 1600x900 --path . -s tools/sondas/sonda_mundo.gd [-- semilla=N]
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m: Node = null
var cliff_yaw := 0.0
var cliff_pt := Vector3.ZERO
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
	if Time.get_ticks_msec() > 240000: print("TIMEOUT"); quit(); return false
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
			_view(best, 70.0, 0.3, 9.0)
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
			# Un acantilado, mirado desde el mar con la cámara baja
			var best: Vector3 = t.spawn
			var best_c := 0.0
			var w: float = t.world_size()
			for i in 4000:
				var q := Vector3(randf() * w, 0, randf() * w)
				var h: float = t.get_height(q.x, q.z)
				if h > 6.0 and h < 22.0:
					var c: float = t.layer_at("cliff", q.x, q.z)
					if c > best_c and t.slope_deg(q.x, q.z) < 15.0:
						# que tenga mar cerca (borde del acantilado)
						for a in 8:
							var o: Vector3 = q + Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * 18.0
							if t.is_water(o.x, o.z):
								best_c = c; best = q; best.y = h
								var to_sea: Vector3 = (o - q).normalized()
								cliff_yaw = atan2(-to_sea.x, -to_sea.z) + PI
								break
			print("ACANTILADO en ", best, " capa ", best_c)
			cliff_pt = best
			_view(best, 42.0, cliff_yaw, 16.5)
			_next()
		7:
			if _wait(1500): return false
			_shot("09_acantilado.png")
			var c0 = t.landmarks.get("circulo_0", t.spawn)
			_view(c0, 30.0, 0.9, 15.5)
			_next()
		8:
			if _wait(2000): return false
			_shot("10_circulo_de_piedras.png")
			var nw = t.landmarks.get("naufragio", t.spawn)
			_view(nw, 34.0, 2.6, 8.5)
			_next()
		9:
			if _wait(2000): return false
			_shot("11_naufragio.png")
			_view(t.landmarks["faro"], 32.0, 3.6, 11.0)
			_next()
		10:
			if _wait(2000): return false
			_shot("12_ruina_del_faro.png")
			# Suelo del bosque: un lugar con bosque denso y llano, lejos del campamento
			var best: Vector3 = t.spawn
			var w: float = t.world_size()
			for i in 6000:
				var q := Vector3(randf() * w, 0, randf() * w)
				var fo: float = t.layer_at("forest", q.x, q.z)
				if fo > 0.45 and fo < 0.75 and t.get_height(q.x, q.z) > 2.5 and t.slope_deg(q.x, q.z) < 8.0 and q.distance_to(Vector3(t.spawn.x, 0, t.spawn.z)) > 90.0:
					best = q; best.y = t.get_height(q.x, q.z); break
			_view(best, 42.0, 1.3, 13.0)
			_next()
		11:
			if _wait(2500): return false
			_shot("13_suelo_del_bosque.png")
			# Encuadres como las referencias de la fase 0 (docs/referencias/fase0/), a la tarde
			_view(cliff_pt, 120.0, cliff_yaw + 0.5, 16.5)
			_next()
		12:
			if _wait(2500): return false
			_shot("20_ref_costa.png")
			_view(Vector3(t.world_size() * 0.5, 0, t.world_size() * 0.5), 170.0, 0.8, 16.5)
			_next()
		13:
			if _wait(2500): return false
			_shot("21_ref_isla.png")
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
