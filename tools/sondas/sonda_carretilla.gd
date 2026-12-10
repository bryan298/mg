extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La carretilla en el juego (paso 10·2; docs/referencias/fase10/logistica_2_carretilla.jpg y el panel 3
## de logistica_4_interfaz.jpg): se termina un depósito al lado del campamento, con sus dos carretillas
## estacionadas contra la cerca y su aviso; se marca una choza; un peón va a buscar una, la carga con
## cuatro troncos, la empuja (los brazos a las manijas) y los descarga de una vez en la obra; el panel
## del depósito dice "En uso" y "Estacionada"; la devuelve a su lugar. Y lo que empuja se guarda.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_carretilla.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/carretilla/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var depot := -1
var hut := -1
var who = null
var shots := {}
var before := 0
var hauled0 := 0
var logs0 := 0

## Los troncos: en las pilas, en la choza y en la mano (ni se pierden ni se crean).
func _logs() -> int:
	var n: int = m.stocks.amount("madera") + int(m.sites.get_site(hut).llego.get("madera", 0))
	for p in m.people.all():
		if p.carry == "madera": n += int(p.carry_n)
	return n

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

func _pusher():
	for p in m.people.all():
		if int(p.barrow) == depot: return p
	return null

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "barrows_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			# Un depósito terminado al lado del campamento, con troncos
			var q := _spot("deposito", t.spawn, 14, 40)
			_check("hay lugar para el depósito", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "deposito"
			depot = m.build_tool.place_at(q)
			var s = m.sites.get_site(depot)
			s.llego = m.sites.BUILDINGS["deposito"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["deposito"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(depot)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == depot and m.stocks.piles[i].tipo == "madera": m.stocks.piles[i].n = 12
			var said := _said("con dos carretillas")
			_check("el aviso: el depósito viene con dos carretillas", said == "Se terminó el depósito, con dos carretillas.", said)
			_check("con el ícono de la carretilla", m.notices.icon_for(said, "info").get_file() == "icon_barrow_resource.png")
			# Una choza en obra, a unos metros (pide 6 troncos)
			var qh := _spot("choza", q, 18, 60)
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(qh)
			logs0 = _logs()
			m.site_card.select(depot)
			m.camera_rig.yaw = 0.6
			_focus_on(q, 16.0)
			clock.set_speed(2.0)
			_next()
		1:
			if _wait(2000): return false
			_check("dos estacionadas contra la cerca", m.barrows_view.parked_count(depot) == 2, "%d" % m.barrows_view.parked_count(depot))
			_shot("carretilla_01_estacionadas.png")
			_next()
		2:
			# Alguien va a buscar una
			var p = null
			for x in m.people.all():
				if "carretilla" in String(x.current_step().get("que", "")) and x.plan.size() == 8: p = x
			if p == null:
				if _wait(60000): return false
				_check("un peón va a buscar la carretilla", false)
				quit()
				return false
			who = p
			_check("un peón va a buscar la carretilla", true, "%s: %s" % [p.name, String(p.current_step().get("que", ""))])
			_next()
		3:
			# La saca y va a cargar
			if int(who.barrow) != depot:
				if _wait(60000): return false
				_check("la saca", false, String(who.current_step().get("que", "")))
				quit()
				return false
			_check("la saca: queda una estacionada", m.barrows_view.parked_count(depot) == 1)
			m.site_card.select(depot)
			_next()
		4:
			if _wait(600): return false
			var words: Array = []
			for f in m.site_card._barrow_row.get_children():
				for l in f.find_children("*", "Label", true, false): words.append(String(l.text))
			var held: int = m.sites.barrows.held(depot)   # puede haber otro peón con la otra
			_check("el panel dice cuáles están en uso", words.count("En uso") == held and words.count("Estacionada") == 2 - held and held >= 1, "%s · %d en uso" % [str(words), held])
			_shot("carretilla_02_panel.png")
			m.site_card.close()
			before = int(m.sites.get_site(hut).llego.get("madera", 0))
			hauled0 = int(m.people_sim.stats.hauled)
			_next()
		5:
			# Cargada, empujándola hacia la obra (la cámara la sigue)
			if who.carry != "madera" or not who.walking:
				if _wait(60000): return false
				_check("la carga y la empuja", false, "%s · %s" % [who.carry, String(who.current_step().get("que", ""))])
				quit()
				return false
			_check("carga cuatro troncos", int(who.carry_n) == 4, "%d" % who.carry_n)
			m.camera_rig.yaw = atan2(who.heading.x, who.heading.z) + PI * 0.75
			_focus_on(who.position, 15.0)
			_next()
		6:
			if _wait(1500): return false
			m.camera_rig.yaw = atan2(who.heading.x, who.heading.z) + PI * 0.75   # de adelante, en diagonal y de arriba
			_focus_on(who.position, 15.0)
			var body: Dictionary = m.people_view._near.get(who.id, {})
			var bn = body.get("barrow")
			var push = body.get("push")
			_check("se dibuja la carretilla con troncos", bn != null and bn.visible and (bn.find_child("Carga_madera", true, false) as Node3D).visible)
			var ap = body.get("anim")   # con la animación de Gemini (empujar_carretilla) las manos van solas; si no, los brazos por código
			_check("con los brazos a las manijas", (push != null and push.active) or (ap != null and String(ap.current_animation) == "empujar_carretilla"), str(ap.current_animation if ap else ""))
			var hd = body.get("mano")
			var sh = body.get("hombro")
			_check("y nada en la mano ni al hombro", (hd == null or not hd.visible) and (sh == null or not sh.visible))
			_next()
		7:
			if _wait(400): return false
			_shot("carretilla_03_empuja.png")
			m.camera_rig.yaw = atan2(who.heading.x, who.heading.z) - PI * 0.5
			_focus_on(who.position, 5.0)
			_next()
		8:
			if _wait(700): return false
			_shot("carretilla_04_de_costado.png")
			_next()
		9:
			# Los seis troncos de la choza llegan en dos viajes (4 y 2) en vez de seis a mano
			var now := int(m.sites.get_site(hut).llego.get("madera", 0))
			if now < 6:
				if _wait(120000): return false
				_check("le llegan los seis troncos", false, "%d · %s" % [now, String(who.current_step().get("que", ""))])
				quit()
				return false
			var trips: int = int(m.people_sim.stats.hauled) - hauled0
			_check("los seis troncos en dos viajes, no seis", trips == 2, "%d viajes" % trips)
			_check("ni se pierde ni se crea un tronco", _logs() == logs0, "%d → %d" % [logs0, _logs()])
			_focus_on(m.sites.get_site(hut).pos, 12.0)
			# Lo que empuja se guarda y vuelve a anotarse al cargar
			var person_gd = load("res://src/people/person.gd")
			var q = person_gd.new()
			q.load_state(JSON.parse_string(JSON.stringify(who.save_state())))
			_check("la carretilla en la mano se guarda", int(q.barrow) == int(who.barrow), "%d" % q.barrow)
			_next()
		10:
			# Las devuelven a su lugar: las dos estacionadas otra vez
			if m.sites.barrows.held(depot) > 0 or m.barrows_view.parked_count(depot) < 2:
				if _wait(90000): return false
				_check("las devuelven", false, "%d en la mano · %s" % [m.sites.barrows.held(depot), String(who.current_step().get("que", ""))])
				quit()
				return false
			_check("las devuelven a su lugar: las dos estacionadas", true)
			m.camera_rig.yaw = 0.6
			_focus_on(m.sites.get_site(depot).pos, 14.0)
			_next()
		11:
			if _wait(1500): return false
			_shot("carretilla_05_devueltas.png")
			clock.set_speed(1.0)
			print("SONDA_CARRETILLA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
