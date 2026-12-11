extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las metas por edificio en el juego (paso 10·1; panel 1, 5 y 6 de docs/referencias/fase10/logistica_4_interfaz.jpg):
## la choza de la recolectora con su recolectora; desde su panel se prende "Parar y volver solo" y se baja
## "Parar en" con el −; llena su pila hasta el tope: para, el aviso dice cuánto hay con el producto
## tachado, la barra lo muestra, su gente espera en su puesto con el porqué; cuando baja del mínimo,
## vuelve a trabajar. Y se guarda.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_metas.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/metas/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var site := -1
var pile := -1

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

func _spot(tipo: String) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(20, 90, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _worker() -> Object:
	for p in m.people.all():
		if int(p.job) == site: return p
	return null

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 9.0
			m.weather.force_now("despejado")
			var q := _spot("recolectora")
			_check("hay lugar para la choza de la recolectora", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "recolectora"
			site = m.build_tool.place_at(q)
			var s = m.sites.get_site(site)
			s.llego = m.sites.BUILDINGS["recolectora"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["recolectora"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(site)
			m.sites.set_cupo(site, 1)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == site and m.stocks.piles[i].tipo == "bayas": pile = i
			_check("tiene su pila de bayas", pile >= 0)
			m.site_card.select(site)
			_focus_on(q, 22.0)
			_next()
		1:
			if _wait(2500): return false
			var box = m.site_card._limit_box
			_check("el panel muestra la meta", box.visible)
			var auto: CheckButton = box.find_child("MetaAutomatica", true, false)
			_check("apagada de entrada, con lo sugerido", not auto.button_pressed and m.site_card._limit_top.text == "40" and m.site_card._limit_low.text == "20", "%s / %s" % [m.site_card._limit_top.text, m.site_card._limit_low.text])
			auto.button_pressed = true   # el clic en "Automático"
			var minus: Button = box.find_child("MetaPararenMenos", true, false)
			for k in 6: minus.pressed.emit()   # 40 → 10
			var low_minus: Button = box.find_child("MetaVolverbajoMenos", true, false)
			for k in 3: low_minus.pressed.emit()   # con el tope en 10, el mínimo quedó en 5 (el margen): −3 lo lleva al piso (1)
			(box.find_child("MetaVolverbajoMas", true, false) as Button).pressed.emit()   # y + lo deja en 5 (no más: el margen)
			var lim: Dictionary = load("res://src/work/limits.gd").of(m.sites.get_site(site))
			_check("los botones del panel la fijan", bool(lim.on) and int(lim.tope) == 10 and int(lim.minimo) == 5, str(lim))
			m.stocks.piles[pile].n = 12
			m.stocks.changed.emit(pile)
			_next()
		2:
			if _wait(2500): return false
			var s = m.sites.get_site(site)
			_check("el panel dice el tope nuevo", m.site_card._limit_top.text == "10", m.site_card._limit_top.text)
			# La barra (10-dic, el usuario: "esa línea se buguea, no se actualiza"): tiene el tope nuevo y su marca se corrió
			var bar = m.site_card._limit_bar
			var card_script = load("res://src/ui/site_card.gd")
			var frac: float = float(bar.top) / card_script.limit_span(float(bar.have), int(bar.top))
			var frac40: float = 40.0 / card_script.limit_span(float(bar.have), 40)
			_check("la barra tiene el tope nuevo y la marca se corrió", int(bar.top) == 10 and int(bar.low) == 5 and frac < frac40 - 0.05, "tope %d, mínimo %d, marca al %d %% (con 40, al %d %%)" % [int(bar.top), int(bar.low), roundi(frac * 100.0), roundi(frac40 * 100.0)])
			_check("la barra muestra lo que hay", is_equal_approx(float(bar.have), float(m.sites.product_total("bayas", m.stocks))), "%s contra %s" % [str(bar.have), str(m.sites.product_total("bayas", m.stocks))])
			_check("llegó al tope: para", bool(s.get("parado", false)))
			var texts: Array = m.notices.shown.map(func(e): return String(e.text))
			var said := ""
			for x in texts:
				if " paró: " in x: said = x
			_check("el aviso dice cuánto hay", said.begins_with("La choza de la recolectora paró: hay 12 puñados de bayas"), said)
			_check("con las bayas y el aro tachado encima", m.notices.icon_for(said, "info").get_file() == "icon_berries_resource.png" and m.notices.overlay_for(said).get_file() == "icon_limit_stop_resource.png")
			_check("el panel lo dice en rojo", "Parado: hay 12" in m.site_card._zone_text.text, m.site_card._zone_text.text)
			var w = _worker()
			_check("tiene su recolectora", w != null)
			_next()
		3:
			# Su gente espera en su puesto con el porqué (puede estar tomando agua: se la espera un rato)
			var w = _worker()
			var st: Dictionary = w.current_step() if w != null else {}
			var waiting: bool = w != null and "hay 12 puñados de bayas: para hasta que baje de 5" in String(st.get("que", ""))
			if not waiting and _wait(20000): return false
			_check("su gente espera en su puesto con el porqué", waiting, String(st.get("que", "")))
			_shot("metas_01_parado.png")
			m.stocks.piles[pile].n = 2
			m.stocks.changed.emit(pile)
			_next()
		4:
			if _wait(2500): return false
			var s = m.sites.get_site(site)
			_check("bajó del mínimo: vuelve", not bool(s.get("parado", false)))
			_check("el panel dice cuándo vuelve a parar", "Para al llegar a 10" in m.site_card._zone_text.text, m.site_card._zone_text.text)
			_shot("metas_02_trabaja.png")
			var back = load("res://src/work/sites.gd").new()
			back.load_state(JSON.parse_string(JSON.stringify(m.sites.save_state())))
			var lim: Dictionary = load("res://src/work/limits.gd").of(back.get_site(site))
			_check("se guarda", bool(lim.on) and int(lim.tope) == 10, str(lim))
			print("SONDA_METAS ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
