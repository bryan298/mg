extends GutTest
## La carbonera y el carbón (7-dic, pedido del usuario; Charcoal, PeopleBalance.CHARCOAL_HEAT): el realista. Dos
## atados dan una bolsa, una bolsa calienta como dos atados; la casa guarda bultos (con carbón, el doble de calor) y
## quema primero la leña; el que busca para su casa y el mercader traen el carbón primero (rinde el doble por viaje);
## el montículo arde con su propio reloj y el carbonero lo apila, lo prende, lo vigila y lo abre.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Una pila de cada cosa cerca de `center`, todas vacías salvo lo que se pide.
func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size():
		st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
		st.piles[i].inicial = int(st.piles[i].n)
	return st

func _pile(st: Stocks, kind: String) -> int:
	for i in st.piles.size(): if st.piles[i].tipo == kind and int(st.piles[i].get("obra", -1)) < 0: return i
	return -1

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _kiln(s: Sites, st: Stocks, at: Vector3) -> int:
	var id := _built(s, "carbonera", at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == "carbon": return i
	return -1

func test_la_cuenta_del_monticulo() -> void:
	var s := {}
	assert_eq(Charcoal.phase(s, 100.0), "cargando")
	assert_eq(Charcoal.stage(s), "vacia")
	assert_eq(Charcoal.task(s, 100.0, 10, 0), "apilar")
	assert_eq(Charcoal.trip(s, 10), Charcoal.TRIP, "de a cuatro atados")
	assert_eq(Charcoal.task(s, 100.0, 0, 0), "", "sin leña, nada")
	assert_eq(Charcoal.wait_why(s, 100.0, 0, 0), "no hay leña para la carbonera")
	s["carga"] = 10
	assert_eq(Charcoal.stage(s), "cono")
	assert_eq(Charcoal.trip(s, 10), 2, "lo que falta para el montículo")
	s["carga"] = Charcoal.LOAD
	assert_eq(Charcoal.task(s, 100.0, 0, 0), "prender", "llena, la prende aunque no haya más leña")
	s["arde_hasta"] = 100.0 + Charcoal.BURN_H
	assert_eq(Charcoal.phase(s, 105.0), "ardiendo")
	assert_eq(Charcoal.task(s, 105.0, 0, 0), "vigilar")
	assert_true(Charcoal.smoking(s))
	assert_eq(Charcoal.stage(s), "tapada")
	assert_string_contains(Charcoal.state_text(s, 105.0), "faltan 7 horas")
	assert_eq(Charcoal.phase(s, 112.0), "hecha", "arde sola: termina con el reloj, esté o no el carbonero")
	assert_eq(Charcoal.task(s, 112.0, 0, 0), "abrir")
	assert_eq(Charcoal.task(s, 112.0, 0, Crafts.FULL), "", "con la pila llena no la abre")
	assert_eq(Charcoal.wait_why(s, 112.0, 0, Crafts.FULL), "su pila está llena")
	assert_eq(Charcoal.yield_of(Charcoal.LOAD), Charcoal.GIVES)
	assert_eq(Charcoal.GIVES * 2, Charcoal.LOAD, "el realista: una bolsa de cada dos atados (no se gana calor)")
	assert_eq(PeopleBalance.CHARCOAL_HEAT, 2.0, "una bolsa calienta como dos atados")
	assert_true(Sites.BUILDINGS.has("carbonera") and BuildTool.OPTIONS.any(func(o): return o[0] == "carbonera"), "se construye desde el menú")
	var ss := Sites.new()
	_built(ss, "carbonera", Vector3(5, 0, 5))
	assert_true(Storage.input_users(ss).has("leña"), "la leña de al lado es para el montículo: el del almacén no se la lleva")

func test_la_casa_guarda_bultos_y_quema_primero_la_lena() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 10))
	assert_eq(s.store_fuel(hut, "leña", 3), 3)
	assert_eq(s.store_fuel(hut, "carbon", 10), 5, "el tope es de bultos: 3 atados y 5 bolsas")
	assert_eq(s.store_fuel(hut, "carbon", 1), 0, "llena")
	var h := s.get_site(hut)
	assert_almost_eq(Sites.heat_of(h), 3.0 + 5.0 * PeopleBalance.CHARCOAL_HEAT, 0.001, "con carbón guarda más calor")
	assert_almost_eq(Sites.fuel_bundles(h), PeopleBalance.HOME_FIREWOOD, 0.001)
	s.burn(24.0, -10.0)   # un día de helada (Climate.burn_rate: 2 por día)
	assert_almost_eq(Sites.firewood_of(h), 1.0, 0.001, "primero la leña")
	assert_almost_eq(Sites.charcoal_of(h), 5.0, 0.001, "el carbón, intacto")
	watch_signals(s)
	s.burn(24.0 * 30.0, -10.0)
	assert_eq(Sites.heat_of(h), 0.0)
	assert_signal_emitted_with_parameters(s, "out_of_firewood", [hut])
	assert_almost_eq(s.burned, 3.0, 0.001, "la leña quemada")
	assert_almost_eq(s.burned_charcoal, 5.0, 0.001, "y el carbón")
	# Con carbón alcanza el doble que con la misma cantidad de leña
	var a := _built(s, "choza", Vector3(30, 0, 10))
	var b := _built(s, "choza", Vector3(50, 0, 10))
	s.store_fuel(a, "leña", 4)
	s.store_fuel(b, "carbon", 4)
	assert_almost_eq(Sites.firewood_days(s.get_site(b), -10.0), Sites.firewood_days(s.get_site(a), -10.0) * 2.0, 0.001)
	assert_string_contains(SiteCard.home_firewood(Sites.heat_of(s.get_site(b)), -10.0, true, Sites.charcoal_of(s.get_site(b))).cantidad, "4 / 8 · 4 de carbón")
	# Se guarda y se lee
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_almost_eq(Sites.charcoal_of(back.get_site(b)), 4.0, 0.001)
	assert_almost_eq(back.burned_charcoal, 5.0, 0.001)

func test_el_que_busca_para_su_casa_trae_carbon() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp, {"leña": 10, "carbon": 10})
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)   # la despensa llena: la prueba es del combustible
	s.store_water(hut, PeopleBalance.HOME_WATER)
	var pp := People.new()
	var a := _adult(pp, Vector3(5, 0, 5))
	a.home = hut
	var ctx := {"hour": 9.0, "camp": camp, "from": a.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza"}
	var d := Decider.choose(a, ctx)
	assert_eq(d.why[0][0], "abastecer")
	assert_eq(String(st.piles[d.reserve].tipo), "carbon", "el carbón, que rinde el doble por viaje")
	assert_eq(d.reserve_firewood, [hut, PeopleBalance.FIREWOOD_CARRY, PeopleBalance.FIREWOOD_CARRY * PeopleBalance.CHARCOAL_HEAT], "lo que trae calienta el doble")
	assert_string_contains(String(d.plan[0].que), "carbón")
	# Lo que viene en camino cuenta por su calor: con un atado en casa y 2 bolsas en camino (4 de calor), el otro no va
	s.store_fuel(hut, "leña", 1)
	s.expect_firewood(hut, 2, a.id, 4.0)
	var b := _adult(pp, Vector3(6, 0, 5))
	b.home = hut
	assert_false(Decider.choose(b, ctx.merged({"from": b.position, "home": s.get_site(hut)}, true)).why.any(func(x): return x[0] == "abastecer"), "con 1 en casa y 4 de calor en camino no va")
	assert_almost_eq(s.heat_coming(hut), 4.0, 0.001)
	s.release(a.id)
	assert_almost_eq(s.heat_coming(hut), 0.0, 0.001, "si se interrumpe, se borra")
	# La de leña, si la de carbón queda a más del doble de camino
	var far := _stocks(camp, {"leña": 10})
	var coal := far.add_pile("carbon", Transform3D(Basis(), Vector3(200, 0, 0)), Vector3(198, 0, 0))
	far.deposit_at(coal, "carbon", 10)
	assert_eq(String(far.piles[Decider.fuel_pile(far, Vector3(5, 0, 5))].tipo), "leña", "el carbón lejos no conviene")

func test_el_puesto_trae_carbon_y_lo_reparte() -> void:
	var s := Sites.new()
	var sid := _built(s, "puesto", Vector3(20, 0, 0))
	var stall := s.get_site(sid)
	var st := _stocks(Vector3.ZERO, {"leña": 20, "carbon": 20})
	var job := Market.fill_job(stall, s, st, [])
	assert_eq(String(job.que), "leña")
	assert_eq(String(job.tipo), "carbon", "el puesto se llena con carbón primero")
	s.store_fuel(sid, "carbon", 6)
	s.store_fuel(sid, "leña", 6)
	assert_eq(int(Market.have(stall)["leña"]), PeopleBalance.MARKET_FIREWOOD, "el puesto cuenta bultos: lleno")
	var hut := _built(s, "choza", Vector3(25, 0, 5))
	s.occupied = {hut: true}
	s.store_fuel(hut, "leña", 1)
	var d := Market.delivery_job(stall, s, -1.0, -5.0)
	assert_eq(String(d.que), "leña")
	assert_eq(String(d.tipo), "carbon", "a la casa le lleva carbón")
	assert_eq(int(d.n), PeopleBalance.MARKET_FIREWOOD_CARRY, "un atado a la espalda")
	assert_eq(s.withdraw(sid, "carbon", 4), 4)
	assert_almost_eq(Sites.charcoal_of(stall), 2.0, 0.001)
	assert_true(Market.covers(s, s.get_site(hut), "leña"), "con carbón o leña en el puesto, la casa está cubierta")

## El bucle entero: el carbonero apila tres viajes de leña, la prende, la vigila, la abre y deja el carbón en su
## pila. La leña que entra es el doble de las bolsas que salen y no se pierde nada en el camino.
func test_la_carbonera_entera() -> void:
	var st := _stocks(Vector3.ZERO, {"leña": 20})
	var s := Sites.new()
	var kiln := _kiln(s, st, Vector3(14, 0, 0))
	s.get_site(kiln)["cupo"] = 1
	s.get_site(kiln)["auto"] = false
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = kiln
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var saw := {}
	for f in 30000:
		sim.step(1.0 / 30.0)
		var k := s.get_site(kiln)
		saw[Charcoal.phase(k, sim.now_hours())] = true
		if Charcoal.phase(k, sim.now_hours()) == "ardiendo" and not saw.has("adelantado"):
			saw["adelantado"] = true
			k["arde_hasta"] = sim.now_hours() - 0.01   # el reloj de la tanda: que ya haya terminado de arder (en la prueba el reloj no corre)
		if int(st.piles[_own(st, kiln)].n) >= Charcoal.GIVES: break
	assert_true(saw.has("cargando") and saw.has("ardiendo") and saw.has("hecha"), "pasó por todas: %s" % str(saw.keys()))
	assert_eq(int(st.piles[_own(st, kiln)].n), Charcoal.GIVES, "seis bolsas en su pila")
	assert_eq(int(st.used.get("leña", 0)), Charcoal.LOAD, "doce atados de leña")
	assert_eq(int(st.produced.get("carbon", 0)), Charcoal.GIVES)
	var hands := 0
	for q in pp.all(): if q.carry == "leña": hands += q.carry_n
	assert_eq(st.amount("leña") + hands + int(s.get_site(kiln).get("carga", 0)) + int(st.used.get("leña", 0)), 20, "la leña cuadra (la del montículo cuenta hasta que se abre)")
	assert_gte(st.amount("leña"), Market.PILE_FLOOR_FIREWOOD, "deja en la pila la reserva de las casas")
	assert_true(bool(s.get_site(kiln).get("abierta", false)), "queda abierta hasta la próxima")
	assert_eq(Charcoal.stage(s.get_site(kiln)), "abierta")
	# La leña apilada cuenta en la leña del invierno (el revisor): sale como carbón con el mismo calor
	s.get_site(kiln)["carga"] = 8
	assert_almost_eq(s.firewood_total(st), float(st.amount("leña")) + 8.0 + float(st.amount("carbon")) * PeopleBalance.CHARCOAL_HEAT, 0.001)
	s.get_site(kiln)["carga"] = 0
	# Con la leña justa para la reserva de las casas, no la toca; sin leña, espera y dice por qué
	for i in st.piles.size(): if st.piles[i].tipo == "leña": st.piles[i].n = Market.PILE_FLOOR_FIREWOOD
	var ctx0 := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(kiln), "now": sim.now_hours()}
	assert_eq(Decider.choose(p, ctx0).why[0][0], "puesto", "la reserva de las casas no va al montículo")
	for i in st.piles.size(): if st.piles[i].tipo == "leña": st.piles[i].n = 0
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(kiln), "now": sim.now_hours()}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay leña para la carbonera" in String(w.plan[1].que), String(w.plan[1].que))
	# Se guarda y se lee: lo apilado, hasta cuándo arde y si quedó abierta
	s.get_site(kiln)["carga"] = 12
	s.get_site(kiln)["arde_hasta"] = 500.5
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_eq(int(back.get_site(kiln).carga), 12)
	assert_almost_eq(float(back.get_site(kiln).arde_hasta), 500.5, 0.01)
