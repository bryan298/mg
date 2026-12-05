extends SceneTree
## El gesto del cazador, de cerca (paso 12b; docs/referencias/fase12/caza_1_cazador.jpg, panel THE HUNTER:
## de pie con el arco, agachado acechando, tensando y con la cuerda en la mejilla). Un aldeano en la plaza,
## mirando a +X, con el gesto fijo (PeopleView.pose_override) y fotos de costado, de frente y de tres
## cuartos. Es la sonda para ajustar Archer: que el brazo del arco apunte adelante, que la mano de la
## cuerda llegue a la mejilla con el codo atrás, que agachado no se hunda en el suelo.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_arquero.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/arquero/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var who = null
var spot := Vector3.ZERO
const POSES := [["reposo", Vector3(0, 0, 0)], ["arco_arriba", Vector3(0, 1, 0)], ["tensado", Vector3(0, 1, 1)], ["agachado_tensado", Vector3(0.55, 1, 1)], ["agachado", Vector3(1, 0.3, 0)]]
const VIEWS := [["izq", PI], ["frente", PI * 0.5], ["tres_cuartos", PI * 0.75], ["der", 0.0]]
var pi_ := 0
var vi := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 240000: print("FALLA TIMEOUT"); quit(1); return false
	if who != null:   # quieto en su lugar, mirando a +X
		who.position = spot
		who.heading = Vector3(1, 0, 0)
	match fase:
		0:
			m = current_scene
			if m == null or not "people_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 11.0
			clock.set_speed(1.0)
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			who = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)[0]
			m.people_sim.interrupt(who)
			spot = t.spawn + Vector3(26, 0, 14)
			spot.y = t.ground_height(spot.x, spot.z)
			who.plan = [load("res://src/people/plan.gd").wait(9999.0, "posa", spot + Vector3(10, 0, 0))]
			who.step = 0
			_next()
		1:
			m.people_view.pose_override[who.id] = POSES[pi_][1]
			m.camera_rig.yaw = VIEWS[vi][1]
			m.camera_rig.focus(spot + Vector3(0, 1.0, 0), 4.5)
			if _wait(900): return false
			_shot("arquero_%s_%s.png" % [POSES[pi_][0], VIEWS[vi][0]])
			vi += 1
			if vi >= VIEWS.size():
				vi = 0
				pi_ += 1
			t0 = Time.get_ticks_msec()
			if pi_ >= POSES.size():
				print("SONDA_ARQUERO OK")
				quit(0)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
