extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El abrigo de piel, de cerca (paso 12e; docs/referencias/fase12/caza_2_cuero_ropa.jpg, paneles CLOTHES y
## WINTER). Un aldeano y una aldeana con abrigo, quietos en la plaza mirando a +X: comprueba que la capa
## se ve, va en la columna y se va cuando se gasta; fotos de costado, de frente, de atrás y de tres cuartos.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_abrigo.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/abrigo/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var who = null
var spot := Vector3.ZERO
var fails := 0
const VIEWS := [["izq", PI], ["frente", PI * 0.5], ["tres_cuartos", PI * 0.75], ["atras", -PI * 0.5], ["atras_34", -PI * 0.25]]
var other = null
var vi := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _coat(p):
	var body: Dictionary = m.people_view._near.get(p.id, {})
	return body.get("abrigo")

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if who != null:   # quietos en su lugar, mirando a +X
		who.position = spot
		who.heading = Vector3(1, 0, 0)
		other.position = spot + Vector3(0, 0, 1.4)
		other.heading = Vector3(1, 0, 0)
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
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
			var women: Array = adults.filter(func(p): return p.sex == "f")
			var men: Array = adults.filter(func(p): return p.sex == "m")
			who = women[0] if not women.is_empty() else adults[0]
			other = men[0] if not men.is_empty() else adults[1]
			spot = t.spawn + Vector3(26, 0, 14)
			spot.y = t.ground_height(spot.x, spot.z)
			for p in [who, other]:
				m.people_sim.interrupt(p)
				p.plan = [load("res://src/people/plan.gd").wait(9999.0, "posa", spot + Vector3(10, 0, 0))]
				p.step = 0
				p.coat_until = float(clock.day) + 20.0
			_next()
		1:   # el abrigo se ve, en la columna
			if _wait(1500): return false
			for p in [who, other]:
				var c = _coat(p)
				_check("se ve el abrigo de " + p.name, c != null and c.visible)
				var bone := ""
				if c != null and c.get_parent() is BoneAttachment3D: bone = String(c.get_parent().bone_name)
				_check("en la columna", bone.contains("Spine"), bone)
			_next()
		2:
			m.camera_rig.yaw = VIEWS[vi][1]
			m.camera_rig.focus(spot + Vector3(0, 0.9, 0.7), 4.0)
			if _wait(900): return false
			_shot("abrigo_%s.png" % VIEWS[vi][0])
			vi += 1
			t0 = Reloj.ms()
			if vi >= VIEWS.size(): _next()
		3:   # se gasta: no se ve más
			if _wait(200): return false
			who.coat_until = float(clock.day) - 0.1
			_next()
		4:
			if _wait(800): return false
			var c = _coat(who)
			_check("gastado, no se ve", c == null or not c.visible)
			print("SONDA_ABRIGO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
