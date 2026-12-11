extends GutTest
## El secadero de pescado al viento (10-dic, la primera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Drying). El
## secador cuelga una tanda de pescado fresco; con aire frío y seco se seca, con lluvia o calor se arruina, con helada
## no avanza; seco, lo descuelga a su pila. Los números son PROPUESTOS: las pruebas los leen de las constantes.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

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

func _rack(s: Sites, st: Stocks, at: Vector3) -> int:
	var id := s.place("secadero", at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == "pescado_seco": return i
	return -1

# ── La cuenta pura ──────────────────────────────────────────────────────────────────────────────────────────────────

func test_las_fases_de_la_tanda() -> void:
	var s := {}
	assert_eq(Drying.phase(s), "cargando")
	assert_eq(Drying.stage(s), "vacio")
	assert_eq(Drying.task(s, 10, 0, 5.0, 0.0), "colgar")
	assert_eq(Drying.trip(s, 10), Drying.TRIP, "de a cuatro")
	assert_eq(Drying.trip(s, 2), 2, "sin más de los que hay")
	assert_eq(Drying.task(s, 0, 0, 5.0, 0.0), "", "sin pescado fresco, nada")
	assert_eq(Drying.wait_why(s, 0, 0, 5.0, 0.0), "no hay pescado fresco para colgar")
	assert_eq(Drying.task(s, 10, 0, Drying.DRY_MAX_C + 1.0, 0.0), "", "con calor no cuelga")
	assert_eq(Drying.wait_why(s, 10, 0, Drying.DRY_MAX_C + 1.0, 0.0), "hace calor para colgar pescado: se arruinaría")
	assert_eq(Drying.task(s, 10, 0, 5.0, Drying.RAIN_SPOIL), "", "con lluvia tampoco")
	assert_eq(Drying.wait_why(s, 10, 0, 5.0, Drying.RAIN_SPOIL), "llueve: espera para colgar el pescado")
	assert_eq(Drying.task(s, 10, 0, -10.0, 0.0), "colgar", "con helada sí: no se arruina, espera a que suba")
	s["colgado"] = 10
	assert_eq(Drying.stage(s), "fresco")
	assert_eq(Drying.trip(s, 10), 2, "lo que falta para la tanda")
	s["colgado"] = Drying.LOAD
	assert_eq(Drying.phase(s), "secando")
	assert_eq(Drying.task(s, 10, 0, 5.0, 0.0), "", "llena: ya no cuelga más, espera al tiempo")
	s["secado"] = 1.0
	assert_eq(Drying.phase(s), "seco")
	assert_eq(Drying.stage(s), "seco")
	assert_eq(Drying.task(s, 0, 0, 5.0, 0.0), "descolgar")
	assert_eq(Drying.task(s, 0, Crafts.FULL, 5.0, 0.0), "", "con su pila llena no descuelga")
	assert_eq(Drying.wait_why(s, 0, Crafts.FULL, 5.0, 0.0), "su pila está llena")

func test_el_tiempo_lo_seca_o_lo_arruina() -> void:
	var s := {"colgado": Drying.LOAD}
	assert_eq(Drying.tick(s, Drying.DRY_H * 0.5, 5.0, 0.0, 0.0), 0)
	assert_almost_eq(float(s.secado), 0.5, 0.0001, "aire frío y seco: la mitad en la mitad del tiempo")
	var windy := {"colgado": Drying.LOAD}
	Drying.tick(windy, Drying.DRY_H * 0.5, 5.0, 0.0, 1.0)
	assert_almost_eq(float(windy.secado), 0.5 * (1.0 + Drying.WIND_BONUS), 0.0001, "el viento lo apura")
	var frost := {"colgado": Drying.LOAD}
	Drying.tick(frost, 24.0, -5.0, 0.0, 0.0)
	assert_eq(float(frost.get("secado", 0.0)), 0.0, "con la helada no avanza")
	assert_eq(float(frost.get("dano", 0.0)), 0.0, "ni se arruina")
	var tepid := {"colgado": Drying.LOAD}
	Drying.tick(tepid, 24.0, (Drying.DRY_MAX_C + Drying.SPOIL_C) * 0.5, 0.0, 0.0)
	assert_eq(float(tepid.get("secado", 0.0)) + float(tepid.get("dano", 0.0)), 0.0, "aire tibio: ni seca ni se arruina")
	var hot := {"colgado": Drying.LOAD}
	Drying.tick(hot, 6.0, Drying.SPOIL_C + 1.0, 0.0, 0.0)
	assert_almost_eq(float(hot.dano), Drying.SPOIL_6H, 0.0001, "el calor: un cuarto cada 6 horas")
	var wet := {"colgado": Drying.LOAD}
	Drying.tick(wet, 6.0, 5.0, Drying.RAIN_SPOIL, 0.0)
	assert_almost_eq(float(wet.dano), Drying.SPOIL_6H, 0.0001, "la lluvia fuerte también")
	assert_eq(float(wet.get("secado", 0.0)), 0.0, "y bajo la lluvia no seca")
	var half := {"colgado": 8}
	Drying.tick(half, 48.0, 5.0, 0.0, 0.0)
	assert_eq(float(half.get("secado", 0.0)), 0.0, "una tanda a medio colgar no empieza a secarse")
	Drying.tick(half, 6.0, Drying.SPOIL_C + 1.0, 0.0, 0.0)
	assert_almost_eq(float(half.get("dano", 0.0)), Drying.SPOIL_6H, 0.0001, "pero con calor se arruina igual: no es pescado guardado gratis")
	var dry := {"colgado": Drying.LOAD, "secado": 1.0}
	Drying.tick(dry, 24.0, 5.0, 1.0, 0.0)
	assert_eq(float(dry.get("dano", 0.0)), 0.0, "la tanda ya seca no se arruina esperando que la descuelguen")

func test_la_tanda_perdida_se_tira() -> void:
	var s := {"colgado": Drying.LOAD, "secado": 0.4}
	var lost := Drying.tick(s, 6.0 / Drying.SPOIL_6H, 5.0, 1.0, 0.0)
	assert_eq(lost, Drying.LOAD, "la tanda entera arruinada: los doce se pierden")
	assert_eq(int(s.colgado), 0, "y los palos quedan vacíos")
	assert_false(s.has("secado") or s.has("dano"), "para la tanda que sigue")

func test_lo_que_da_al_descolgar() -> void:
	assert_eq(Drying.yield_of({"colgado": Drying.LOAD, "secado": 1.0}), 10, "12 frescos dan 10 secos")
	assert_eq(Drying.yield_of({"colgado": Drying.LOAD, "secado": 1.0, "dano": 0.5}), 5, "con la mitad arruinada, la mitad")
	assert_eq(Drying.yield_of({"colgado": Drying.LOAD, "secado": 1.0, "dano": 0.25}), 7, "redondea para abajo")

func test_lo_que_dice_la_ficha() -> void:
	assert_eq(Drying.state_text({"colgado": 4}, 5.0, 0.0), "Cuelga pescado fresco: 4 de 12 en los palos.")
	assert_eq(Drying.state_text({"colgado": 4, "dano": 0.25}, 5.0, 0.0), "Cuelga pescado fresco: 4 de 12 en los palos (se arruinó el 25 %).", "a medias también avisa lo arruinado")
	assert_true(Drying.state_text({"colgado": 12, "secado": 0.5}, 5.0, 0.0).contains("50 % seca"), "cuánto falta")
	assert_true(Drying.state_text({"colgado": 12, "secado": 0.5}, 5.0, 0.0).contains("%d horas" % ceili(Drying.DRY_H * 0.5)), "en horas de buen tiempo")
	assert_true(Drying.state_text({"colgado": 12, "secado": 0.5}, 5.0, 1.0).contains("se arruina"), "con lluvia lo avisa")
	assert_true(Drying.state_text({"colgado": 12, "secado": 0.5}, -4.0, 0.0).contains("helada"), "con helada también")
	assert_true(Drying.state_text({"colgado": 12, "secado": 1.0, "dano": 0.25}, 5.0, 0.0).contains("da 7"), "seco: lo que da")

func test_el_secador_no_cuelga_con_calor() -> void:
	# El Decider le pasa el aire y la lluvia de ahora a Drying.task (el revisor: solo se probaba la cuenta pura)
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 12})
	var s := Sites.new()
	var rack := _rack(s, st, Vector3(14, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = rack
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": Drying.DRY_MAX_C + 3.0, "weather": {}, "job": s.get_site(rack), "now": 100.0}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto", "con calor espera")
	assert_true("hace calor" in String(w.plan[1].que), String(w.plan[1].que))
	ctx["weather"] = {"rain": 1.0}
	ctx["air"] = 5.0
	w = Decider.choose(p, ctx)
	assert_true("llueve" in String(w.plan[1].que), "con lluvia también: %s" % String(w.plan[1].que))
	ctx["weather"] = {}
	w = Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "oficio", "con frío y seco, cuelga")
	assert_true("pescado fresco" in String(w.plan[0].que), String(w.plan[0].que))

# ── En el juego ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_el_secadero_es_un_edificio_del_nivel_2() -> void:
	assert_true(Sites.BUILDINGS.has("secadero"))
	assert_true("secadero" in TownHall.LEVELS[2].desbloquea, "lo desbloquea el ayuntamiento nivel 2, como el saladero")
	assert_true(PeopleBalance.FOODS.has("pescado_seco"), "el pescado seco es comida")
	assert_true("pescado_seco" in Marketplace.MEAT_FISH, "y en el mercado va con el pescado")
	assert_true("pescado_fresco" in Storage.inputs_of({"tipo": "secadero"}), "el almacén no se lleva el pescado fresco de al lado")
	assert_false("pescado_seco" in Sites.BUILDINGS.granero.almacena, "el granero todavía no lo guarda: no tiene lugar para su pila (lote 12)")

func test_el_tiempo_corre_sobre_los_secaderos() -> void:
	var st := _stocks(Vector3.ZERO, {})
	var s := Sites.new()
	var a := _rack(s, st, Vector3(14, 0, 0))
	var b := _rack(s, st, Vector3(-14, 0, 0))
	s.get_site(a)["colgado"] = Drying.LOAD
	s.get_site(b)["colgado"] = 6
	assert_eq(s.stored_food(), Drying.LOAD + 6, "lo colgado cuenta en la comida guardada (las raciones cuadran)")
	assert_eq(s.dry_racks(Drying.DRY_H, 5.0, 0.0, 0.0), 0)
	assert_eq(Drying.phase(s.get_site(a)), "seco", "la llena se secó")
	assert_eq(float(s.get_site(b).get("secado", 0.0)), 0.0, "la de a medias no")
	assert_eq(s.dry_racks(48.0, 5.0, 1.0, 0.0), 6, "dos días de lluvia: la seca no se arruina, la de a medias se pierde")
	assert_eq(Drying.phase(s.get_site(a)), "seco")
	s.get_site(a)["colgado"] = Drying.LOAD
	s.get_site(a).erase("secado")
	assert_eq(s.dry_racks(24.0, 5.0, 1.0, 0.0), Drying.LOAD, "un día entero de lluvia: se pierde la tanda")
	# Demoler devuelve lo colgado
	s.get_site(b)["colgado"] = 6
	assert_eq(int(Sites.demolish_yield(s.get_site(b)).back.get("pescado_fresco", 0)), 6, "lo colgado vuelve al demoler")

func test_el_secadero_entero() -> void:
	var st := _stocks(Vector3.ZERO, {"pescado_fresco": 30})
	var s := Sites.new()
	var rack := _rack(s, st, Vector3(14, 0, 0))
	s.get_site(rack)["cupo"] = 1
	s.get_site(rack)["auto"] = false
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 2))
	p.job = rack
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	var day0 := Clock.day
	Clock.day = 3 * Clock.DAYS_PER_SEASON + 2   # un día de invierno: con calor no cuelga (Drying.can_hang)
	Clock.hour = 9.0
	var food0 := st.total()
	var saw := {}
	for f in 30000:
		sim.step(1.0 / 30.0)
		var k := s.get_site(rack)
		saw[Drying.phase(k)] = true
		if Drying.phase(k) == "secando" and not saw.has("adelantado"):
			saw["adelantado"] = true
			k["secado"] = 1.0   # el tiempo de la prueba no es el del juego: que ya se haya secado
		if _own(st, rack) >= 0 and int(st.piles[_own(st, rack)].n) >= 10: break
	assert_true(saw.has("cargando") and saw.has("secando") and saw.has("seco"), "pasó por todas: %s" % str(saw.keys()))
	assert_eq(int(st.piles[_own(st, rack)].n), 10, "diez pescados secos en su pila")
	assert_eq(int(st.used.get("pescado_fresco", 0)), Drying.LOAD, "doce frescos")
	assert_eq(int(st.produced.get("pescado_seco", 0)), 10)
	assert_eq(int(s.get_site(rack).get("colgado", 0)), 0, "los palos quedan vacíos")
	var hands := 0
	for q in pp.all(): if st.is_food(q.carry): hands += q.carry_n
	assert_eq(st.total() + s.stored_food() + st.eaten_total() + st.spoiled_total() + hands, food0 + st.produced_food(), "las raciones cuadran (los 2 que se encogen salen de produced_food)")
	# Una tanda que se arruina en los palos, con el tiempo del juego: se tira y se cuenta como podrida
	s.get_site(rack)["colgado"] = Drying.LOAD
	s.get_site(rack)["dano"] = 0.9999999
	Clock.day = Clock.DAYS_PER_SEASON + 3   # verano: a las 15 el aire pasa los 16 °C
	Clock.hour = 15.0
	var rot0 := int(st.spoiled.get("pescado_fresco", 0))
	for f in 60: sim.step(1.0 / 30.0)
	assert_eq(int(s.get_site(rack).get("colgado", 0)), 0, "la tanda arruinada se tira")
	assert_eq(int(st.spoiled.get("pescado_fresco", 0)) - rot0, Drying.LOAD, "y los doce cuentan como podridos")
	Clock.day = day0
	# Sin pescado fresco: espera y dice por qué
	for i in st.piles.size(): if st.piles[i].tipo == "pescado_fresco": st.piles[i].n = 0
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 5.0, "job": s.get_site(rack), "now": sim.now_hours()}
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay pescado fresco" in String(w.plan[1].que), String(w.plan[1].que))
	# Se guarda y se lee: lo colgado, cuánto se secó y cuánto se arruinó
	s.get_site(rack)["colgado"] = Drying.LOAD
	s.get_site(rack)["secado"] = 0.4
	s.get_site(rack)["dano"] = 0.25
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_eq(int(back.get_site(rack).colgado), Drying.LOAD)
	assert_almost_eq(float(back.get_site(rack).secado), 0.4, 0.001)
	assert_almost_eq(float(back.get_site(rack).dano), 0.25, 0.001)
	# Y el paso del secador se guarda en el plan
	var step := Plan.drying(rack, Vector3(1, 0, 2), "colgar", Drying.HANG_S, "cuelga")
	var read := Plan.sanitize([step])
	assert_eq(read.size(), 1, "el paso del secador sobrevive al guardado")
	assert_eq(String(read[0].accion), "colgar")
