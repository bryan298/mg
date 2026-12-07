extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La venda del curado, de cerca (paso 12d; docs/referencias/fase12/salud_4_curandero.jpg, panel WOUNDED).
## Una aldeana herida y curada, quieta en la plaza mirando a +X: comprueba que la venda se ve, que va
## sobre el antebrazo izquierdo (la falda tapa la canilla) y que se va cuando la herida se cierra; saca
## fotos de costado, de frente y de tres cuartos.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_venda.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/venda/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var who = null
var spot := Vector3.ZERO
var fails := 0
const VIEWS := [["izq", PI], ["frente", PI * 0.5], ["tres_cuartos", PI * 0.75], ["der", 0.0]]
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
func _venda():
	var body: Dictionary = m.people_view._near.get(who.id, {})
	return body.get("venda")

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if who != null:   # quieta en su lugar, mirando a +X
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
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
			var women: Array = adults.filter(func(p): return p.sex == "f")
			who = women[0] if not women.is_empty() else adults[0]
			m.people_sim.interrupt(who)
			spot = t.spawn + Vector3(26, 0, 14)
			spot.y = t.ground_height(spot.x, spot.z)
			who.plan = [load("res://src/people/plan.gd").wait(9999.0, "posa", spot + Vector3(10, 0, 0))]
			who.wounded = true
			who.health = 50.0
			who.treated_until = float(clock.day) + 0.9
			who.step = 0
			_next()
		1:   # la venda aparece, en el antebrazo
			if _wait(1500): return false
			var venda = _venda()
			_check("la venda se ve", venda != null and venda.visible)
			var bone := ""
			if venda != null and venda.get_parent() is BoneAttachment3D: bone = String(venda.get_parent().bone_name)
			_check("sobre el antebrazo izquierdo", bone.contains("LeftForeArm"), bone)
			_next()
		2:
			m.camera_rig.yaw = VIEWS[vi][1]
			m.camera_rig.focus(spot + Vector3(0, 0.9, 0), 3.0)
			if _wait(900): return false
			_shot("venda_%s.png" % VIEWS[vi][0])
			vi += 1
			t0 = Reloj.ms()
			if vi >= VIEWS.size(): _next()
		3:   # sana: la venda se va
			if _wait(200): return false
			who.health = 96.0
			who.need_t = 1.0
			_next()
		4:
			if _wait(1500): return false
			var venda = _venda()
			_check("sana y se saca la venda", not who.wounded and (venda == null or not venda.visible), "herida %s" % str(who.wounded))
			print("SONDA_VENDA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
