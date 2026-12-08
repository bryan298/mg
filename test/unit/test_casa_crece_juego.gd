extends GutTest
## La casa que crece en el juego (5.23): la mejora como obra sobre la casa habitada (el material, el
## trabajo, el nivel nuevo, las camas, la despensa), cancelarla, la foto de la casa para los requisitos,
## el guardado, lo que dice la ficha y el peón que le lleva el material.

func _adult(pp: People, at: Vector3, home: int = -1) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.home = home
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _house(s: Sites, at: Vector3) -> int:
	var id := s.place("choza", at)
	var h := s.get_site(id)
	h.llego = Sites.pide_of(h).duplicate()
	h.trabajo = Sites.work_of(h)
	h.estado = "lista"
	return id

func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size(): st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
	return st

func test_la_mejora_entera() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	var h := s.get_site(id)
	assert_eq(Sites.level_of(h), 1)
	assert_eq(Sites.beds_of(h), 4)
	assert_eq(Sites.food_cap_of(h), 12)
	assert_eq(Sites.model_for(h), "choza")
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_true(s.start_upgrade(id))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_false(s.start_upgrade(id), "una mejora por vez")
	assert_true(Sites.is_home(h), "sigue siendo casa mientras se mejora")
	var cost := HouseLevels.upgrade_cost(2)
	assert_eq(s.missing(id, "tablones"), int(cost.tablones))
	var haul := s.next_haul(Vector3.ZERO, {"tablones": 10, "tejas": 10, "piedra": 10})
	assert_eq(haul.size(), 2, "hay algo para llevarle")
	assert_eq(int(haul[0]), id, "a la casa que se mejora")
	assert_true(cost.has(String(haul[1])), "algo de lo que pide la mejora: %s" % str(haul))
	assert_true(s.next_haul(Vector3.ZERO, {"tablones": 10}, 0.0, {}, true).is_empty(), "el del puesto parado ayuda solo a las casas nuevas, no a las mejoras")
	assert_false(s.supplied(id))
	for k in cost:
		assert_true(s.reserve_haul(id, k, 7, int(cost[k])))
		assert_true(s.deliver(id, k, int(cost[k]), 7), "llega %s" % k)
	assert_true(s.supplied(id), "con todo el material, se levanta")
	assert_eq(s.next_build(Vector3.ZERO), id)
	assert_eq(s.delivered("tejas"), int(cost.tejas), "lo que llegó cuenta (la conservación)")
	var lvl := [0]
	s.upgraded.connect(func(_i: int, l: int): lvl[0] = l)
	assert_false(s.work(id, 10.0, 7), "a medias")
	assert_gt(s.progress(id), 0.0)
	assert_true(s.work(id, HouseLevels.upgrade_seconds(2), 7), "terminada")
	assert_eq(lvl[0], 2, "avisa que subió")
	assert_eq(Sites.level_of(h), 2)
	assert_false(h.has("mejora"))
	assert_eq(Sites.beds_of(h), 6, "más camas")
	assert_eq(Sites.food_cap_of(h), 16, "más despensa")
	assert_eq(Sites.model_for(h), "casa")
	assert_eq(s.delivered("tejas"), int(cost.tejas), "el material queda en la casa")
	assert_eq(h.estado, "lista")

func test_cancelar_la_mejora() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)
	s.reserve_haul(id, "tablones", 3, 2)
	s.deliver(id, "tablones", 2, 3)
	var back := s.cancel_upgrade(id)
	assert_eq(back, {"tablones": 2}, "lo que le habían llevado vuelve")
	assert_false(s.get_site(id).has("mejora"))
	assert_eq(Sites.level_of(s.get_site(id)), 1)
	assert_eq(s.missing(id, "tablones"), 0, "ya no pide nada")

func test_la_foto_de_la_casa() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	var pp := People.new()
	var a := _adult(pp, Vector3.ZERO, id)
	var b := _adult(pp, Vector3.ZERO, id)
	var kid := _adult(pp, Vector3.ZERO, id)
	kid.born = Person.born_for(6.0, Clock.day)
	var now := float(Clock.day) + 0.5
	s.note_meal(id, "nabo", now - 1.0)
	s.note_meal(id, "pan", now - 0.2)
	a.tunic_until = now + 10.0
	b.coat_until = now + 10.0
	a.shoes_until = now + 10.0
	Sites.note_cold(s.get_site(id), Clock.day - 1)
	Sites.note_cold(s.get_site(id), Clock.day - 1)
	var snap := Sites.house_snapshot(s.get_site(id), [a, b, kid], now)
	assert_eq(int(snap.adultos), 2, "el chico no cuenta")
	assert_eq(int(snap.con_ropa), 2, "la túnica o el abrigo")
	assert_eq(int(snap.con_zapatos), 1)
	assert_eq(int(snap.dias_sin_lena_3d), 1, "un día sin leña (anotado una vez)")
	assert_almost_eq(float(snap.comidas.pan), 0.2, 0.001)
	assert_eq((snap.comidas as Dictionary).size(), 2)
	var c := HouseLevels.check(snap, 2)
	assert_false(bool(c.puede), "le faltó leña un día")
	assert_true((c.falta as Array).any(func(f): return "leña" in String(f)))

func test_el_frio_y_las_comidas_quedan_anotadas() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.occupied = {id: true}
	s.burn(1.0, -10.0, 5)
	assert_eq(s.get_site(id).get("sin_lena", []), [5], "hacía falta prender y no había leña")
	s.store_firewood(id, 4)
	s.burn(1.0, -10.0, 6)
	assert_eq(s.get_site(id).get("sin_lena", []), [5], "con leña, no")
	for d in [7, 8, 9, 10, 11]: Sites.note_cold(s.get_site(id), d)
	assert_eq((s.get_site(id).sin_lena as Array).size(), 4, "guarda los últimos 4")

## Una noche de verano (12 °C) quema un poco, pero sin leña no es un día de frío: si no, en verano ninguna casa
## subía (la auditoría del 7-dic: "falta leña: 2 días sin leña" en pleno verano).
func test_la_noche_tibia_no_cuenta_como_dia_sin_lena() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.occupied = {id: true}
	s.burn(1.0, 12.0, 5)
	assert_eq(s.get_site(id).get("sin_lena", []), [], "a 12 °C no hace falta la leña para crecer")
	s.burn(1.0, PeopleBalance.HOME_COLD_C - 1.0, 6)
	assert_eq(s.get_site(id).get("sin_lena", []), [6], "con frío de verdad, sí")

func test_se_guarda() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.get_site(id)["nivel"] = 2
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)
	s.reserve_haul(id, "piedra", 3, 3)
	s.deliver(id, "piedra", 3, 3)
	s.note_meal(id, "pan", 4.5)
	Sites.note_cold(s.get_site(id), 3)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	var h := back.get_site(id)
	assert_eq(Sites.level_of(h), 2)
	assert_true(h.has("mejora"))
	assert_eq(int(h.mejora.nivel), 3)
	assert_eq(int(h.mejora.llego.piedra), 3)
	assert_almost_eq(float(h.comidas.pan), 4.5, 0.001)
	assert_eq(h.sin_lena, [3])
	var old := s.save_state()   # una partida de antes de la casa que crece
	for sd in old.obras:
		sd.erase("nivel")
		sd.erase("mejora")
		sd.erase("comidas")
		sd.erase("sin_lena")
	var older := Sites.new()
	older.load_state(JSON.parse_string(JSON.stringify(old)))
	assert_eq(Sites.level_of(older.get_site(id)), 1, "sin nivel: choza")
	assert_false(older.get_site(id).has("mejora"))

func test_lo_que_dice_la_ficha() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	var h := s.get_site(id)
	var full := {"nivel": 1, "comidas": {"nabo": 0.5, "pan": 1.0}, "dias_sin_lena_3d": 0, "adultos": 2, "con_ropa": 2, "con_zapatos": 0}
	var tx := SiteCard.grow_text(h, full)
	assert_eq(String(tx.titulo), "PARA SER CASA")
	assert_true(bool(tx.puede))
	assert_false("✗" in String(tx.lineas), String(tx.lineas))
	var capped := SiteCard.grow_text(h, full, TownHall.house_level_allowed(1))   # con la casa comunal, la choza no crece (8-dic, el revisor)
	assert_false(bool(capped.puede), "sin el ayuntamiento de nivel 3, no")
	assert_string_contains(String(capped.lineas), "✗ Pide el ayuntamiento de nivel 3 (ayuntamiento)")
	assert_true(bool(SiteCard.grow_text(h, full, TownHall.house_level_allowed(3)).puede), "con el de nivel 3, sí")
	var short := full.merged({"con_ropa": 1}, true)
	var t2 := SiteCard.grow_text(h, short)
	assert_false(bool(t2.puede))
	assert_string_contains(String(t2.lineas), "✗ falta ropa")
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)
	var t3 := SiteCard.grow_text(s.get_site(id), full)
	assert_eq(String(t3.titulo), "MEJORANDO A CASA")
	assert_string_contains(String(t3.lineas), "tablones 0/")
	h.erase("mejora")
	h["nivel"] = 3
	assert_string_contains(String(SiteCard.grow_text(h, full).titulo), "LA MÁS GRANDE")

func test_el_peon_lleva_el_material_de_la_mejora() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)
	var st := _stocks(Vector3.ZERO, {"tablones": 10, "tejas": 10, "piedra": 10, "nabo": 20})
	var pp := People.new()
	var p := _adult(pp, Vector3(5, 0, 5))
	var d := Decider.choose(p, {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "water": [], "tent": Vector3(2, 0, 2), "day": Clock.day, "air": 15.0})
	assert_eq(String(d.why[0][0]), "acarrear", "el peón libre lleva material a la mejora: %s" % str(d.why.slice(0, 3)))
	assert_eq(int(d.reserve_haul[0]), id)
	assert_true(String(d.reserve_haul[1]) in ["tablones", "tejas", "piedra"])

## El revisor: el material de una mejora TERMINADA se perdía al cargar (la carga filtraba lo llegado por
## lo que pide la choza, solo madera), y la cuenta de la piedra dejaba de cerrar.
func test_la_mejora_terminada_se_guarda_con_su_material() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	for lvl in [2, 3]:
		s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
		assert_true(s.start_upgrade(id))
		var cost := HouseLevels.upgrade_cost(lvl)
		for k in cost:
			s.reserve_haul(id, k, 7, int(cost[k]))
			s.deliver(id, k, int(cost[k]), 7)
		assert_true(s.work(id, HouseLevels.upgrade_seconds(lvl), 7), "sube a %d" % lvl)
	var before := {}
	for k in ["madera", "tablones", "tejas", "piedra"]: before[k] = s.delivered(k)
	assert_eq(int(before.piedra), int(HouseLevels.upgrade_cost(2).get("piedra", 0)) + int(HouseLevels.upgrade_cost(3).get("piedra", 0)))
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.level_of(back.get_site(id)), 3)
	for k in before: assert_eq(back.delivered(k), int(before[k]), "%s: lo que quedó en la casa vuelve igual" % k)

## Cancelar con material en camino: no devuelve lo que no llegó, y lo que llega tarde no entra.
func test_cancelar_con_material_en_camino() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)
	assert_true(s.reserve_haul(id, "tejas", 4, 3))
	assert_eq(s.cancel_upgrade(id), {}, "nada había llegado")
	assert_false(s.deliver(id, "tejas", 3, 4), "el que venía en camino se queda con lo suyo (lo deja en la pila)")
	assert_eq(s.delivered("tejas"), 0)

## El aviso de "puede crecer" no se repite al cargar; la mejora no hereda la prioridad de la obra.
func test_aviso_y_prioridad() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.get_site(id)["aviso_nivel"] = 2
	s.set_priority(id, 1)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(int(back.get_site(id).get("aviso_nivel", 0)), 2, "ya avisó")
	back.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_true(back.start_upgrade(id))
	assert_eq(int(back.get_site(id).prioridad), 0, "la mejora arranca sin prioridad: se la da el jugador")

## Una mejora a medias sobre una casa sin terminar (una partida rota) no se carga.
func test_mejora_sobre_obra_no_se_carga() -> void:
	var s := Sites.new()
	var id := s.place("choza", Vector3(20, 0, 0))
	var data := s.save_state()
	data.obras[0]["mejora"] = {"nivel": 2, "llego": {"tejas": 3}, "trabajo": 5.0}
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(data)))
	assert_false(back.get_site(id).has("mejora"))

## Los caminos no se llevan la piedra que espera la mejora de una casa (las obras van primero).
func test_la_piedra_de_la_mejora_no_va_al_camino() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	s.get_site(id)["nivel"] = 2
	var st := _stocks(Vector3.ZERO, {"piedra": 12})
	assert_eq(Decider.road_stone_free(st, s), 12)
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(id)   # a casa de piedra: pide piedra
	var asks := int(HouseLevels.upgrade_cost(3).get("piedra", 0))
	assert_gt(asks, 0)
	assert_eq(Decider.road_stone_free(st, s), maxi(12 - asks, 0))

## La despensa más grande se usa: la casa repone antes (más gente, más reserva) y el mercader llena más.
func test_la_despensa_grande_repone_antes() -> void:
	var s := Sites.new()
	var id := _house(s, Vector3(20, 0, 0))
	var h := s.get_site(id)
	assert_eq(Sites.food_low_of(h), PeopleBalance.HOME_FOOD_LOW, "la choza, como siempre")
	h["nivel"] = 2
	var low2 := Sites.food_low_of(h)
	assert_gt(low2, PeopleBalance.HOME_FOOD_LOW)
	assert_lt(low2, Sites.food_cap_of(h))
	assert_gt(Decider.pantry_score(low2, low2), 0.0, "con %d, la casa grande ya va a buscar" % low2)
	assert_eq(Decider.pantry_score(low2), 0.0, "la choza con lo mismo, todavía no")
	h["nivel"] = 3
	assert_gt(Sites.food_low_of(h), low2)
