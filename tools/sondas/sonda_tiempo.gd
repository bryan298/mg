extends SceneTree
## La regla del tiempo, en el juego (docs/ARQUITECTURA.md, "El tiempo"), con el agente de
## prueba de la navegación (NavWalkers):
##   1. Mismo resultado: 100 caminantes, 20 s de juego a ×1, a ×5 y a ×5 pensando cada 4
##      cuadros (lo lejano). Tienen que terminar en el mismo lugar.
##   2. Lo que cuesta: 100 caminantes que van y vienen por la isla, 8 s reales a ×1 y 8 a ×5:
##      FPS, pasos de física, caminos pedidos por segundo y su costo, espera en la fila,
##      llegadas, y que nadie pise el agua. Y una foto.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
const COUNT := 100
const GAME_S := 20.0
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var walkers = null
var runs := [[1.0, 1], [5.0, 1], [5.0, 4]]
var run := 0
var results: Array = []
var frames := 0
var phys := 0
var fails := 0
var base_fps := 0.0

class PhysCounter extends Node:
	var n := 0
	func _physics_process(_d: float) -> void: n += 1

var counter: PhysCounter = null

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _spawn(instant: bool, radius: float = 220.0) -> void:
	walkers = load("res://src/nav/nav_walkers.gd").new()
	walkers.name = "Caminantes"
	m.add_child(walkers)
	walkers.nav = m.nav
	walkers.setup(t, m.get_world_3d().navigation_map, COUNT, 77, t.spawn, radius, instant)

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 400000: print("TIMEOUT"); quit(); return false
	frames += 1
	match fase:
		0:
			m = current_scene
			if m == null or not "nav" in m or m.nav == null or m.nav.pending > 0 or m.nav.tiles == 0: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false   # el día no cambia (sin autoguardado) pero la velocidad sí vale
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.camera_rig.dof_enabled = false
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(t.spawn, 95.0)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)   # FPS sin el tope de la pantalla
			counter = PhysCounter.new()
			root.add_child(counter)
			_next()
		1:
			# Corrida exacta: 20 s de juego con la velocidad y el LOD de `runs[run]`
			if _wait(800): return false
			clock.set_speed(runs[run][0])
			_spawn(true)
			walkers.wander = false
			walkers.lod_every = runs[run][1]
			walkers.time_limit = GAME_S
			_next()
		2:
			if walkers.game_time < GAME_S: return false
			walkers.flush()
			results.append(walkers.positions())
			print("CORRIDA ×%d, piensa cada %d: %d cuadros para %.1f s de juego, %d llegaron" % [runs[run][0], runs[run][1], walkers.frame, walkers.game_time, walkers.stats.arrivals])
			walkers.queue_free()
			clock.set_speed(1.0)
			run += 1
			if run < runs.size():
				fase = 1
				t0 = Time.get_ticks_msec()
				return false
			for r in range(1, results.size()):
				var worst := 0.0
				for i in COUNT: worst = maxf(worst, (results[r][i] as Vector3).distance_to(results[0][i]))
				_check("×%d pensando cada %d termina igual que ×1" % [runs[r][0], runs[r][1]], worst < 0.01, "diferencia máxima %.4f m" % worst)
			_next()
		3:
			# Sin caminantes: los FPS de base en esta vista
			if _wait(1000):
				frames = 0
				return false
			if _wait(3000): return false
			base_fps = frames / 2.0
			# Destinos a menos de 90 m: van y vienen seguido y la fila trabaja de verdad
			_spawn(false, 90.0)
			_measure_start()
			_next()
		4, 5:
			if fase == 4 and _wait(4000) == false and not FileAccess.file_exists(OUT + "tiempo_01_caminantes.png"):
				RenderingServer.force_draw(true, 0.0)
				root.get_viewport().get_texture().get_image().save_png(OUT + "tiempo_01_caminantes.png")
				print("FOTO tiempo_01_caminantes.png")
			if _wait(8000): return false
			_report(1.0 if fase == 4 else 5.0)
			if fase == 4:
				clock.set_speed(5.0)
				_measure_start()
				_next()
			else:
				clock.set_speed(1.0)
				print("TIEMPO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
				quit()
	return false

var _m0 := {}
func _measure_start() -> void:
	t0 = Time.get_ticks_msec()
	frames = 0
	counter.n = 0
	_m0 = walkers.stats.duplicate()
	_m0["game"] = walkers.game_time
	walkers.queue.max_wait = 0
	walkers.stats.step_us_max = 0

func _report(speed: float) -> void:
	var s: float = (Time.get_ticks_msec() - t0) / 1000.0
	var st: Dictionary = walkers.stats
	var paths: int = st.paths - _m0.paths
	var fps: float = frames / s
	print("×%d con %d caminantes: %.0f FPS (sin ellos %.0f) · %.0f pasos de física por segundo real · %.1f s de juego por segundo real" % [
		speed, COUNT, fps, base_fps, counter.n / s, (walkers.game_time - _m0.game) / s])
	print("   caminos: %.1f por segundo real, %.2f ms cada uno · espera máxima en la fila %d cuadros · %d llegadas · puntos mojados %d de %d" % [
		paths / s, (st.path_us - _m0.path_us) / 1000.0 / maxf(paths, 1), walkers.queue.max_wait, st.arrivals - _m0.arrivals, st.wet - _m0.wet, st.samples - _m0.samples])
	var steps: int = st.steps - _m0.steps
	print("   el bucle de los caminantes: %.2f ms por cuadro en promedio, %.2f ms el peor" % [(st.step_us - _m0.step_us) / 1000.0 / maxf(steps, 1), st.step_us_max / 1000.0])
	_check("×%d: nadie pisa el agua" % speed, st.wet - _m0.wet == 0)
	_check("×%d: ningún cuadro se traba por los caminos (peor < 6 ms)" % speed, st.step_us_max < 6000, "%.2f ms" % (st.step_us_max / 1000.0))
	_check("×%d: el tiempo de juego va a la velocidad elegida" % speed, absf((walkers.game_time - _m0.game) / s - speed) < 0.25 * speed)
	_check("×%d: 60 pasos de física por segundo real (no se multiplican)" % speed, absf(counter.n / s - 60.0) < 6.0)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
