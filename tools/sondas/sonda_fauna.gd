extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La fauna en el juego (paso 12a; docs/ALDEANOS.md 5.21; referencias docs/referencias/fase12/
## caza_1_cazador.jpg, paneles GAME ANIMALS y THE HUNT). Los manchones de ciervos, lejos del campamento,
## con su manada pastando (foto). Un aldeano que se acerca: levantan la cabeza y lo miran (foto); más
## cerca, salen corriendo para el otro lado, toda la manada (foto); lejos, miran un rato y vuelven a
## pastar. Nadie en el agua, nadie fuera de la isla, las patas en el suelo.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_fauna.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/fauna/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var herd := 0                    ## el manchón que se mira
var who = null                   ## el aldeano que se acerca
var lead := -1                   ## el ciervo que lo ve primero
var start_pos := Vector3.ZERO
var wet := 0
var floating := 0
var max_speed := 0.0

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _herd_ids() -> Array:
	return m.wildlife.animals.keys().filter(func(id): return int(m.wildlife.animals[id].lugar) == herd)
func _center() -> Vector3:
	return m.wildlife.places[herd].centro

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if fase >= 2:   # vigila siempre: nadie en el agua, las patas en el suelo
		for a in m.wildlife.animals.values():
			if t.is_water(a.pos.x, a.pos.z): wet += 1
			if absf(a.pos.y - t.ground_height(a.pos.x, a.pos.z)) > 0.05: floating += 1
			max_speed = maxf(max_speed, m.wildlife_run.speed(a.id))
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			_next()
		1:
			if _wait(1500): return false
			var places: Array = m.wildlife.places.filter(func(p): return p.especie == "ciervo")
			_check("hay manchones de ciervos", places.size() >= 2, "%d" % places.size())
			var far: bool = places.all(func(p): return Vector2(p.centro.x - t.spawn.x, p.centro.z - t.spawn.z).length() >= 60.0)
			_check("lejos del campamento", far)
			var total := 0
			for p in places: total += int(p.inicial)
			var deer: int = m.wildlife.animals.values().filter(func(a): return a.especie == "ciervo").size()
			_check("con su manada", deer == total, "%d ciervos" % deer)
			# El manchón más cerca del campamento
			var best := INF
			for p in places:
				var d := Vector2(p.centro.x - t.spawn.x, p.centro.z - t.spawn.z).length()
				if d < best:
					best = d
					herd = int(p.i)
			var c := _center()
			var open := Vector2(t.spawn.x - c.x, t.spawn.z - c.z).normalized()   # del lado del campamento
			m.camera_rig.yaw = atan2(open.x, open.y) + 0.3
			_focus_on(c, 26.0)
			clock.set_speed(1.0)
			_next()
		2:   # pastan
			if _wait(9000): return false
			var ids := _herd_ids()
			var states: Array = ids.map(func(id): return m.wildlife_run.state(id))
			_check("solos, pastan y pasean", not states.is_empty() and states.all(func(s): return s in ["pasta", "camina", "quieto"]), str(states))
			_check("se dibujan", m.wildlife_view.shown >= ids.size(), "%d" % m.wildlife_view.shown)
			var b: Dictionary = m.wildlife_view._bodies.get(ids[0], {})
			_check("con su modelo y sus animaciones", not b.is_empty() and b.anim != null, "" if b.is_empty() else str(b.modelo))
			var mid := Vector3.ZERO
			for id in ids: mid += m.wildlife.animals[id].pos
			_focus_on(mid / float(ids.size()), 20.0)
			_next()
		3:
			if _wait(2500): return false
			_shot("fauna_01_pastan.png")
			# Un aldeano a 21 m del primero, quieto mirando (fuera de lo que estaba haciendo)
			var ids := _herd_ids()
			lead = int(ids[0])
			var a: Dictionary = m.wildlife.animals[lead]
			var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
			who = adults[0]
			m.people_sim.interrupt(who)
			var dir := Vector3(1, 0, 0.3).normalized()
			who.position = a.pos + dir * 21.0
			who.plan = [load("res://src/people/plan.gd").wait(60.0, "mira los ciervos", a.pos)]
			who.step = 0
			_next()
		4:   # alerta
			if _wait(2500): return false
			_check("a 21 m, levanta la cabeza y lo mira", m.wildlife_run.state(lead) == "alerta", m.wildlife_run.state(lead))
			var a: Dictionary = m.wildlife.animals[lead]
			var mid: Vector3 = (a.pos + who.position) * 0.5
			var open := Vector2(t.spawn.x - a.pos.x, t.spawn.z - a.pos.z).normalized()   # la cámara del lado del campamento: el bosque no tapa
			m.camera_rig.yaw = atan2(open.x, open.y) + 0.4
			_focus_on(a.pos.lerp(who.position, 0.3), 20.0)
			_next()
		5:
			if _wait(1200): return false
			_shot("fauna_02_alerta.png")
			var a: Dictionary = m.wildlife.animals[lead]
			start_pos = a.pos
			who.position = a.pos + (who.position - a.pos).normalized() * 9.0   # da unos pasos más: a 9 m
			_next()
		6:   # huye
			if _wait(1300): return false
			_check("a 9 m, sale corriendo", m.wildlife_run.state(lead) == "huye", m.wildlife_run.state(lead))
			var ids := _herd_ids()
			var fleeing: Array = ids.filter(func(id): return m.wildlife_run.state(id) == "huye")
			_check("y la manada con él", fleeing.size() >= ids.size() - 1, "%d de %d" % [fleeing.size(), ids.size()])
			_focus_on(m.wildlife.animals[lead].pos, 22.0)
			_next()
		7:
			if _wait(700): return false
			_shot("fauna_03_huyen.png")
			_next()
		8:
			if _wait(6000): return false
			var a: Dictionary = m.wildlife.animals[lead]
			var away: float = Vector2(a.pos.x - who.position.x, a.pos.z - who.position.z).length()
			_check("corrió para el otro lado", away > 25.0, "a %.0f m de él" % away)
			_check("corriendo de verdad", max_speed > 3.5, "%.1f m/s" % max_speed)
			m.people_sim.interrupt(who)   # se va
			who.position = t.spawn
			clock.set_speed(5.0)
			_next()
		9:   # lejos, vuelve a pastar
			if _wait(20000): return false
			var ids := _herd_ids()
			var states: Array = ids.map(func(id): return m.wildlife_run.state(id))
			_check("pasado el susto, vuelve a pastar", not states.is_empty() and states.all(func(s): return s in ["pasta", "camina", "quieto"]), str(states))
			_check("nadie en el agua", wet == 0, "%d" % wet)
			_check("las patas en el suelo", floating == 0, "%d" % floating)
			clock.set_speed(1.0)
			print("SONDA_FAUNA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
