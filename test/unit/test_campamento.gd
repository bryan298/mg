extends GutTest
## El paso 8.1 (docs/ALDEANOS.md, 5.1): el campamento del arranque como Manor Lords (carpas,
## pilas de lo salvado, el pozo viejo), las raciones contadas con reservas, las necesidades
## (hambre, sed, descanso) y lo que la gente decide con ellas.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _camp_piles() -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS:
		var c := t.spawn + Vector3(6.0, 0.0, -3.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

func _sim(pp: People, with_camp: bool = true) -> PeopleSim:
	var s := PeopleSim.new()
	s.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	s.sync_paths = true
	s.setup(pp, null, RID(), t.spawn)
	if with_camp:
		s.stocks = Stocks.new()
		s.stocks.setup(_camp_piles())
		s.water = [{"uso": t.spawn + Vector3(-8, 0, 0), "mira": t.spawn + Vector3(-10, 0, 0), "nombre": "del pozo"}]
		s.tents = [t.spawn + Vector3(0, 0, 9), t.spawn + Vector3(0, 0, -9)]
	add_child_autofree(s)
	return s

func _person(pp: People, sat := 100.0, thirst := 100.0, rest := 100.0) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = t.spawn
	p.needs = {"saciedad": sat, "hidratacion": thirst, "descanso": rest}
	return p

func _carried(pp: People) -> int:
	var n := 0
	for p in pp.all(): n += 1 if p.carry != "" else 0
	return n

# ── El campamento ────────────────────────────────────────────────────────────

func test_el_campamento_sale_igual_de_la_misma_semilla() -> void:
	var a := CampPlanner.plan(t, 1234)
	var b := CampPlanner.plan(t, 1234)
	assert_eq(a.carpas.size(), PeopleBalance.CAMP_TENTS)
	for i in a.carpas.size(): assert_eq(a.carpas[i].xf, b.carpas[i].xf)
	for i in a.pilas.size(): assert_eq(a.pilas[i].xf, b.pilas[i].xf)
	assert_eq(a.pozo.xf, b.pozo.xf)

func test_carpas_y_pilas_en_tierra_mirando_al_centro() -> void:
	var c := CampPlanner.plan(t, 1234)
	var center := Vector2(t.spawn.x, t.spawn.z)
	for tent in c.carpas:
		var o: Vector3 = tent.xf.origin
		assert_false(t.is_water(o.x, o.z), "carpa en tierra")
		assert_lt(Vector2(tent.puerta.x, tent.puerta.z).distance_to(center), Vector2(o.x, o.z).distance_to(center), "la entrada mira al centro")
		assert_gt((tent.xf.basis.z as Vector3).dot((t.spawn - o).normalized()), 0.8, "el frente del modelo (+Z) mira al centro")
	assert_eq(c.pilas.size(), PeopleBalance.camp_kinds(PeopleBalance.FOODS).size() + PeopleBalance.camp_kinds(PeopleBalance.ITEMS).size(), "una pila por comida y por cosa (las que van al campamento)")
	assert_eq(c.pilas.size(), 7, "las siete de siempre: las partidas guardadas cargan el mismo campamento")
	for pl in c.pilas:
		var o: Vector3 = pl.xf.origin
		assert_lt(Vector2(pl.uso.x, pl.uso.z).distance_to(center), Vector2(o.x, o.z).distance_to(center))
	assert_eq(c.obstacles.size(), c.carpas.size() + c.pilas.size() + 1, "carpas, pilas y pozo se rodean")

func test_el_pozo_va_al_agua_dulce() -> void:
	var c := CampPlanner.plan(t, 1234)
	assert_false(c.pozo.is_empty(), "hay pozo")
	var o: Vector3 = c.pozo.xf.origin
	var d := Vector2(o.x, o.z).distance_to(Vector2(t.spawn.x, t.spawn.z))
	assert_between(d, CampPlanner.WELL_RING.x - 0.5, CampPlanner.WELL_RING.y + 0.5)
	assert_lt(c.pozo.sal, SoilPlanner.BRACKISH, "agua dulce, no salobre")
	assert_false(t.is_water(o.x, o.z))
	# Es el mejor del anillo: ningún otro lugar con más agua y menos sal
	var site := CampPlanner.well_site(t, t.spawn)
	assert_almost_eq(float(site.agua), float(c.pozo.agua), 0.0001)

# ── Las raciones ─────────────────────────────────────────────────────────────

func test_dos_no_van_por_la_misma_racion() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	st.piles[2].n = 1
	assert_true(st.reserve(2, 10), "el primero la reserva")
	assert_false(st.reserve(2, 11), "el segundo ya no")
	assert_eq(st.free_of(2), 0)
	assert_eq(st.take(2, 11), "", "sin reserva y sin libres, no agarra")
	st.release(10)
	assert_true(st.reserve(2, 11), "soltada, la toma otro")
	assert_eq(st.take(2, 11), st.piles[2].tipo)
	assert_eq(st.piles[2].n, 0)

func test_nada_se_crea_ni_se_pierde() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	var start := st.total()
	assert_eq(start, 255, "lo salvado del naufragio (medio año de juego, como Farthest Frontier normal: 5-dic)")
	var kind := st.take(0, 1)
	assert_eq(st.total(), start - 1)
	st.put_back(kind)
	assert_eq(st.total(), start, "lo que vuelve a la pila")
	st.take(1, 2)
	st.mark_eaten(st.piles[1].tipo)
	assert_eq(st.total() + st.eaten_total() + st.spoiled_total(), start)

func test_avisa_cuando_se_acaba_la_comida() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	assert_eq(st.warning(8), "", "con 150 raciones, nada que avisar")
	for pl in st.piles: pl.n = 0
	st.piles[0].n = 20
	assert_string_contains(st.warning(8), "Queda comida para")
	st.piles[0].n = 0
	assert_string_contains(st.warning(8), "Se acabó")

func test_las_provisiones_se_guardan() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	st.take(0, 1)
	st.mark_eaten(st.piles[0].tipo)
	var q := Stocks.new()
	q.setup(_camp_piles())
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": st.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	assert_eq(q.total(), st.total())
	assert_eq(q.eaten_total(), 1)

# ── Las necesidades ──────────────────────────────────────────────────────────

func test_las_necesidades_bajan_con_las_horas() -> void:
	var p := Person.new()
	Needs.start(p)
	var s0 := Needs.value(p, Needs.SATIETY)
	Needs.tick(p, 10.0, false, false)
	assert_almost_eq(Needs.value(p, Needs.SATIETY), s0 - PeopleBalance.SATIETY_PER_HOUR * 10.0, 0.01)
	var q := Person.new()
	Needs.start(q)
	Needs.tick(q, 10.0, true, false)
	assert_lt(Needs.value(q, Needs.SATIETY), Needs.value(p, Needs.SATIETY), "caminando, más hambre")
	var r0 := Needs.value(q, Needs.REST)
	Needs.tick(q, 2.0, false, true)
	assert_gt(Needs.value(q, Needs.REST), r0, "durmiendo descansa")
	assert_eq(Needs.value(Person.new(), Needs.THIRST), 100.0, "sin datos, lleno")

func test_sin_comer_se_pierde_vida_y_comido_se_cura() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 0.0, "hidratacion": 80.0}
	assert_eq(Needs.harm(p, 1.0), {"hambre": PeopleBalance.STARVE_PER_HOUR})
	assert_eq(Needs.heal_per_hour(p, false), 0.0, "con hambre no se cura")
	p.needs = {"saciedad": 80.0, "hidratacion": 80.0}
	assert_eq(Needs.harm(p, 1.0), {})
	assert_gt(Needs.heal_per_hour(p, true), Needs.heal_per_hour(p, false), "durmiendo, más rápido")

func test_cada_comida_es_distinta() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 30.0, "hidratacion": 50.0}
	Needs.eat(p, "pescado")
	assert_eq(Needs.value(p, Needs.SATIETY), 75.0)
	assert_eq(Needs.value(p, Needs.THIRST), 42.0, "el pescado salado da sed")
	Needs.eat(p, "manzanas")
	assert_eq(Needs.value(p, Needs.THIRST), 48.0, "las manzanas tienen agua")

func test_elige_la_que_menos_comio() -> void:
	assert_eq(Needs.preferred_food(["galleta", "galleta", "pescado"], ["galleta", "pescado", "queso"]), "queso")
	assert_eq(Needs.preferred_food(["queso"], ["queso"]), "queso", "si es lo único, eso")
	assert_eq(Needs.preferred_food([], []), "")
	assert_eq(Needs.preferred_food([], ["galleta", "queso"], {"galleta": 30, "queso": 2}), "queso", "si empatan, la que antes se pudre (11c)")
	assert_eq(Needs.preferred_food([], ["galleta", "pescado_fresco"], {"galleta": 30, "pescado_fresco": 1}), "pescado_fresco", "el pescado fresco antes que la galleta")
	assert_gt(Needs.variety(["galleta", "pescado", "queso", "manzanas"]), Needs.variety(["galleta", "galleta", "galleta", "galleta"]))
	var p := Person.new()
	p.meals.assign(["galleta", "pescado", "queso", "manzanas"])
	var q := Person.new()
	q.meals.assign(["galleta", "galleta", "galleta", "galleta"])
	assert_gt(Needs.mood(p), Needs.mood(q), "la variedad suma ánimo")

# ── Lo que decide ───────────────────────────────────────────────────────────

func _ctx(st: Stocks, hour: float) -> Dictionary:
	return {"hour": hour, "camp": t.spawn, "from": t.spawn, "stocks": st, "water": [{"uso": t.spawn + Vector3(-8, 0, 0), "mira": t.spawn + Vector3(-10, 0, 0), "nombre": "del pozo"}], "tent": t.spawn + Vector3(0, 0, 9)}

func test_con_hambre_va_a_comer_y_reserva() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	var p := Person.new()
	p.needs = {"saciedad": 20.0, "hidratacion": 90.0, "descanso": 90.0}
	var d := Decider.choose(p, _ctx(st, 10.0))
	assert_eq(d.why[0][0], "comer")
	assert_gte(d.reserve, 0, "reserva una ración")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "comer"])
	p.needs = {"saciedad": 95.0, "hidratacion": 95.0, "descanso": 90.0}
	assert_ne(Decider.choose(p, _ctx(st, 10.0)).why[0][0], "comer", "lleno, no")

func test_sin_comida_no_va_a_buscarla() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	for pl in st.piles: pl.n = 0
	var p := Person.new()
	p.needs = {"saciedad": 5.0, "hidratacion": 90.0, "descanso": 90.0}
	var d := Decider.choose(p, _ctx(st, 10.0))
	assert_ne(d.why[0][0], "comer")
	assert_eq(d.reserve, -1)

func test_con_sed_al_pozo_y_de_noche_a_la_carpa() -> void:
	var st := Stocks.new()
	st.setup(_camp_piles())
	var p := Person.new()
	p.needs = {"saciedad": 90.0, "hidratacion": 30.0, "descanso": 90.0}
	var d := Decider.choose(p, _ctx(st, 10.0))
	assert_eq(d.why[0][0], "beber")
	assert_eq(d.plan[1].k, "beber")
	p.needs = {"saciedad": 90.0, "hidratacion": 90.0, "descanso": 60.0}
	assert_eq(Decider.choose(p, _ctx(st, 21.0)).plan[1].k, "dormir")
	var no_tent := _ctx(st, 21.0)
	no_tent.erase("tent")
	assert_eq(Decider.choose(p, no_tent).why[0][0], "campamento", "sin carpa, en el campamento")

func test_a_la_hora_de_comer_dan_ganas() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 60.0}
	assert_gt(Decider.eat_score(p, 12.5), Decider.eat_score(p, 10.0))
	assert_gt(Decider.eat_score(p, 12.5), 0.5, "a mediodía, más que esperar")
	assert_gt(Decider.eat_score(p, 18.0), 0.5, "se cena antes de que oscurezca")

func test_de_noche_solo_lo_que_despertaria() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 30.0, "hidratacion": 20.0, "descanso": 50.0}
	assert_eq(Decider.eat_score(p, 23.0), 0.0, "con hambre de noche: a dormir, se come de mañana")
	assert_eq(Decider.drink_score(p, 23.0), 0.0)
	p.needs = {"saciedad": 5.0, "hidratacion": 5.0, "descanso": 50.0}
	assert_gt(Decider.drink_score(p, 23.0), Decider.sleep_score(p, 23.0), "la sed que despierta, sí")
	p.needs = {"saciedad": 90.0, "hidratacion": 75.0}
	assert_gt(Decider.drink_score(p, 19.0), Decider.drink_score(p, 15.0), "antes de acostarse, un trago")

func test_se_despierta_de_dia_descansado_o_con_sed() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 80.0, "hidratacion": 80.0, "descanso": 90.0}
	assert_false(Decider.wakes(p, 23.0, true, true), "de noche duerme")
	assert_true(Decider.wakes(p, 7.0, true, true), "de día, descansado")
	p.needs.hidratacion = 5.0
	assert_true(Decider.wakes(p, 23.0, true, true), "la sed fuerte despierta")
	assert_false(Decider.wakes(p, 23.0, true, false), "si no hay agua, no")

func test_no_se_acuesta_y_se_levanta_en_el_acto() -> void:
	# Lo que lo despierta y lo que lo manda a la carpa son la misma regla, para cada rasgo y hora
	for traits in [[], ["madrugador"], ["noctambulo"]]:
		for rest in [10.0, 50.0, 80.0, 90.0, 100.0]:
			for k in 48:
				var hour := k * 0.5
				var p := Person.new()
				p.traits.assign(traits)
				p.needs = {"saciedad": 80.0, "hidratacion": 80.0, "descanso": rest}
				if Decider.sleep_score(p, hour) > 0.3:
					assert_false(Decider.wakes(p, hour, true, true), "%s, descanso %d, a las %.1f" % [str(traits), rest, hour])

func test_a_la_carpa_con_la_ultima_luz() -> void:
	var p := Person.new()
	p.needs = {"descanso": 40.0}
	assert_gt(Decider.sleep_score(p, 19.6), 0.9, "se acuesta antes del anochecer")
	assert_eq(Decider.sleep_score(p, 15.0), 0.0)
	p.traits.assign(["noctambulo"])
	assert_lt(Decider.sleep_score(p, 21.0), 0.3, "el noctámbulo, más tarde")

# ── En el bucle ─────────────────────────────────────────────────────────────

func test_va_agarra_y_come_sin_perder_nada() -> void:
	var pp := People.new()
	var p := _person(pp, 30.0)   # con hambre, pero no fuerte: con la fuerte va a lo más cerca (las reglas vigiladas, 5-dic)
	var s := _sim(pp)
	Clock.hour = 10.0
	var start := s.stocks.total()
	for f in 900:   # 30 s: ir, agarrar, sentarse y comer
		s.step(1.0 / 30.0)
		assert_eq(s.stocks.total() + s.stocks.eaten_total() + s.stocks.spoiled_total() + (s.sites.stored_food() if s.sites else 0) + _carried(pp), start, "nada se crea ni se pierde")
		if s.stocks.eaten_total() > 0: break
	assert_eq(s.stocks.eaten_total(), 1, "comió una ración")
	assert_eq(p.meals.size(), 1)
	assert_eq(p.meals[0], "manzanas", "a igual variedad, lo que antes se pudre (11c)")
	assert_gt(Needs.value(p, Needs.SATIETY), 30.0 + float(PeopleBalance.FOODS[p.meals[0]].sacia) - 8.0, "lo que sacia lo que comió (menos lo que bajó caminando)")
	assert_eq(p.carry, "")

func test_interrumpido_con_la_racion_vuelve_a_la_pila() -> void:
	var pp := People.new()
	var p := _person(pp, 20.0)
	var s := _sim(pp)
	Clock.hour = 10.0
	var start := s.stocks.total()
	for f in 600:
		s.step(1.0 / 30.0)
		if p.carry != "": break
	assert_ne(p.carry, "", "agarró")
	assert_eq(s.stocks.total(), start - 1)
	s.interrupt(p)
	assert_eq(p.carry, "")
	assert_eq(s.stocks.total(), start, "volvió a la pila")
	assert_eq(s.stocks.reserved_by(p.id), -1)

func test_la_ultima_racion_es_de_uno_solo() -> void:
	var pp := People.new()
	var a := _person(pp, 15.0)
	var b := _person(pp, 15.0)
	var s := _sim(pp)
	for pl in s.stocks.piles: pl.n = 0
	s.stocks.piles[0].n = 1
	Clock.hour = 10.0
	for f in 1200: s.step(1.0 / 30.0)
	assert_eq(s.stocks.eaten_total(), 1, "una sola ración, la come uno")
	assert_eq(s.stocks.total(), 0)
	assert_true(Needs.value(a, Needs.SATIETY) > 40.0 or Needs.value(b, Needs.SATIETY) > 40.0)

func test_de_hambre_se_muere_sin_barrita() -> void:
	var pp := People.new()
	var p := _person(pp, 0.0, 100.0)
	var s := _sim(pp)
	for pl in s.stocks.piles: pl.n = 0   # no queda nada
	p.health = 3.0
	var died := []
	var cb := func(id, n, c): died.append(c)
	Events.person_died.connect(cb)
	Clock.hour = 10.0
	var saw_bar := false
	for f in 200:   # 200 s de juego: 10 horas
		s.step(1.0)
		if pp.get_person(p.id) != null and HealthBars.visible_for(p.combat_left, HealthBars.COMBAT): saw_bar = true
		if not died.is_empty(): break
	Events.person_died.disconnect(cb)
	assert_eq(died, ["hambre"], "murió de hambre")
	assert_false(saw_bar, "el hambre no muestra la barrita")

func test_duerme_en_su_carpa_y_se_levanta_con_el_dia() -> void:
	var pp := People.new()
	var p := _person(pp, 90.0, 90.0, 40.0)
	var s := _sim(pp)
	Clock.hour = 21.0
	for f in 900: s.step(1.0 / 30.0)
	assert_true(p.hidden(), "adentro de la carpa")
	assert_almost_eq(Vector2(p.position.x, p.position.z).distance_to(Vector2(s.tents[0].x, s.tents[0].z)), 0.0, 1.0)
	p.needs.descanso = 95.0
	Clock.hour = 7.0
	s.step(0.1)
	s.step(0.1)
	assert_false(p.hidden(), "de día y descansado, sale")

func test_lo_que_tiene_en_la_mano_y_lo_que_comio_se_guarda() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 33.5, "hidratacion": 12.0, "descanso": 70.0}
	p.meals.assign(["queso", "pescado"])
	p.carry = "galleta"
	var q := Person.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": p.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	assert_eq(q.needs.saciedad, 33.5)
	assert_eq(q.meals, p.meals)
	assert_eq(q.carry, "galleta")
	q.load_state({"comidas": ["veneno", "queso"], "lleva": "roca_lunar", "necesidades": {"saciedad": 900}})
	assert_eq(q.meals, ["queso"] as Array[String], "lo que no es comida no entra")
	assert_eq(q.carry, "")
	assert_eq(q.needs.saciedad, 100.0)

## En el pozo caben ocho en ronda (pulido del 3-dic): a la mañana iban los ocho juntos y se
## encimaban del mismo lado. El primer lugar es el de adelante, y ninguno queda pegado a otro.
func test_al_pozo_van_en_ronda_sin_encimarse() -> void:
	var well := Vector3(50, 0, 50)
	var front := Vector3(50, 0, 51.9)
	var spots := Decider.around(well, 1.9, front, 8)
	assert_eq(spots.size(), 8)
	assert_almost_eq((spots[0] as Vector3).distance_to(front), 0.0, 0.01, "primero el de adelante")
	for i in spots.size():
		assert_almost_eq(Vector2(spots[i].x - 50.0, spots[i].z - 50.0).length(), 1.9, 0.01)
		for j in range(i + 1, spots.size()):
			assert_true((spots[i] as Vector3).distance_to(spots[j]) >= PeopleBalance.PERSONAL_SPACE, "nadie pegado a otro")
	# Ocho que deciden uno detrás de otro eligen ocho lugares distintos
	var taken: Array = []
	for k in 8: taken.append(Decider.free_spot(spots, taken))
	for i in taken.size():
		for j in range(i + 1, taken.size()):
			assert_true((taken[i] as Vector3).distance_to(taken[j]) > 1.0)
	# Y en una pila caben nueve en dos filas
	assert_eq(Decider.beside(Vector3(0, 0, 1.6), Vector3.ZERO).size(), 9)
