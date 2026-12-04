extends SceneTree
## Los bueyes, parte a, en el juego (paso 10·3; docs/referencias/fase10/logistica_1_bueyes.jpg, paneles 1
## y 2): al empezar, los dos del naufragio atados a la estaca al lado del campamento, con la soga, pastan
## y miran; se termina un corral (el aviso con el buey); caminan solos hasta él y viven adentro; de
## noche se echan; y se guarda.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_bueyes.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/bueyes/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var pen := -1
var crossed := 0        ## veces que un buey entró al corral por la cerca y no por la tranquera
var was_in := {}        ## buey → si estaba adentro del corral en el cuadro anterior
var started := false

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, from: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 24:
			var q: Vector3 = from + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "oxen_view" in m or m.oxen_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 10.0
			m.weather.force_now("despejado")
			var ox = m.oxen
			_check("se salvan dos bueyes del naufragio", ox.oxen.size() == 2, str(ox.oxen.map(func(x): return x.nombre)))
			_check("atados a la estaca", ox.oxen.all(func(x): return int(x.corral) == -1) and ox.stake != Vector3.INF)
			_check("al lado del campamento, afuera de las pilas", _flat(ox.stake, t.spawn) < 25.0 and not t.is_water(ox.stake.x, ox.stake.z), "%.1f m" % _flat(ox.stake, t.spawn))
			m.camera_rig.yaw = 0.7
			_focus_on(ox.stake, 9.0)
			_next()
		1:
			if _wait(2500): return false
			var view = m.oxen_view
			_check("se dibujan los dos", view._bodies.size() == 2)
			var anims: Array = []
			for id in view._bodies:
				var ap = view._bodies[id].anim
				anims.append(ap.current_animation if ap else "")
			_check("quietos: pastan o miran", anims.all(func(a): return a in ["pastar", "quieto"]), str(anims))
			_check("con la soga a la estaca", view._ropes.size() == 2 and view._ropes.values().all(func(r): return r.visible))
			_shot("bueyes_01_estaca.png")
			# Un corral terminado a unos metros
			var q := _spot("corral", t.spawn, 22, 70)
			_check("hay lugar para el corral", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "corral"
			pen = m.build_tool.place_at(q)
			var s = m.sites.get_site(pen)
			s.llego = m.sites.BUILDINGS["corral"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["corral"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(pen)
			var said := _said("se van a vivir")
			_check("el aviso: se van a vivir al corral", said == "Los bueyes Lucero y Barroso se van a vivir al corral.", said)
			_check("con el buey", m.notices.icon_for(said, "info").get_file() == "icon_ox_resource.png")
			clock.set_speed(3.0)
			_next()
		2:
			# Caminan solos hasta el corral (la cámara los sigue), cuando la malla ya tiene la cerca
			var o0 = m.oxen.oxen[0]
			_focus_on(o0.pos, 12.0)
			# Cada buey entra al corral (el rectángulo de la cerca) por la tranquera: el punto donde pasa de
			# afuera a adentro tiene que estar en el frente, dentro del hueco (el revisor: el camino pedido
			# antes de hornear la cerca la cruzaba)
			var sp = m.sites.get_site(pen)
			var info: Dictionary = m.sites.BUILDINGS["corral"]
			var Bi := Basis(Vector3.UP, float(sp.yaw)).inverse()
			for x in m.oxen.oxen:
				var loc: Vector3 = Bi * (x.pos - sp.pos)
				var inside_now: bool = absf(loc.x) < float(info.ancho) * 0.5 - 0.1 and absf(loc.z) < float(info.fondo) * 0.5 - 0.1
				if inside_now and not bool(was_in.get(x.id, true)):
					var by_gate: bool = absf(loc.x) < float(info.abierto) * 0.5 + 0.2 and loc.z > float(info.fondo) * 0.5 - 0.8
					print("  ENTRA %s por (%.1f, %.1f) del corral" % [x.nombre, loc.x, loc.z])
					if not by_gate: crossed += 1
				was_in[x.id] = inside_now
			var moving: bool = m.oxen.oxen.any(func(x): return m.oxen_run.walking(int(x.id)))
			if not started:
				if moving:
					started = true
					_check("caminan, con la cerca ya en la malla", m.nav.idle())
				elif not _wait(20000):
					_check("caminan", false)
					quit()
				return false
			if moving:
				if _wait(90000): return false
				_check("llegan al corral", false)
				quit()
				return false
			_check("entran por la tranquera, no por la cerca", crossed == 0 and was_in.size() == 2, "%d por la cerca" % crossed)
			var s = m.sites.get_site(pen)
			var inside: bool = m.oxen.oxen.all(func(x): return _flat(x.pos, s.pos) < 2.6)
			_check("llegan y quedan adentro del corral", inside, str(m.oxen.oxen.map(func(x): return "%.1f" % _flat(x.pos, s.pos))))
			_check("sin soga ni estaca", not m.oxen_view._stake.visible and m.oxen_view._ropes.values().all(func(r): return not r.visible))
			clock.set_speed(1.0)
			m.camera_rig.yaw = float(s.yaw) + 0.6
			_focus_on(s.pos, 13.0)
			_next()
		3:
			if _wait(2500): return false
			_shot("bueyes_02_corral.png")
			clock.hour = 21.0
			_next()
		4:
			if _wait(2500): return false
			var anims: Array = []
			for id in m.oxen_view._bodies:
				var ap = m.oxen_view._bodies[id].anim
				anims.append(ap.current_animation if ap else "")
			_check("de noche se echan", anims.all(func(a): return a == "echado"), str(anims))
			_shot("bueyes_03_noche.png")
			var back = load("res://src/work/oxen.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.oxen.save_state())))
			_check("se guarda", back.oxen.size() == 2 and back.oxen.all(func(x): return int(x.corral) == pen) and back.stake == m.oxen.stake)
			print("SONDA_BUEYES ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
