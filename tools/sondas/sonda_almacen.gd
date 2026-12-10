extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El almacén con su gente (docs/ALDEANOS.md 5.35, pedido del usuario; como el Storehouse de Manor Lords): un almacén
## junto al campamento con sus dos almaceneros, una leñera lejos con leña partida y un aserradero con tablones. Mira
## que los almaceneros los traigan (con la carretilla), que la pila de la leñera baje y la del almacén suba, que la
## leña más cerca de una choza de al lado sea la del almacén, la ficha con lo guardado (como la referencia de la
## interfaz) y la nota en la ficha del aserradero. Con fotos del galpón, la carretilla y las dos fichas.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_almacen.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/almacen/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var store := -1
var yard := -1
var mill := -1
var hut := -1
var yard0 := 0
var wood0 := 0.0   # toda la leña al empezar (pilas, manos, casas, quemada y gastada, menos la partida): nada se pierde
var barrow_seen := false
var shot_barrow := false
var depot := -1   # la tanda de almacenes: el depósito con su gente
var lodge := -1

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

## Un lugar libre para `tipo` a entre `from` y `to` m del campamento.
func _spot(tipo: String, from: int, to: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Un lugar para `tipo` a más de `away` m de los lugares `of` (la tanda de almacenes: el leñador lejos del aserradero y
## la leñera, que usan troncos: si no, sus troncos son "insumo" y el depósito no se los lleva).
func _spot_away(tipo: String, from: int, to: int, of: Array, away: float) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			if of.any(func(o): return Vector2(o.x - q.x, o.z - q.z).length() < away): continue
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _place_done(tipo: String, at: Vector3) -> int:
	m.build_tool.tipo = tipo
	var id := int(m.build_tool.place_at(at))
	if id < 0: return id
	var s = m.sites.get_site(id)
	var info: Dictionary = m.sites.BUILDINGS[s.tipo]
	s.llego = info.pide.duplicate()
	s.trabajo = float(info.trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

func _pile(id: int, kind: String) -> int:
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == id and m.stocks.piles[i].tipo == kind: return i
	return -1

func _stored() -> int:
	var n := 0
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == store: n += int(m.stocks.piles[i].n)
	return n

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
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
			var sq := _spot("almacen", 16, 50)
			_check("hay lugar para el almacén junto al campamento", sq != Vector3.INF)
			if sq == Vector3.INF:
				quit()
				return false
			store = _place_done("almacen", sq)
			var yq := _spot("lenera", 70, 130)
			var mq := _spot("aserradero", 40, 70)
			_check("hay lugar para la leñera lejos y el aserradero", yq != Vector3.INF and mq != Vector3.INF)
			if yq == Vector3.INF or mq == Vector3.INF:
				quit()
				return false
			yard = _place_done("lenera", yq)
			mill = _place_done("aserradero", mq)
			for id in [yard, mill]:
				m.sites.get_site(id)["auto"] = false
				m.sites.get_site(id)["cupo"] = 0   # sin gente: que no produzcan ni usen
			m.sites.get_site(store)["auto"] = false
			m.sites.set_cupo(store, 2)
			var lp := _pile(yard, "leña")
			var tp := _pile(mill, "tablones")
			_check("el almacén tiene una pila por cosa", m.sites.BUILDINGS.almacen.almacena.all(func(k): return _pile(store, k) >= 0))
			m.stocks.deposit_at(lp, "leña", 40)
			m.stocks.deposit_at(tp, "tablones", 20)
			yard0 = int(m.stocks.piles[lp].n)
			var hq := _spot("choza", 8, 30)
			if hq != Vector3.INF: hut = _place_done("choza", hq)
			wood0 = _wood_total()
			m.camera_rig.yaw = 0.5
			_focus_on(m.sites.get_site(store).pos, 22.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:   # que traigan: la leña de la leñera (lejos) y los tablones del aserradero
			for p in m.people.all():
				if int(p.barrow) == store: barrow_seen = true
				if not shot_barrow and int(p.barrow) == store and p.walking and p.carry_n > 0:
					shot_barrow = true
					_focus_on(p.position, 9.0)
					RenderingServer.force_draw(true, 0.0)
					_shot("almacen_02_carretilla.png")
					_focus_on(m.sites.get_site(store).pos, 22.0)
			var leña := int(m.stocks.piles[_pile(store, "leña")].n)
			var tablas := int(m.stocks.piles[_pile(store, "tablones")].n)
			if (leña < 12 or tablas < 6) and _wait(200000): return false
			_check("los almaceneros trajeron la leña de la leñera lejos", leña >= 12, "%d atados en el almacén" % leña)
			_check("y los tablones del aserradero", tablas >= 6, "%d tablones" % tablas)
			# Lo que bajó la leñera está en el almacén, en las manos o en una casa: la choza de al lado se ocupa apenas se
			# termina y su gente, sin frío, va por 2 atados a la pila de leña más cerca de su puerta a menos de 70 m
			# (Decider "abastecer", PeopleBalance.HOME_STOCK_M), que antes de que el almacén tenga es la leñera. Es
			# legítimo: lo que vigila esto es que nada se pierda ni aparezca (la conservación, como en las provisiones).
			_check("la leña que salió de la leñera está en el almacén, en las manos o en las casas (nada se pierde)", absf(_wood_total() - wood0) < 0.01, "leñera %d + almacén %d + en las manos %d + en las casas %s (quemada %s) de %d" % [int(m.stocks.piles[_pile(yard, "leña")].n), leña, _in_hands("leña"), str(snappedf(_in_homes(), 0.01)), str(snappedf(float(m.sites.burned), 0.01)), yard0])
			_check("usaron la carretilla del almacén", barrow_seen)
			if hut >= 0:
				var door: Vector3 = m.sites.door_of(m.sites.get_site(hut))
				var near: int = m.stocks.pile_of("leña", door)
				_check("la leña más cerca de la choza de al lado es la del almacén", near == _pile(store, "leña"), "pila %d (la del almacén: %d)" % [near, _pile(store, "leña")])
			clock.set_speed(0.0)
			_focus_on(m.sites.get_site(store).pos, 14.0)
			_next()
		2:
			if _wait(1500): return false
			_shot("almacen_01_pilas.png")
			m.site_card.select(store)
			_next()
		3:
			if _wait(3000): return false   # las caritas de los puestos se dibujan de a una
			var labels: Dictionary = m.site_card._store_n.get("almacen", {})
			var rows: PackedStringArray = []
			for k in labels: rows.append("%s %s" % [k, labels[k].text])
			_check("la ficha dice lo guardado, una fila por cosa", rows.size() == m.sites.BUILDINGS.almacen.almacena.size() and m.site_card._store_total.text == "Guardado: %d / %d" % [_stored(), 200], m.site_card._store_total.text + " · " + ", ".join(rows))
			_check("y lo que hacen sus almaceneros", m.site_card._store.text.contains("almaceneros"), m.site_card._store.text)
			_check("con su barra de lo guardado", m.site_card._store_bar.visible and int(m.site_card._store_bar.value) == _stored())
			_shot("almacen_03_ficha.png")
			# La tanda de almacenes: un casillero apagado se ve apagado, y el círculo de hasta dónde va a buscar
			m.site_card.toggle_store_kind("tejas")
			var cell = m.site_card._store_cells.get("almacen", {}).get("tejas")
			_check("apagar las tejas con un clic: se ven apagadas", cell != null and cell.modulate.a < 0.9 and "tejas" in m.sites.get_site(store).get("no_guarda", []))
			_focus_on(m.sites.get_site(store).pos, 170.0)
			_next()
		4:
			if _wait(1500): return false
			_check("el círculo de hasta dónde va a buscar", m.site_card._zone.visible, "")
			_shot("almacen_03b_apagado_y_circulo.png")
			m.site_card.toggle_store_kind("tejas")
			_check("y prenderlas de nuevo", not ("tejas" in m.sites.get_site(store).get("no_guarda", [])))
			m.site_card.select(mill)
			_next()
		5:
			if _wait(1000): return false
			_check("la ficha del aserradero dice quién se lleva sus tablones", m.site_card._pile_text.text.contains("los almaceneros lo llevan al almacén"), m.site_card._pile_text.text)
			_shot("almacen_04_aserradero.png")
			# La tanda de almacenes: el depósito con su gente vacía la pila del leñador
			var dq := _spot("deposito", 14, 60)
			var lq := _spot_away("lenador", 30, 110, [m.sites.get_site(mill).pos, m.sites.get_site(yard).pos], 45.0)
			_check("hay lugar para el depósito y el leñador", dq != Vector3.INF and lq != Vector3.INF)
			if dq == Vector3.INF or lq == Vector3.INF:
				print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
				quit()
				return false
			depot = _place_done("deposito", dq)
			lodge = _place_done("lenador", lq)
			m.sites.get_site(lodge)["auto"] = false
			m.sites.get_site(lodge)["cupo"] = 0
			m.sites.get_site(depot)["auto"] = false
			m.sites.set_cupo(depot, 2)
			m.stocks.deposit_at(_pile(lodge, "madera"), "madera", 24)
			clock.hour = 7.5   # de mañana: si no, los acopiadores se iban a dormir
			m.atmosphere.apply_hour(7.5)
			clock.set_speed(5.0)
			_next()
		6:
			var got := int(m.stocks.piles[_pile(depot, "madera")].n)
			if got < 6 and _wait(200000): return false
			_check("los acopiadores trajeron los troncos del leñador al depósito", got >= 6, "%d troncos en el depósito, %d en el leñador · gente %d · a %d m · espera: %s · planes: %s" % [got, int(m.stocks.piles[_pile(lodge, "madera")].n), m.people.all().filter(func(p): return int(p.job) == depot).size(), roundi(m.sites.get_site(depot).pos.distance_to(m.sites.get_site(lodge).pos)), m.sites.get_site(depot).get("x", ""), ", ".join(m.people.all().filter(func(p): return int(p.job) == depot).map(func(p): return str(p.why.slice(0, 3)) + "/" + str(p.plan.size())))])
			clock.set_speed(0.0)
			m.site_card.select(depot)
			_focus_on(m.sites.get_site(depot).pos, 16.0)
			_next()
		7:
			if _wait(1500): return false
			_check("la ficha del depósito dice sin tope", m.site_card._store_total.text.contains("sin tope"), m.site_card._store_total.text)
			_shot("almacen_05_deposito.png")
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

## La leña guardada en las casas (la clave `lena` de cada obra; sin nombrar tipos del juego: regla 8).
func _in_homes() -> float:
	var n := 0.0
	for s in m.sites.sites: n += float(s.get("lena", 0.0))
	return n

## Toda la leña: las pilas, las manos, las casas, la quemada en las casas y la gastada haciendo otra cosa, menos la
## que se partió desde que empezó (así, si apareciera leña de la nada, también se ve).
func _wood_total() -> float:
	var n := float(_in_hands("leña")) + _in_homes() + float(m.sites.burned) + float(m.stocks.used.get("leña", 0)) - float(m.stocks.produced.get("leña", 0))
	for p in m.stocks.piles:
		if String(p.tipo) == "leña": n += float(p.n)
	return n

func _in_hands(kind: String) -> int:
	var n := 0
	for p in m.people.all():
		if p.carry == kind: n += int(p.carry_n)
	return n

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
