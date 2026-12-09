extends GutTest
## La fase 15 de la auditoría de Gemini (9-dic, revision_gemini_fase_15.md): las muertes del invierno, una por una. Los
## errores de decisión que encontró, sin mover números de equilibrio. Cada prueba cae con su arreglo deshecho.

func _adult(pp: People, at: Vector3 = Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.speed = p.walk_speed(Clock.day)
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _sim(pp: People, s: Sites, st: Stocks) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = st
	add_child_autofree(sim)
	return sim

## Una pila de `kind` en `at` con `n`.
func _pile(st: Stocks, kind: String, at: Vector3, n: int) -> int:
	var i := st.add_pile(kind, Transform3D(Basis(), at), at + Vector3(-1.5, 0, 0))
	st.deposit_at(i, kind, n)
	return i

# ── R-03: entre 3 y 8 °C la casa sin leña calienta: abrigarse no es inútil ─────────────────────────────────────────

func test_entre_3_y_8_grados_la_casa_fria_calienta() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	_pile(st, "leña", Vector3(10, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	var sim := _sim(pp, s, st)
	sim.air_c = 5.0
	assert_false(sim._cold_home_with_wood_out(p), "a 5 °C adentro se sienten 14: abrigarse sirve (antes lo echaba cada 3 s, 7,7 h, y murió de sed con el pozo a 7 m)")
	sim.air_c = -3.0
	assert_true(sim._cold_home_with_wood_out(p), "a −3 °C no calienta: a buscar la leña")

# ── R-05: con frío, la leña de lejos solo si la casa se queda sin leña ─────────────────────────────────────────────

func test_con_frio_la_leña_de_lejos_solo_con_la_casa_sin_leña() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	_pile(st, "leña", Vector3(220, 0, 0), 20)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	s.store_fuel(hut, "leña", 3)
	var with_wood := Decider.choose(p, ctx)
	assert_false(with_wood.why.any(func(w): return w[0] == "abastecer" and float(w[1]) > 0.0), "con 3 atados en casa no camina 220 m (antes iba y el frío lo devolvía con las manos vacías: %s)" % str(with_wood.why.slice(0, 4)))
	s.get_site(hut).erase("lena")
	var empty := Decider.choose(p, ctx)
	assert_true(empty.why.any(func(w): return w[0] == "abastecer" and float(w[1]) > 0.0), "sin leña, sí: es lo que no lo deja morir (%s)" % str(empty.why.slice(0, 4)))

# ── R-04: con frío, nadie se muda de una casa con fuego a una sin leña ─────────────────────────────────────────────

func test_con_frio_no_se_muda_de_la_casa_con_fuego_a_una_sin_leña() -> void:
	for cold in [true, false]:
		var s := Sites.new()
		var warm := _built(s, "choza", Vector3(0, 0, 0))
		var bare := _built(s, "choza", Vector3(200, 0, 0))
		var work := _built(s, "aserradero", Vector3(205, 0, 12))
		s.store_fuel(warm, "leña", 3)
		var pp := People.new()
		var p := _adult(pp)
		p.home = warm
		p.job = work
		Homes.plan(pp.all(), s, Vector3(100, 0, 0), [Vector3(100, 0, 0)], Callable(), INF, cold)
		if cold: assert_eq(p.home, warm, "con frío se queda en la casa con fuego (Rodrigo, enfermo, se heló en la nueva sin leña)")
		else: assert_eq(p.home, bare, "sin frío, se muda junto a su trabajo, como siempre")

# ── R-01: helado, el que va a comer o a tomar sigue si llega con algo de calor ──────────────────────────────────────

func test_helado_sigue_a_comer_si_llega() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)   # su casa calienta: el corte por frío lo mandaría ahí
	var st := Stocks.new()
	st.setup([])
	var near := _pile(st, "pescado", Vector3(6, 0, 0), 10)
	var far := _pile(st, "nabo", Vector3(160, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Vector3(2, 0, 0))
	p.home = hut
	p.needs.calor = 14.0
	p.needs.saciedad = 15.0
	var sim := _sim(pp, s, st)
	sim.air_c = -1.0   # agarrar, comer y volver a su puerta le cuestan ~12 de calor
	p.plan = [Plan.go_to(Vector3(4.5, 0, 0), "va a la pila"), Plan.take(near, Vector3(6, 0, 0), "agarra pescado"), Plan.eat("come pescado")]
	p.step = 0
	assert_false(sim._urgent(p), "a 3 m de la pila llega: come (antes el frío lo mandaba a casa y volvía, hasta morir con el pozo a mano)")
	p.plan = [Plan.go_to(Vector3(158.5, 0, 0), "va a la pila"), Plan.take(far, Vector3(160, 0, 0), "agarra nabos"), Plan.eat("come nabos")]
	p.step = 0
	assert_true(sim._urgent(p), "a 160 m no llega: primero a calentarse, como siempre")

# ── R-09: la muerte se cuenta por lo que más daño hizo ──────────────────────────────────────────────────────────────

func test_la_muerte_se_cuenta_por_lo_que_mas_daño_hizo() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Vector3(0, 0, 0))
	p.health = 0.3
	p.needs = {"saciedad": 0.0, "hidratacion": 0.0, "descanso": 100.0, "calor": 0.0}
	var sim := _sim(pp, s, st)
	sim.deaths = Deaths.new()
	sim.air_c = -3.0
	assert_gt(PeopleBalance.FREEZE_PER_HOUR, PeopleBalance.DEHYDRATE_PER_HOUR, "el caso de la prueba: el frío hace más daño que la sed")
	for i in 40:
		sim.think(p, 1.0)
		if pp.get_person(p.id) == null: break
	assert_eq(sim.deaths.dead.size(), 1)
	assert_eq(String(sim.deaths.dead[0].causa), "frío", "helado, sin comer ni tomar: de frío (antes, hambre o sed por el orden fijo)")

## R-01 (el revisor): comer tarda 0,7 h quieto. Sentado a comer con 8 de calor a −3 °C se hiela antes de terminar: el frío
## lo corta; con 12, termina.
func test_helado_sentado_a_comer_cuenta_lo_que_tarda() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Vector3(5, 0, 0))
	p.home = hut
	p.needs.saciedad = 15.0
	var sim := _sim(pp, s, st)
	sim.air_c = -3.0
	p.plan = [Plan.eat("come pescado")]
	p.step = 0
	p.needs.calor = 8.0
	assert_true(sim._urgent(p), "con 8 no termina de comer (−9,5 en lo que tarda): primero a calentarse")
	p.needs.calor = 12.0
	assert_false(sim._urgent(p), "con 12, termina de comer")

## R-01 (el revisor): comer de la despensa de su casa también es ir a comer.
func test_helado_sigue_a_comer_de_su_despensa() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var door := Sites.door_of(s.get_site(hut))
	var p := _adult(pp, door + Vector3(3, 0, 0))
	p.home = hut
	p.needs.calor = 14.0
	p.needs.saciedad = 15.0
	var sim := _sim(pp, s, st)
	sim.air_c = -3.0
	p.plan = [Plan.go_to(door, "va a comer a su choza"), Plan.take_home(hut, "pescado", door, "agarra pescado de la despensa"), Plan.eat("come pescado")]
	p.step = 0
	assert_false(sim._urgent(p), "a 3 m de su despensa llega y come (el R-01c de Gemini: Aldo)")

# ── R-02: resfriado, con frío y su casa que calienta: cama en casa si no le alcanza para ir a la curandera ─────────

func _care_ctx(s: Sites, st: Stocks, p: Person, hut: int, care: int, air: float) -> Dictionary:
	return {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "now": float(Clock.day) * 24.0 + 10.0,
		"home": s.get_site(hut), "air": air, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut)),
		"care_hut": func(_q): return s.get_site(care), "care_bed": func(_x): return []}

func _offers(d: Dictionary, k: String) -> bool:
	return (d.why as Array).any(func(w): return w[0] == k and float(w[1]) > 0.0)

func test_resfriado_con_frio_hace_cama_si_la_curandera_queda_lejos() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var far := _built(s, "curandera", Vector3(200, 0, 0))
	var near := _built(s, "curandera", Vector3(0, 0, 9))
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.sick = Sickness.COLD
	var lejos := Decider.choose(p, _care_ctx(s, st, p, hut, far, -3.0))
	assert_false(_offers(lejos, "curarse"), "a 200 m con helada no va: 400 m y la espera al raso no le alcanzan (Elio, Olalla, Hortensia) %s" % str(lejos.why.slice(0, 4)))
	assert_true(_offers(lejos, "guardar_cama"), "hace cama en su casa")
	var cerca := Decider.choose(p, _care_ctx(s, st, p, hut, near, -3.0))
	assert_true(_offers(cerca, "curarse"), "a 9 m, sí va %s" % str(cerca.why.slice(0, 4)))
	p.wounded = true
	p.health = 50.0
	assert_true(_offers(Decider.choose(p, _care_ctx(s, st, p, hut, far, -3.0)), "curarse"), "herido, va siempre")
	p.wounded = false
	p.health = 100.0
	s.get_site(hut).erase("lena")
	var fria := Decider.choose(p, _care_ctx(s, st, p, hut, far, -9.0))
	assert_true(_offers(fria, "curarse"), "con su casa que no calienta (sin leña, −9 °C), va: quedarse no lo salva %s" % str(fria.why.slice(0, 4)))

# ── R-03 (el revisor): en la casa sin fuego, abrigarse no le gana al hambre fuerte ──────────────────────────────────

func test_en_la_casa_sin_fuego_el_hambre_fuerte_le_gana_a_abrigarse() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	_pile(st, "pescado", Vector3(10, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 5.0
	p.needs.saciedad = 5.0
	var ctx := {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": 5.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	var d := Decider.choose(p, ctx)
	assert_eq(String(d.why[0][0]), "comer", "a 5 °C la casa sin leña sube +2 por hora: primero come (antes se encerraba siete horas; %s)" % str(d.why.slice(0, 4)))
	s.store_fuel(hut, "leña", 3)
	var with_fire := Decider.choose(p, ctx)
	assert_eq(String(with_fire.why[0][0]), "abrigarse", "con fuego, calentarse primero, como siempre (%s)" % str(with_fire.why.slice(0, 4)))

func test_en_la_casa_sin_fuego_el_frio_no_corta_ir_a_comer_con_hambre() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var far := _pile(st, "nabo", Vector3(100, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 5.0
	p.needs.saciedad = 5.0
	var sim := _sim(pp, s, st)
	sim.air_c = 5.0
	p.plan = [Plan.go_to(Vector3(98.5, 0, 0), "va a la pila"), Plan.take(far, Vector3(100, 0, 0), "agarra nabos"), Plan.eat("come nabos")]
	p.step = 0
	assert_false(sim._urgent(p), "su casa sin fuego no lo salva y el Decider elige comer: si lo cortara, no pararía nunca")

# ── R-04 (el revisor): las familias, mirando a todos ────────────────────────────────────────────────────────────────

func _couple(pp: People) -> Array:
	var a := _adult(pp)
	var b := _adult(pp)
	a.family = 1
	b.family = 1
	a.partner = b.id
	b.partner = a.id
	return [a, b]

func test_con_frio_la_familia_no_deja_la_casa_con_fuego_de_uno_de_ellos() -> void:
	var s := Sites.new()
	var warm := _built(s, "choza", Vector3(0, 0, 0))
	var cold_h := _built(s, "choza", Vector3(200, 0, 0))
	var work := _built(s, "aserradero", Vector3(205, 0, 12))
	s.store_fuel(warm, "leña", 3)
	var pp := People.new()
	var ab := _couple(pp)
	ab[0].home = cold_h   # el primero, en la fría (lo que miraba la regla)
	ab[1].home = warm     # el segundo, con fuego
	ab[0].job = work
	ab[1].job = work
	Homes.plan(pp.all(), s, Vector3(100, 0, 0), [Vector3(100, 0, 0)], Callable(), INF, true)
	assert_eq(ab[1].home, warm, "con frío, el que vive con fuego no se muda a la casa sin leña (antes miraba solo al primero)")
	assert_eq(ab[0].home, warm, "la familia junta, en la de fuego")

func test_con_frio_la_familia_con_uno_en_la_manta_va_a_la_casa_fria() -> void:
	var s := Sites.new()
	var warm := _built(s, "choza", Vector3(0, 0, 0))
	var cold_h := _built(s, "choza", Vector3(30, 0, 0))
	s.store_fuel(warm, "leña", 3)
	var pp := People.new()
	var ab := _couple(pp)
	ab[0].home = warm
	ab[1].home = -1   # en la manta
	for i in Sites.beds_of(s.get_site(warm)) - 1:   # la casa con fuego, llena: no entran los dos
		var o := _adult(pp)
		o.home = warm
	Homes.plan(pp.all(), s, Vector3(15, 0, 0), [Vector3(15, 0, 0)], Callable(), INF, true)
	assert_eq(ab[1].home, cold_h, "la casa fría abriga más que la manta: la familia se muda junta")
	assert_eq(ab[0].home, cold_h)

# ── R-05 (el revisor): con medio atado, tampoco de lejos ───────────────────────────────────────────────────────────

func test_con_medio_atado_no_sale_a_la_leña_de_lejos() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	_pile(st, "leña", Vector3(220, 0, 0), 20)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	s.get_site(hut)["lena"] = 0.5
	var ctx := {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	var d := Decider.choose(p, ctx)
	assert_false(d.why.any(func(w): return w[0] == "abastecer" and float(w[1]) > 0.0), "con medio atado el frío lo cortaría a la ida (no es la casa en cero): no sale (%s)" % str(d.why.slice(0, 4)))

## R-03 (el segundo revisor): con la sed fuerte, el que va a COMER (con más ganas que tomar) tampoco se corta: el Decider topó
## abrigarse debajo de tomar y comer le gana a los dos; cortado, volvía a elegir comer cada medio segundo.
func test_en_la_casa_sin_fuego_no_corta_comer_con_la_sed_fuerte() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var far := _pile(st, "nabo", Vector3(90, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 10.0
	p.needs.saciedad = 26.0
	p.needs.hidratacion = 20.0
	var sim := _sim(pp, s, st)
	sim.air_c = 5.0
	p.plan = [Plan.go_to(Vector3(88.5, 0, 0), "va a la pila"), Plan.take(far, Vector3(90, 0, 0), "agarra nabos"), Plan.eat("come nabos")]
	p.step = 0
	assert_false(sim._urgent(p), "con la sed en 20 el Decider no pone abrigarse arriba: no se corta")

# ── R-08 (opción B, el usuario, 9-dic): con helada, vuelve con el calor justo y no elige lo que no le deja volver ──────

func _r08_ctx(s: Sites, st: Stocks, p: Person, hut: int, air: float, extra: Dictionary = {}) -> Dictionary:
	var c := {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": 1, "now": 34.0,
		"home": s.get_site(hut), "air": air, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	c.merge(extra, true)
	return c

func test_lejos_con_helada_vuelve_cuando_el_calor_le_alcanza_justo() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Vector3(150, 0, 0))
	p.home = hut
	p.needs.calor = 60.0
	var sim := _sim(pp, s, st)
	sim.air_c = -3.0
	p.plan = [Plan.wait(30.0, "trabaja")]
	p.step = 0
	assert_true(sim._freezing(p), "con 60 a 150 m y −3 °C llegaría con ~1: tiene que volver ya (antes seguía hasta 15 y se helaba volviendo)")
	assert_true(sim._urgent(p), "y el frío corta lo que hace")
	var d := Decider.choose(p, _r08_ctx(s, st, p, hut, -3.0))
	assert_eq(String(d.why[0][0]), "abrigarse", "el Decider dice lo mismo: si no, cortaba y volvía a elegir (%s)" % str(d.why.slice(0, 3)))
	p.needs.calor = 95.0
	assert_false(sim._freezing(p), "con 95, le alcanza: sigue")
	p.position = Sites.door_of(s.get_site(hut))
	p.needs.calor = 60.0
	assert_false(sim._freezing(p), "en su puerta, con 60, nada")

func test_el_peon_no_elige_lo_que_no_le_deja_volver() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var st := Stocks.new()
	st.setup([])
	var h := Harvest.new()
	h.build({"mata_bayas": [Transform3D(Basis(), Vector3(160, 0, 0))]})
	h.mark([0], true)
	_pile(st, "bayas", Vector3(10, 0, 0), 1)   # adonde lleva lo cosechado (el plan la necesita)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 90.0
	var frost := Decider.choose(p, _r08_ctx(s, st, p, hut, -3.0, {"harvest": h}))
	assert_false(_offers(frost, "cosechar"), "a 160 m con helada no vuelve: no va (iría, daría la vuelta a mitad y nada) %s" % str(frost.why.slice(0, 4)))
	var mild := Decider.choose(p, _r08_ctx(s, st, p, hut, 10.0, {"harvest": h}))
	assert_true(_offers(mild, "cosechar"), "sin helada, va como siempre %s" % str(mild.why.slice(0, 4)))

func test_con_helada_no_va_al_puesto_del_que_no_volveria_y_avisa() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var job := _built(s, "aserradero", Vector3(160, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.job = job
	p.needs.calor = 90.0
	var frost := Decider.choose(p, _r08_ctx(s, st, p, hut, -3.0, {"job": s.get_site(job)}))
	assert_false(_offers(frost, "oficio") or _offers(frost, "puesto"), "con helada no va a un puesto a 160 m (%s)" % str(frost.why.slice(0, 4)))
	assert_eq(String(frost.frio_puesto), "aserradero", "y lo dice, para el aviso")
	var mild := Decider.choose(p, _r08_ctx(s, st, p, hut, 10.0, {"job": s.get_site(job)}))
	assert_true(_offers(mild, "oficio") or _offers(mild, "puesto"), "sin helada, va (%s)" % str(mild.why.slice(0, 4)))
	assert_eq(String(mild.frio_puesto), "")

## R-01 (el segundo revisor): la pila a 4 m pero su casa a 150 m: si come, no le alcanza para volver. Primero a calentarse.
func test_helado_no_sigue_a_comer_si_despues_no_vuelve() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(-150, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var st := Stocks.new()
	st.setup([])
	var near := _pile(st, "pescado", Vector3(6, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Vector3(2, 0, 0))
	p.home = hut
	p.needs.calor = 14.0
	p.needs.saciedad = 15.0
	var sim := _sim(pp, s, st)
	sim.air_c = -1.0
	p.plan = [Plan.go_to(Vector3(4.5, 0, 0), "va a la pila"), Plan.take(near, Vector3(6, 0, 0), "agarra pescado"), Plan.eat("come pescado")]
	p.step = 0
	assert_true(sim._urgent(p), "comería con ~2 de calor a 155 m de su casa: el frío lo corta")

## R-08 (el revisor): el que termina el turno por frío en su puesto no es "no va": ese aviso, no.
func test_al_terminar_el_turno_por_frio_no_avisa_que_no_va() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	var job := _built(s, "aserradero", Vector3(60, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Vector3(60, 0, 3))
	p.home = hut
	p.job = job
	p.needs.calor = 35.0
	var d := Decider.choose(p, _r08_ctx(s, st, p, hut, -3.0, {"job": s.get_site(job)}))
	assert_eq(String(d.why[0][0]), "abrigarse", "en su puesto, con el calor justo: a casa (%s)" % str(d.why.slice(0, 3)))
	assert_eq(String(d.frio_puesto), "", "trabajó: no se avisa que no va")

## R-08 (el revisor): el acarreo pasa por la pila. La obra a 15 m de su casa y la madera a 160 m: con helada, no.
func test_con_helada_no_acarrea_de_una_pila_de_la_que_no_volveria() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	s.store_fuel(hut, "leña", 3)
	s.place("choza", Vector3(0, 0, 15))   # la obra, al lado de su casa
	var st := Stocks.new()
	st.setup([])
	_pile(st, "madera", Vector3(160, 0, 0), 10)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 85.0
	var mild := Decider.choose(p, _r08_ctx(s, st, p, hut, 10.0))
	assert_true(_offers(mild, "acarrear"), "sin helada lleva la madera (%s)" % str(mild.why.slice(0, 4)))
	var frost := Decider.choose(p, _r08_ctx(s, st, p, hut, -3.0))
	assert_false(_offers(frost, "acarrear"), "con helada, 320 m de ida y vuelta por la pila: no (%s)" % str(frost.why.slice(0, 4)))
