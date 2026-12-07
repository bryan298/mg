extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las parejas y los hijos en el juego (paso 11.5·3; docs/referencias/fase11/vida_6_familias.jpg, paneles
## 1 a 3): con tres chozas terminadas sobran camas; a las 8 se juntan dos náufragos (aviso con el corazón)
## y viven juntos; la carta lo dice; una mañana nace un bebé (aviso con el bebé); la cuna aparece a la
## puerta de su casa con él adentro y no se lo ve caminar; la madre lo dice en su carta; se guarda; y a
## los 2 años camina y la cuna se va.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_familias.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/familias/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var huts: Array = []
var w = null
var man = null
var baby = null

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, taken: Array) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(16, 90, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			var far := true
			for o in taken:
				if _flat(o, q) < 9.0: far = false
			if far and m.build_tool.check(q) == "": return q
	return Vector3.INF

func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "families_run" in m or m.families_run == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			m.weather.force_now("despejado")
			var taken: Array = []
			for i in 3:
				var q := _spot("choza", taken)
				if q == Vector3.INF: break
				taken.append(q)
				m.build_tool.tipo = "choza"
				var id: int = m.build_tool.place_at(q)
				var s = m.sites.get_site(id)
				s.llego = m.sites.BUILDINGS["choza"].pide.duplicate()
				s.trabajo = float(m.sites.BUILDINGS["choza"].trabajo)
				s.estado = "lista"
				m.sites.changed.emit(id)
				huts.append(id)
			_check("tres chozas terminadas: sobran camas", huts.size() == 3)
			m.people_sim.rehouse()
			clock.hour = 7.9
			_next()
		1:
			# A las 8: se juntan dos (la señal de verdad)
			if clock.hour < 8.05: return false
			var said := _said("se juntaron")
			for p in m.people.all():
				if p.partner >= 0 and p.sex == "f": w = p
			_check("se juntan dos, con su aviso", w != null and said.ends_with("."), said)
			if w == null:
				quit()
				return false
			man = m.people.get_person(w.partner)
			_check("con el corazón", m.notices.icon_for(said, "info").get_file() == "icon_couple_resource.png")
			_check("pareja de los dos, con un número de familia", man.partner == w.id and w.family >= 0 and w.family == man.family)
			_check("y viven en la misma choza", w.home >= 0 and w.home == man.home and w.home in huts, "%d / %d" % [w.home, man.home])
			_check("ninguno es chico ni anciano", w.age(float(clock.day)) >= 18.0 and man.age(float(clock.day)) >= 18.0 and w.age(float(clock.day)) <= 50.0 and man.age(float(clock.day)) <= 50.0)
			m.villager_card.select(w.id)
			_next()
		2:
			if _wait(800): return false
			var txt: String = m.villager_card._family.text
			_check("la carta dice su pareja", txt.begins_with("Pareja de " + man.name.get_slice(" ", 0)), txt)
			_focus_on(w.position, 10.0)
			_next()
		3:
			if _wait(1500): return false
			_shot("familias_01_pareja.png")
			m.villager_card.close()
			# Las mañanas siguientes: nace un hijo (una chance por día; la tirada sale de la semilla y del día)
			var fr = m.families_run
			for k in 40:
				clock.day += 1
				fr.morning(float(clock.day) + 8.0 / 24.0, fr.day_rng(root.get_node("/root/Game").seed, clock.day))
				for p in m.people.all():
					if w.id in p.parents: baby = p
				if baby != null: break
			_check("una mañana nace un hijo", baby != null, "el día %d" % clock.day)
			if baby == null:
				quit()
				return false
			var said := _said("Nació ")
			_check("con su aviso", said.begins_with("Nació %s, %s de %s y %s." % [baby.name, "hija" if baby.sex == "f" else "hijo", w.name.get_slice(" ", 0), man.name.get_slice(" ", 0)]), said)
			_check("con el bebé", m.notices.icon_for(said, "info").get_file() == "icon_baby_resource.png")
			_check("en la casa de sus padres", baby.home == w.home and baby.family == w.family)
			clock.hour = 10.0
			var h = m.sites.get_site(w.home)
			m.camera_rig.yaw = float(h.yaw) + 0.5   # de frente a la puerta, un poco de costado
			_focus_on(m.sites.door_of(h), 11.0)
			_next()
		4:
			if _wait(2500): return false
			var vs = m.people_view._state.get(baby.id)
			_check("está en la cuna: no se lo ve (tampoco en el dibujo)", baby.in_cradle and baby.hidden() and (vs == null or vs.hidden), "estado del dibujo: %s" % ("ninguno" if vs == null else str(vs.hidden)))
			_check("la cuna está a la puerta", m.cradles_view.count() == 1)
			_check("y no camina", not baby.walking and _flat(baby.position, m.sites.door_of(m.sites.get_site(w.home))) < 1.0)
			_shot("familias_02_cuna.png")
			m.villager_card.select(w.id)
			_next()
		5:
			if _wait(800): return false
			var txt: String = m.villager_card._family.text
			_check("la madre lo dice en su carta", "hijos: %s (en la cuna)" % baby.name.get_slice(" ", 0) in txt, txt)
			_shot("familias_03_carta.png")
			m.villager_card.close()
			# Se guarda: las parejas, los padres y la familia
			var pg = load("res://src/people/people.gd").new()
			pg.load_state(JSON.parse_string(JSON.stringify(m.people.save_state())))
			var bq = pg.get_person(baby.id)
			var wq = pg.get_person(w.id)
			_check("se guarda", bq != null and wq != null and bq.parents == [w.id, man.id] and wq.partner == man.id and bq.family == w.family)
			# A los 2 años camina y la cuna se va
			baby.born -= 2.5 / 5.0 * 28.0
			_next()
		6:
			if _wait(2500): return false
			var vs2 = m.people_view._state.get(baby.id)
			_check("a los 2 años sale de la cuna (y se dibuja)", not baby.in_cradle and not baby.hidden() and vs2 != null and not vs2.hidden)
			_check("y la cuna se va", m.cradles_view.count() == 0)
			print("SONDA_FAMILIAS ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
