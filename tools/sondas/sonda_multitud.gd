extends SceneTree
## 300 personas (paso 7.2 de docs/ALDEANOS.md): los FPS y el costo del dibujo con mucha gente,
## de cerca, a media distancia y de lejos. Llegan 292 más a los 8 del naufragio, repartidos
## hasta 160 m del campamento, y se les manda caminar lejos para que haya de todo en pantalla.
## Con "modo=esqueletos" el dibujo usa esqueleto para todos (la base de comparación).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var frames := 0
var views := []
var vi := 0
var mode := ""
var results := []
var gpu_sum := 0.0
var cpu_sum := 0.0
var meas := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("modo="): mode = a.get_slice("=", 1)
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 400000: print("TIMEOUT"); quit(); return false
	frames += 1
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			RenderingServer.viewport_set_measure_render_time(root.get_viewport().get_viewport_rid(), true)
			if mode == "esqueletos" and "force_tier" in m.people_view: m.people_view.force_tier = "cerca"
			var news: Array = m.people.add_arrivals(292, 4242, t.spawn, 160.0, t, clock.day)
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			for p in news:   # que caminen lejos: así hay gente cerca, a media distancia y lejos
				var a := rng.randf() * TAU
				var r := rng.randf_range(20.0, 170.0)
				var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * r
				if not t.is_water(q.x, q.z):
					m.people_sim.assign(p, [{"k": "ir", "x": q.x, "z": q.z, "que": "va lejos"}, {"k": "esperar", "s": 60.0, "que": "descansa"}])
			print("GENTE %d" % m.people.count())
			m.camera_rig.dof_enabled = true
			views = [[t.spawn, 30.0, 0.6, "cerca"], [t.spawn, 90.0, 0.6, "media"], [t.spawn, 170.0, 0.6, "lejos"]]
			_view(0)
			_next()
		1:
			if _wait(6000):   # que se repartan
				frames = 0
				gpu_sum = 0.0
				cpu_sum = 0.0
				meas = 0
				return false
			var vp := root.get_viewport().get_viewport_rid()
			gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			meas += 1
			if _wait(9000): return false
			var fps := frames / 3.0
			var s: Dictionary = m.people_sim.stats
			print("VISTA %-6s %5.1f FPS · llamadas de dibujo %d · objetos %d · primitivas %dk" % [views[vi][3], fps,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
			results.append(fps)
			print("   tiempo de dibujo por cuadro: GPU %.2f ms · CPU %.2f ms" % [gpu_sum / maxf(meas, 1), cpu_sum / maxf(meas, 1)])
			gpu_sum = 0.0
			cpu_sum = 0.0
			meas = 0
			if vi == 0:
				RenderingServer.force_draw(true, 0.0)
				root.get_viewport().get_texture().get_image().save_png(OUT + "multitud_%s_cerca.png" % (mode if mode != "" else "capas"))
			vi += 1
			if vi >= views.size():
				var s2: Dictionary = m.people_sim.stats
				print("BUCLE de la gente: %.2f ms por cuadro · caminos %d (%.2f ms c/u) · en el agua %d · no llegaron %d" % [s2.step_us / 1000.0 / maxf(s2.steps, 1), s2.paths, s2.path_us / 1000.0 / maxf(s2.paths, 1), s2.wet, s2.unreachable])
				if "stats" in m.people_view: print("DIBUJO de la gente: %s" % str(m.people_view.stats))
				quit()
				return false
			_view(vi)
			t0 = Time.get_ticks_msec() - 3000
	return false

func _view(i: int) -> void:
	m.camera_rig.yaw = views[i][2]
	m.camera_rig.focus(views[i][0], views[i][1])

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
