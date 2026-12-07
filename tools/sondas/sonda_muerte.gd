extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La muerte, parte a, en el juego (paso 11.5·4; docs/referencias/fase11/vida_7_cementerio.jpg): cuando
## alguien muere, el cuerpo queda donde estaba, envuelto en su mortaja, del tamaño de su edad; el aviso
## sale como siempre y el muerto queda anotado.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_muerte.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/muerte/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var adult = null
var child = null
var where_a := Vector3.ZERO
var where_c := Vector3.ZERO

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
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Reloj.ms() > 180000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "bodies_view" in m or m.bodies_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 11.0
			m.weather.force_now("despejado")
			var day: float = float(clock.day)
			for p in m.people.all():
				if child == null and p.stage(day) == "nino" and not p.in_cradle: child = p
				elif adult == null and p.stage(day) != "nino": adult = p
			_check("hay un adulto y un chico", adult != null and child != null)
			clock.set_speed(1.0)
			_next()
		1:
			if _wait(3000): return false
			where_a = adult.position
			where_c = child.position
			var ida: int = adult.id
			var idc: int = child.id
			var name_a: String = adult.name
			m.people_sim.die(adult, "hambre")
			m.people_sim.die(child, "frío")
			_check("ya no están entre los vivos", m.people.get_person(ida) == null and m.people.get_person(idc) == null)
			var ra: Dictionary = m.deaths.get_dead(ida)
			_check("quedan anotados", not ra.is_empty() and ra.nombre == name_a and ra.causa == "hambre" and not m.deaths.get_dead(idc).is_empty())
			_check("el aviso de siempre", _said(name_a + " murió") != "", _said(name_a))
			var ba = m.bodies_view.body_of(ida)
			var bc = m.bodies_view.body_of(idc)
			var off_piles := true
			for pile in m.stocks.piles:
				if ba and _flat(ba.position, pile.centro) < 1.85: off_piles = false
			var dry: bool = ba != null and not t.is_water(ba.position.x, ba.position.z)
			_check("el cuerpo, donde murió (corrido si cayó encima de una pila)", ba != null and _flat(ba.position, where_a) < 10.0 and off_piles and dry and Vector3(ra.pos).distance_to(ba.position) < 0.5, "%.2f m" % (_flat(ba.position, where_a) if ba else -1.0))
			_check("el del chico, más chico", ba != null and bc != null and bc.scale.x < ba.scale.x - 0.1, "%.2f contra %.2f" % [bc.scale.x if bc else 0.0, ba.scale.x if ba else 0.0])
			m.camera_rig.yaw = 0.8
			m.camera_rig.focus(Vector3(where_a.x, t.ground_height(where_a.x, where_a.z), where_a.z), 6.0)
			adult = ida
			_next()
		2:
			if _wait(2000): return false
			_shot("muerte_01_cuerpo.png")
			m.camera_rig.focus(Vector3(where_c.x, t.ground_height(where_c.x, where_c.z), where_c.z), 6.0)
			_next()
		3:
			if _wait(2000): return false
			_shot("muerte_02_chico.png")
			# Se guarda y vuelve
			var back = load("res://src/people/deaths.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.deaths.save_state())))
			var same: bool = back.dead.size() == m.deaths.dead.size() and back.dead.size() >= 2
			for i in mini(back.dead.size(), m.deaths.dead.size()):
				if int(back.dead[i].id) != int(m.deaths.dead[i].id) or Vector3(back.dead[i].pos).distance_to(m.deaths.dead[i].pos) > 0.01 or int(back.dead[i].tumba) != int(m.deaths.dead[i].tumba): same = false
			_check("se guarda", same)
			print("SONDA_MUERTE ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
