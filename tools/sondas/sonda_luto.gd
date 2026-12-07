extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El luto en el juego (paso 11.5·4d; docs/referencias/fase11/vida_7_cementerio.jpg, panel 5). Una
## familia en su choza; muere la madre: la pareja y el hijo quedan de luto (el ánimo baja, la carta lo
## dice, la cinta negra en la puerta y la burbuja con la gota). Sin cementerio, toda la aldea está más
## triste. Con el cementerio la entierran y el luto se acorta a 3 días; el viudo va a arrodillarse a la
## tumba. Pasado el luto, la casa vuelve a estar como siempre.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_luto.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/luto/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var cem := -1
var mom = null
var dad = null
var kid = null
var mom_id := -1
var baby = null
var kin_ids: Array = []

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
func _mourning():
	return load("res://src/people/mourning.gd")
func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
func _place(tipo: String, r0: int, r1: int, turn: float) -> int:
	m.build_tool.set_active(true, tipo)
	var placed := -1
	for ring in range(r0, r1, 3):
		for k in 16:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 16.0 + turn), 0, sin(k * TAU / 16.0 + turn)) * float(ring)
			if placed < 0 and m.build_tool.check(q) == "": placed = m.build_tool.place_at(q)
	m.build_tool.set_active(false)
	return placed
func _now() -> float:
	return float(clock.day) + clock.hour / 24.0

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "mourning_view" in m or m.mourning_view == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			hut = _place("choza", 14, 60, 0.4)
			_check("hay lugar para la choza", hut >= 0)
			_finish(hut)
			# Una familia: los dos primeros adultos y el primer chico, en la choza
			var adults: Array = m.people.all().filter(func(p): return p.age(_now()) >= 18.0)
			var kids: Array = m.people.all().filter(func(p): return p.age(_now()) < 18.0 and p.age(_now()) >= 2.0)
			mom = adults[0]
			dad = adults[1]
			kid = kids[0] if not kids.is_empty() else adults[2]
			mom.partner = dad.id
			dad.partner = mom.id
			kid.parents = [mom.id, dad.id]
			for p in [mom, dad, kid]: p.home = hut
			mom_id = mom.id
			# Y un bebé en la cuna (su luto también tiene que terminar: el revisor)
			baby = load("res://src/people/person.gd").new()
			baby.name = "Bebé de prueba"
			baby.born = _now() - 0.5
			baby.parents = [mom.id, dad.id]
			baby.home = hut
			baby = m.people.add(baby)
			kin_ids = _mourning().kin(mom, m.people.all())
			m.people_sim.die(mom, "una fiebre")
			_next()
		1:
			if _wait(2500): return false
			# La tristeza de la aldea se recalcula en cada paso de la simulación, pero la simulación espera a
			# que se rehaga la malla después de la choza nueva: con la máquina cargada eso pasa de los 2,5 s
			# (en el lote falló así). Se espera al estado, no un tiempo fijo, hasta 15 s
			if not m.people.all().all(func(p): return p.gloom) and _wait(15000): return false
			_check("el viudo, el hijo y el bebé quedan de luto", not dad.grief.is_empty() and not kid.grief.is_empty() and not baby.grief.is_empty() and int(dad.grief.id) == mom_id)
			var others: Array = m.people.all().filter(func(p): return not p.id in kin_ids and not p.grief.is_empty())
			_check("los demás no", others.is_empty(), str(others.map(func(p): return p.name)))
			var words: String = load("res://src/ui/villager_card.gd").mood_words(dad, 50.0, _now())
			_check("la carta lo dice", words.begins_with("de luto por " + String(mom.name)) and (words.contains("6 días más") or words.contains("5 días más")), words)
			_check("sin cementerio, toda la aldea más triste", dad.gloom and m.people.all().all(func(p): return p.gloom), str(m.people.all().filter(func(p): return not p.gloom).map(func(p): return p.name)))
			_check("la casa de luto: la cinta y la burbuja", m.mourning_view.house_of(hut) != null)
			var s = m.sites.get_site(hut)
			m.camera_rig.yaw = float(s.yaw) + 0.35
			_focus_on(s.pos + Basis(Vector3.UP, float(s.yaw)) * Vector3(0, 0, 2.0), 15.0)   # de lejos: el techo y la burbuja
			_next()
		2:
			if _wait(1500): return false
			_shot("luto_01_casa.png")
			# Ahora el cementerio: la entierran y el luto se acorta
			m.build_tool.set_active(true, "cementerio")
			m.build_tool.yaw = 0.0
			var sz: Vector2 = load("res://src/work/cemetery.gd").size_of(3, 1)
			for ring in range(14, 80, 3):
				for k in 20:
					if cem >= 0: break
					var a: Vector3 = t.spawn + Vector3(cos(k * TAU / 20.0 + 2.0), 0, sin(k * TAU / 20.0 + 2.0)) * float(ring)
					var tr: Dictionary = m.build_tool.trace_from(a, a + Vector3(sz.x, 0, sz.y), 0.0)
					if m.build_tool.check_trace(tr) == "":
						m.build_tool.trace = tr
						cem = m.build_tool.place_trace()
			m.build_tool.set_active(false)
			_check("hay lugar para el cementerio", cem >= 0)
			_finish(cem)
			clock.set_speed(3.0)
			_next()
		3:
			var rec: Dictionary = m.deaths.get_dead(mom_id)
			if int(rec.get("tumba", -1)) < 0:
				if _wait(150000): return false
				_check("la entierran", false)
				quit(1)
				return false
			_check("la entierran", true)
			_next()
		4:
			if _wait(1200): return false
			var rec: Dictionary = m.deaths.get_dead(mom_id)
			var until: float = _mourning().until(rec)
			_check("con tumba, el luto se acorta", until < float(rec.murio) + 6.0 - 0.01, "%.2f contra %.2f" % [until, float(rec.murio) + 6.0])
			_check("la aldea ya no está triste", not dad.gloom)
			# El viudo va a arrodillarse a la tumba: lo elige el Decider (hoy le tocó: la tirada del día, fijada)
			dad.visited_day = -1
			dad.visit_roll = Vector2i(int(clock.day), 1)
			m.people_sim.interrupt(dad)
			_next()
		5:
			var cur: Dictionary = dad.current_step()
			if dad.walking or not cur.get("duelo", false):
				_focus_on(dad.position, 7.0)
				if _wait(90000): return false
				_check("llega a la tumba", false)
				quit(1)
				return false
			var gs = m.sites.get_site(cem)
			m.camera_rig.yaw = float(gs.yaw) + 2.6
			_focus_on(dad.position, 4.5)
			_check("lo eligió solo y está arrodillado junto a la tumba", cur.get("duelo", false) and dad.visited_day == int(clock.day))
			_next()
		6:
			if _wait(1500): return false
			_shot("luto_02_tumba.png")
			# Pasa el luto
			clock.set_speed(1.0)
			clock.day = int(ceil(_mourning().until(m.deaths.get_dead(mom_id)))) + 1   # sin tocar el luto a mano: lo recalcula la gente sola
			_next()
		7:
			if _wait(2500): return false
			_check("pasado el luto, nadie de luto (tampoco el bebé en la cuna)", dad.grief.is_empty() and kid.grief.is_empty() and baby.grief.is_empty(), "%s %s %s" % [dad.grief.is_empty(), kid.grief.is_empty(), baby.grief.is_empty()])
			_check("y la casa vuelve a estar como siempre", m.mourning_view.house_of(hut) == null)
			_check("pero se acuerdan de ella (se guarda)", mom_id in dad.mourns)
			print("SONDA_LUTO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
