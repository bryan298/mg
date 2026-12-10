extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Demoler una obra terminada (8-dic, pedido del usuario; docs/ALDEANOS.md 5.52; referencia
## docs/referencias/demoler/demoler_1.jpg). Una choza con gente adentro y un almacén con leña y tablones: se marca la
## choza desde su ficha (el botón de la maza y la barreta, la confirmación con lo que vuelve y a quién le toca, ✓) y
## el almacén también. Mira el medallón, que los peones las desarmen, que la gente se mude, que lo de sus pilas y lo
## que costaron vuelva a otras pilas sin perder nada, que las pilas del almacén queden cerradas y que su lugar salga
## de la malla. Con fotos de la confirmación, la marcada, a medio desarmar y el lugar vacío.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: tools/sondas/sondas_fijo.sh demoler
var OUT: String = _fotos() + "/salmar_sondas/reinicio/demoler/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var store := -1
var hut_at := Vector3.ZERO
var hut_box := Vector3.ZERO
var store_piles: Array = []
var wood0 := 0
var fire0 := 0.0
var planks0 := 0
var shot_half := false
var half_t := -1

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, from: int, to: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _place_done(tipo: String, at: Vector3) -> int:
	m.build_tool.tipo = tipo
	var id := int(m.build_tool.place_at(at))
	if id < 0: return id
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

func _hands(kind: String) -> int:
	var n := 0
	for p in m.people.all():
		if p.carry == kind: n += int(p.carry_n)
	return n

## Lo que hay de `kind` contando todo (pilas, manos, obras, gastado) menos lo hecho: no cambia si nada se pierde.
func _wood() -> int:
	return int(m.stocks.amount("madera")) + _hands("madera") + int(m.sites.delivered("madera")) + int(m.stocks.used.get("madera", 0)) - int(m.stocks.produced.get("madera", 0))
func _planks() -> int:
	return int(m.stocks.amount("tablones")) + _hands("tablones") + int(m.sites.delivered("tablones")) + int(m.stocks.used.get("tablones", 0)) + int(m.stocks.spoiled_items.get("tablones", 0)) - int(m.stocks.produced.get("tablones", 0))
func _fire() -> float:
	var homes := 0.0
	for sd in m.sites.sites: homes += float(sd.get("lena", 0.0)) + (float(sd.get("carga", 0)) if String(sd.tipo) == "carbonera" else 0.0)
	return float(m.stocks.amount("leña") + _hands("leña")) + homes + m.sites.burned + float(m.stocks.used.get("leña", 0)) + float(m.sites.delivered("leña")) - float(m.stocks.produced.get("leña", 0))

func _process(_d: float) -> bool:
	if Reloj.ms() > 360000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 8   # verano: de día y sin frío
			clock.hour = 7.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(7.0)
			var hq := _spot("choza", 12, 40)
			if hq != Vector3.INF: hut = _place_done("choza", hq)
			var sq := _spot("almacen", 18, 60)   # después de poner la choza: si no, podía tocar su lugar
			if sq != Vector3.INF: store = _place_done("almacen", sq)
			_check("hay lugar para la choza y el almacén", hut >= 0 and store >= 0)
			if hut < 0 or store < 0:
				quit()
				return false
			m.sites.get_site(store)["auto"] = false
			m.sites.set_cupo(store, 0)   # sin almaceneros: lo guardado no se mueve solo
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == store: store_piles.append(i)
			for i in store_piles:
				if m.stocks.piles[i].tipo == "leña": m.stocks.deposit_at(i, "leña", 10)
				if m.stocks.piles[i].tipo == "tablones": m.stocks.deposit_at(i, "tablones", 5)
			hut_at = m.sites.get_site(hut).pos
			hut_box = m.sites.fence_obstacles(m.sites.get_site(hut))[0][0]
			m.people_sim.homes_dirty = true
			m.camera_rig.yaw = 0.5
			_focus_on(hut_at, 20.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:   # que se muden a la choza
			var living: int = m.people.all().filter(func(p): return int(p.home) == hut).size()
			if living == 0 and _wait(60000): return false
			_check("viven en la choza antes de demolerla", living > 0, "%d" % living)
			wood0 = _wood()
			fire0 = _fire()
			planks0 = _planks()
			clock.set_speed(0.0)
			m.site_card.select(hut)
			_next()
		2:   # la ficha: el botón y la confirmación
			if _wait(800): return false
			_check("la ficha de la casa terminada tiene el botón de demoler", m.site_card._demolish.visible and not m.site_card._demolish.disabled)
			m.site_card._demolish.pressed.emit()
			_next()
		3:
			if _wait(800): return false
			var txt: String = m.site_card._demolish_text.text
			_check("la confirmación dice lo que vuelve y a quién le toca", m.site_card._demolish_box.visible and txt.contains("Vuelve a las pilas") and txt.contains("se mud"), txt.replace("\n", " | "))
			_shot("demoler_01_confirmar.png")
			m.site_card._demolish_box.find_child("DemolerSi", true, false).pressed.emit()
			_check("marcada desde la ficha", m.sites.demolishing(m.sites.get_site(hut)))
			m.site_card.select(store)
			_next()
		4:   # el almacén tiene la única pila de tablones: no se puede, y la ficha dice por qué
			if _wait(800): return false
			_check("con la única pila de tablones, no se puede demoler y dice por qué", m.site_card._demolish.disabled and m.site_card._demolish.tooltip_text.contains("tablones"), m.site_card._demolish.tooltip_text)
			_shot("demoler_01b_no_se_puede.png")
			var mq := _spot("aserradero", 30, 80)
			if mq != Vector3.INF: _place_done("aserradero", mq)   # con su pila de tablones
			var lq := _spot("lenera", 30, 90)
			if lq != Vector3.INF: _place_done("lenera", lq)   # y la de leña
			_next()
		5:
			if _wait(800): return false
			_check("con otra pila de tablones y de leña, ya se puede", not m.site_card._demolish.disabled, m.site_card._demolish.tooltip_text)
			wood0 = _wood()   # las cuentas, con el aserradero y la leñera ya puestos (lo que costaron cuenta entregado)
			fire0 = _fire()
			planks0 = _planks()
			_check("el almacén se marca", m.sites.mark_demolish(store))
			m.site_card.select(hut)
			clock.set_speed(5.0)
			_next()
		6:
			if _wait(1500): return false
			_check("el medallón de demoler sobre las dos", m.sites_view.tear_shown.has(hut) and m.sites_view.tear_shown.has(store), str(m.sites_view.tear_shown))
			_focus_on(hut_at, 21.0)
			_shot("demoler_02_marcada.png")
			_next()
		7:   # la desarman; la foto a mitad
			var h = m.sites.get_site(hut)
			if not h.is_empty() and half_t < 0 and float(h.get("demoler", 0.0)) >= 0.45 * m.sites.demolish_work(h):
				half_t = Reloj.ms()
				clock.set_speed(0.0)
				m.site_card._refresh()   # la ficha se refresca cada cuarto de segundo: que la barra diga lo de ahora
				return false
			if half_t >= 0 and not shot_half:
				if Reloj.ms() - half_t < 400: return false   # la barra se vuelve a dibujar en el cuadro siguiente
				shot_half = true
				_shot("demoler_03_desarmando.png")
				_check("la ficha dice que se desarma, con su barra", m.site_card._state.text.begins_with("Desarmándose") and m.site_card._bar.visible and m.site_card._bar.value > 40.0, "%s · %.0f %%" % [m.site_card._state.text, m.site_card._bar.value])
				clock.set_speed(5.0)
			var gone: bool = m.sites.get_site(hut).is_empty() and m.sites.get_site(store).is_empty()
			if not gone and _wait(240000): return false
			_check("los peones desarmaron las dos", gone)
			_check("se vio a mitad de camino", shot_half)
			clock.set_speed(1.0)   # andando: el dibujo de los medallones se rehace con el tiempo del juego
			_next()
		8:
			if _wait(1500): return false
			_check("nadie vive ni trabaja en lo demolido", m.people.all().all(func(p): return int(p.home) != hut and int(p.job) != store))
			_check("las pilas del almacén quedaron cerradas y vacías", store_piles.all(func(i): return bool(m.stocks.piles[i].get("cerrada", false)) and int(m.stocks.piles[i].n) == 0))
			_check("los troncos cuadran: lo que costó volvió", _wood() == wood0, "%d contra %d" % [_wood(), wood0])
			_check("los tablones cuadran (los del almacén y lo que costó)", _planks() == planks0, "%d contra %d" % [_planks(), planks0])
			_check("la leña cuadra (la del almacén volvió a otra pila)", absf(_fire() - fire0) < 0.01, "%.2f contra %.2f" % [_fire(), fire0])
			_check("su lugar salió de la malla", not m.nav.has_obstacle_at(hut_box))
			_check("sin medallones colgados", m.sites_view.tear_shown.is_empty())
			_focus_on(hut_at, 16.0)
			_next()
		9:
			if _wait(1500): return false
			_shot("demoler_04_despues.png")
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
