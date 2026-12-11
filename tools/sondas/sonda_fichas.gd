extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las fichas de los edificios con gente (pedido del usuario, 10-dic: "captura de cada edificio que produzca, al darle
## click su card informativa, donde están para asignar o quitar aldeanos"). Pone terminado cada edificio que tiene
## puestos, en el orden del menú de construir, donde lo pondría un jugador (si la regla de dónde va no deja ninguno
## cerca, donde entra una recolectora: la ficha es lo que se mira). Llega gente en bote para todos los puestos, se les
## da trabajo, y uno por uno se lo selecciona y se saca la foto (fichas/ficha_NN_<tipo>.png). Al final arma hojas de
## contacto con la ficha recortada de cada uno (fichas/hoja_N.png).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_fichas.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/fichas/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var order: Array = []      ## los tipos, en el orden del menú
var ids: Array = []        ## [tipo, id, "regla" | "a mano"]
var k := 0
var crops: Array = []      ## [tipo, Image] de cada ficha
const PER_ROW := 6
const ROWS := 2

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> Image:
	RenderingServer.force_draw(true, 0.0)
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(OUT + n)
	print("FOTO ", OUT + n)
	return img
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 4):
		for a in 32:
			var q: Vector3 = center + Vector3(cos(a * TAU / 32.0), 0, sin(a * TAU / 32.0)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _process(_d: float) -> bool:
	if Reloj.ms() > 900000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 3
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.sites.unlock_all = true   # todo desbloqueado: la ficha es lo que se mira, no el ayuntamiento
			var cats: Array = load("res://src/ui/build_menu.gd").get_script_constant_map()["CATEGORIES"]
			for c in cats:
				for tipo in c[2]:
					if m.sites.BUILDINGS.has(tipo) and int(m.sites.BUILDINGS[tipo].get("puestos", 0)) > 0 and not order.has(tipo): order.append(tipo)
			for tipo in m.sites.BUILDINGS:
				if int(m.sites.BUILDINGS[tipo].get("puestos", 0)) > 0 and not order.has(tipo): order.append(tipo)
			print("EDIFICIOS CON PUESTOS (%d): %s" % [order.size(), ", ".join(order)])
			var seats := 0
			for tipo in order:
				var how := "regla"
				var q := _spot(tipo, t.spawn, 18, 220)
				var id := -1
				if q != Vector3.INF:
					m.build_tool.tipo = tipo
					id = m.build_tool.place_at(q)
				if id < 0:   # la regla de dónde va no dejó (la veta, la costa): donde entra una recolectora
					how = "a mano"
					q = _spot("recolectora", t.spawn, 18, 220)
					if q != Vector3.INF: id = m.sites.place(tipo, q)
				if id < 0:
					_check("hay lugar para %s" % tipo, false)
					continue
				var s = m.sites.get_site(id)
				s.llego = m.sites.BUILDINGS[tipo].pide.duplicate()
				s.trabajo = float(m.sites.BUILDINGS[tipo].trabajo)
				s.estado = "lista"
				s["auto"] = false
				m.sites.changed.emit(id)
				var n := int(m.sites.BUILDINGS[tipo].puestos)
				m.sites.set_cupo(id, n)
				seats += n
				ids.append([tipo, id, how])
			# Gente para todos los puestos (llega en bote, de a dos)
			var adults: int = m.people.all().filter(func(p): return p.stage(float(clock.day)) in ["adulto", "anciano"]).size()
			var got := 0
			var j := 0
			while adults + got < seats + 2:
				got += m.people.add_arrivals(2, 4100 + 7 * j, t.spawn, 6.0, t, float(clock.day)).size()
				j += 1
			print("PUESTOS %d · LLEGAN %d" % [seats, got])
			for kind in ["galleta", "queso", "pescado"]: m.stocks.deposit(kind, 10 * m.people.count())
			m.people_sim.jobs_dirty = true
			clock.running = true
			clock.set_speed(1.0)
			_next()
		1:
			if _wait(3000): return false   # que se repartan los puestos
			clock.set_speed(0.0)
			_next()
		2:
			if k >= ids.size():
				_next()
				return false
			var e: Array = ids[k]
			var s = m.sites.get_site(int(e[1]))
			if not has_meta("elegido"):
				set_meta("elegido", true)
				if k == 0: m.site_card.close()   # la primera: que se abra desde cerrada, para ver la animación
				m.site_card.select(int(e[1]))
				if k == 0: set_meta("alfa0", float(m.site_card._panel.modulate.a))
				_focus_on(s.pos, 16.0)
				t0 = Reloj.ms()
				return false
			if _wait(1400): return false
			if k == 0:   # la animación de abrir (10-dic, el usuario): arranca transparente y achicada, termina entera
				var pn: Control = m.site_card._panel
				_check("al abrirse arranca transparente y termina entera", float(get_meta("alfa0")) < 0.5 and is_equal_approx(pn.modulate.a, 1.0) and pn.scale.is_equal_approx(Vector2.ONE), "alfa al abrir %.2f, ahora %.2f, escala %s" % [float(get_meta("alfa0")), pn.modulate.a, str(pn.scale)])
			var img := _shot("ficha_%02d_%s.png" % [k + 1, String(e[0])])
			var panel: Control = m.site_card._panel
			var r: Rect2 = panel.get_global_rect() if panel and panel.visible else Rect2()
			var workers := 0
			for p in m.people.all(): if int(p.job) == int(e[1]): workers += 1
			_check("ficha de %s (%s)" % [String(e[0]), String(e[2])], r.size.x > 50.0, "%d de %d puestos con gente" % [workers, int(m.sites.BUILDINGS[String(e[0])].puestos)])
			if r.size.x > 50.0:
				var sc := float(img.get_width()) / float(root.get_viewport().get_visible_rect().size.x)
				var ri := Rect2i(Vector2i(r.position * sc), Vector2i(r.size * sc)).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
				crops.append([String(e[0]), img.get_region(ri)])
			remove_meta("elegido")
			k += 1
		3:
			if not has_meta("cerrada"):   # la animación de cerrar: se esfuma y recién ahí se esconde
				set_meta("cerrada", true)
				m.site_card.close()
				set_meta("vis0", m.site_card._panel.visible)
				t0 = Reloj.ms()
				return false
			if _wait(600): return false
			_check("al cerrarse se esfuma y se esconde", bool(get_meta("vis0")) and not m.site_card._panel.visible and m.site_card.selected == -1 and is_equal_approx(m.site_card._panel.modulate.a, 1.0), "visible al cerrar %s, ahora %s" % [str(get_meta("vis0")), str(m.site_card._panel.visible)])
			# Las hojas de contacto: PER_ROW × ROWS fichas por hoja, alineadas arriba
			var per := PER_ROW * ROWS
			var sheet_n := 0
			var i := 0
			while i < crops.size():
				var part := crops.slice(i, i + per)
				var cw := 0
				var ch := 0
				for c in part:
					cw = maxi(cw, (c[1] as Image).get_width())
					ch = maxi(ch, (c[1] as Image).get_height())
				var pad := 12
				var cols := mini(PER_ROW, part.size())
				var rows := int(ceil(float(part.size()) / float(PER_ROW)))
				var sheet := Image.create(cols * (cw + pad) + pad, rows * (ch + pad) + pad, false, Image.FORMAT_RGBA8)
				sheet.fill(Color(0.16, 0.13, 0.10))
				for n in part.size():
					var im: Image = part[n][1]
					im.convert(Image.FORMAT_RGBA8)
					sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(pad + (n % PER_ROW) * (cw + pad), pad + (n / PER_ROW) * (ch + pad)))
				sheet_n += 1
				sheet.save_png(OUT + "hoja_%d.png" % sheet_n)
				print("HOJA ", OUT + "hoja_%d.png" % sheet_n, " · ", ", ".join(part.map(func(c): return c[0])))
				i += per
			print("FICHAS: %d edificios, %d hojas · %s" % [crops.size(), sheet_n, "todo bien" if fails == 0 else "%d fallas" % fails])
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
