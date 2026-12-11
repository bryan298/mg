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
	for p in pp.all(): n += (p.carry_n if PeopleBalance.FOODS.has(p.carry) else 1) if p.carry != "" else 0   # para comer puede llevar dos o tres (6-dic)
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
	assert_eq(c.obstacles.size(), c.pilas.size() + 1, "pilas y pozo se rodean; el lugar de las mantas no (sin carpas, 8-dic)")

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
	p.needs = {"saciedad": 90.0, "hidratacion": 90.0, "descanso": PeopleBalance.SLEEP_AT - 5.0}   # cansado (la hora ya no manda, 7-dic)
	assert_eq(Decider.choose(p, _ctx(st, 21.0)).plan[1].k, "dormir")
	var no_tent := _ctx(st, 21.0)
	no_tent.erase("tent")
	var nap := Decider.choose(p, no_tent)
	assert_eq(nap.why[0][0], "dormir", "sin carpa y cansado, duerme donde está (7-dic)")
	assert_true(nap.plan[0].get("suelo", false), "en el suelo")

func test_a_la_hora_de_comer_dan_ganas() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 60.0}
	assert_gt(Decider.eat_score(p, 12.5), Decider.eat_score(p, 10.0))
	assert_gt(Decider.eat_score(p, 12.5), 0.5, "a mediodía, más que esperar")
	assert_gt(Decider.eat_score(p, 18.0), 0.5, "se cena antes de que oscurezca")

func test_de_noche_como_de_dia() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 30.0, "hidratacion": 30.0, "descanso": 50.0}
	assert_eq(Decider.eat_score(p, 23.0), Decider.eat_score(p, 15.0), "la noche es solo visual (7-dic): con hambre de noche, come")
	assert_eq(Decider.drink_score(p, 23.0), Decider.drink_score(p, 15.0))
	# Despierto de noche con hambre o sed fuertes (por debajo de URGENT), come o toma antes de acostarse (la auditoría
	# del 7-dic: el cazador terminó de carnear a las 22 con 15 de comida, se fue a la carpa sin comer y llegó en 0)
	p.needs = {"saciedad": 15.0, "hidratacion": 20.0, "descanso": 30.0}
	assert_gt(Decider.eat_score(p, 22.5), Decider.sleep_score(p), "con 15 de comida, primero come")
	assert_gt(Decider.drink_score(p, 22.5), 0.0, "con 20 de agua, toma")
	p.needs = {"saciedad": 5.0, "hidratacion": 5.0, "descanso": 50.0}
	assert_gt(Decider.drink_score(p, 23.0), Decider.sleep_score(p), "la sed que despierta, sí")
	p.needs = {"saciedad": 90.0, "hidratacion": 75.0}
	assert_gt(Decider.drink_score(p, 19.0), Decider.drink_score(p, 15.0), "antes de acostarse, un trago")

func test_se_despierta_descansado_o_con_sed() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 80.0, "hidratacion": 80.0, "descanso": 90.0}
	assert_true(Decider.wakes(p, true, true), "descansado, se levanta a cualquier hora (7-dic)")
	p.needs.descanso = 50.0
	assert_false(Decider.wakes(p, true, true), "cansado sigue durmiendo")
	p.needs.hidratacion = 5.0   # (cansado: solo lo despierta la sed)
	assert_true(Decider.wakes(p, true, true), "la sed fuerte despierta")
	assert_false(Decider.wakes(p, true, false), "si no hay agua, no")

func test_no_se_acuesta_y_se_levanta_en_el_acto() -> void:
	# Lo que lo despierta y lo que lo manda a dormir son la misma regla, para cada rasgo
	for traits in [[], ["madrugador"], ["noctambulo"]]:
		for rest in [10.0, 50.0, 80.0, 90.0, 100.0]:
			var p := Person.new()
			p.traits.assign(traits)
			p.needs = {"saciedad": 80.0, "hidratacion": 80.0, "descanso": rest}
			if Decider.sleep_score(p) > 0.3:
				assert_false(Decider.wakes(p, true, true), "%s, descanso %d" % [str(traits), rest])

## Se duerme por el descanso, no por la hora (la noche es solo visual, 7-dic, como en Manor Lords y Farthest Frontier).
func test_duerme_cuando_esta_cansado_a_cualquier_hora() -> void:
	var p := Person.new()
	p.needs = {"descanso": 40.0}
	assert_eq(Decider.sleep_score(p), 0.0, "de noche y sin cansancio: sigue")
	p.needs.descanso = PeopleBalance.SLEEP_AT - 1.0
	assert_gt(Decider.sleep_score(p), 0.9, "cansado: a dormir, aunque sea de día")
	p.traits.assign(["noctambulo"])
	assert_eq(Decider.sleep_score(p), 0.0, "el noctámbulo aguanta un poco más")

# ── En el bucle ─────────────────────────────────────────────────────────────

func test_va_agarra_y_come_sin_perder_nada() -> void:
	var pp := People.new()
	var p := _person(pp, 30.0)   # con hambre, pero no fuerte: con la fuerte va a lo más cerca (las reglas vigiladas, 5-dic)
	var s := _sim(pp)
	Clock.hour = 10.0
	var start := s.stocks.total()
	for f in 1800:   # 60 s: ir, agarrar, sentarse y comer hasta llenarse (6-dic: una ración o más de una sentada)
		s.step(1.0 / 30.0)
		assert_eq(s.stocks.total() + s.stocks.eaten_total() + s.stocks.spoiled_total() + (s.sites.stored_food() if s.sites else 0) + _carried(pp), start, "nada se crea ni se pierde")
		if s.stocks.eaten_total() > 0 and p.carry == "": break
	assert_between(s.stocks.eaten_total(), 2, PeopleBalance.MEAL_MAX, "con 30 y manzanas (25) no se llena con una: agarra dos de la misma pila")
	assert_eq(p.meals.size(), 1, "una sentada, una comida para la variedad")
	assert_eq(p.meals[0], "manzanas", "a igual variedad, lo que antes se pudre (11c)")
	var fed := float(PeopleBalance.FOODS[p.meals[0]].sacia) * s.stocks.eaten_total()
	assert_gt(Needs.value(p, Needs.SATIETY), minf(30.0 + fed - 8.0, 92.0), "lo que sacia lo que comió (menos lo que bajó caminando)")
	assert_true(Needs.value(p, Needs.SATIETY) >= PeopleBalance.MEAL_FULL - 5.0 or s.stocks.eaten_total() == PeopleBalance.MEAL_MAX, "hasta llenarse (menos lo que baja mientras come)")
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
	assert_eq(s.stocks.total(), start - p.carry_n, "las que agarró para llenarse (6-dic)")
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

func test_duerme_en_su_carpa_y_se_levanta_descansado() -> void:
	var pp := People.new()
	var p := _person(pp, 90.0, 90.0, PeopleBalance.SLEEP_AT - 5.0)   # cansado: la hora ya no manda (7-dic); la carpa, a mano
	var s := _sim(pp)
	Clock.hour = 21.0
	for f in 900: s.step(1.0 / 30.0)
	assert_false(p.hidden(), "duerme al raso, a la vista, sobre su manta")
	assert_almost_eq(Vector2(p.position.x, p.position.z).distance_to(Vector2(s.tents[0].x, s.tents[0].z)), 0.0, 1.0)
	p.needs.descanso = 95.0
	Clock.hour = 23.0
	s.step(0.1)
	s.step(0.1)
	assert_false(p.hidden(), "descansado, sale (aunque sea de noche)")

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

## Tomar hasta llenarse (6-dic, decisión del usuario): con poca agua, dos tragos de una vez; con bastante, uno.
func test_toma_hasta_llenarse() -> void:
	assert_eq(PeopleBalance.THIRST_PER_HOUR, 3.0, "la sed baja 3 por hora (era 4)")
	for start in [10.0, 40.0]:
		var pp := People.new()
		var p := _person(pp, 100.0)
		p.needs["hidratacion"] = start
		var s := _sim(pp)
		Clock.hour = 10.0
		var d0: int = int(s.stats.drinks)
		for f in 1800:
			s.step(1.0 / 30.0)
			if int(s.stats.drinks) > d0 and String(p.current_step().get("k", "")) != "beber": break
		var sips: int = int(s.stats.drinks) - d0
		if start < PeopleBalance.DRINK_FULL - PeopleBalance.DRINK: assert_eq(sips, PeopleBalance.DRINK_MAX, "con %d, dos tragos" % int(start))
		else: assert_eq(sips, 1, "con %d, uno alcanza" % int(start))
		assert_gt(Needs.value(p, Needs.THIRST), PeopleBalance.DRINK_FULL - 5.0)

## Con la presa al hombro el hambre fuerte no le corta el viaje a la mesa si le alcanza para llegar y carnear; si
## la mesa queda lejos, la suelta a tiempo para ir a comer (la auditoría del cazador, 6-dic: soltaba el ciervo a 10 m
## de la mesa y no carneaba; y con el ciervo a 82 m siguió hasta quedarse sin comida, de noche, y perdió vida).
func test_con_la_presa_al_hombro_sigue_si_le_alcanza() -> void:
	var pp := People.new()
	var p := _person(pp, 30.0, 80.0)
	var s := _sim(pp)
	if s.sites == null: s.sites = Sites.new()
	var lodge := s.sites.place("cazador", t.spawn + Vector3(12, 0, 0))
	s.sites.get_site(lodge).estado = "lista"
	Clock.hour = 14.0
	var table: Vector3 = Hunting.butcher_spot(s.sites.get_site(lodge))
	p.plan = [Plan.go_to(table, "lleva la cierva a la cabaña"), Plan.butcher(lodge, 7, table, "carnea la cierva")]   # como el plan del cazador
	p.step = 0
	p.carry = "presa_cierva"
	p.speed = 1.0
	p.position = table + Vector3(10, 0, 0)
	assert_lt(Needs.value(p, Needs.SATIETY), PeopleBalance.URGENT + 10.0)
	p.needs["saciedad"] = 24.0
	assert_false(s._urgent(p), "con 24 y la mesa a 10 m llega y carnea: sigue")
	p.position = table + Vector3(150, 0, 0)
	assert_true(s._urgent(p), "con la mesa a 150 m no le alcanza: la suelta ahora y va a comer")
	s._urgent_cut.clear()   # el corte es una vez por hora: el de arriba ya lo usó
	p.position = table + Vector3(10, 0, 0)
	p.needs["saciedad"] = Hunting.KEEP_CARRYING_TO - 1.0
	assert_true(s._urgent(p), "con hambre grave, aunque la mesa esté cerca")
	s._urgent_cut.clear()
	# De noche carnear dura más horas de juego (45 s son 5 horas): con 24 y la mesa al lado, de día le alcanza y de
	# noche no (el revisor de la auditoría)
	p.position = table + Vector3(2, 0, 0)
	p.needs["saciedad"] = 24.0
	Clock.hour = 14.0
	assert_false(s._urgent(p), "de día, con 24 y la mesa al lado: sigue")
	Clock.hour = 21.0
	assert_false(s._urgent(p), "de noche, igual que de día (la noche es solo visual, 7-dic)")
	Clock.hour = 14.0
	s._urgent_cut.clear()
	p.needs["saciedad"] = 24.0
	p.carry = ""
	assert_true(s._urgent(p), "sin la presa, el hambre fuerte corta como siempre")

## Cuántas raciones agarra para llenarse de una sentada (6-dic): todas juntas en la pila, nunca de lejos; y la
## sentada cuenta una vez para la variedad (el revisor: tres manzanas llenaban la memoria de repetidas).
func test_agarra_las_que_lo_llenan_y_cuentan_una_vez() -> void:
	assert_eq(PeopleSim.meal_portions(30.0, "manzanas"), 2, "30 + 25 = 55; con dos, 80")
	assert_eq(PeopleSim.meal_portions(10.0, "bayas"), 3, "nunca más de tres")
	assert_eq(PeopleSim.meal_portions(60.0, "carne"), 1, "con una ya pasa de 75")
	var pp := People.new()
	var p := _person(pp, 20.0)
	var s := _sim(pp)
	Clock.hour = 10.0
	var saw := 0
	for f in 2400:
		s.step(1.0 / 30.0)
		if String(p.current_step().get("k", "")) == "comer": saw = maxi(saw, p.carry_n)
		if s.stocks.eaten_total() > 0 and p.carry == "": break
	assert_gt(saw, 1, "las agarró juntas en la pila")
	assert_eq(p.meals.size(), 1, "una sentada, una comida en la memoria de la variedad")
	assert_gt(s.stocks.eaten_total(), 1)

## Las raciones que siguen de una sentada se comen más rápido (6-dic): dos manzanas no duran el doble.
func test_la_segunda_racion_es_mas_rapida() -> void:
	assert_lt(PeopleBalance.EAT_MORE_S, PeopleBalance.EAT_S * 0.5)
	var pp := People.new()
	var p := _person(pp, 20.0)
	var s := _sim(pp)
	Clock.hour = 10.0
	var eating := 0.0
	for f in 3000:
		s.step(1.0 / 30.0)
		if String(p.current_step().get("k", "")) == "comer" and p.carry != "": eating += 1.0 / 30.0
		if s.stocks.eaten_total() > 0 and p.carry == "": break
	assert_gt(s.stocks.eaten_total(), 1)
	assert_lt(eating, PeopleBalance.EAT_S + PeopleBalance.EAT_MORE_S * (s.stocks.eaten_total() - 1) + 1.0, "la primera entera y las que siguen rápido")

## El que se cansa lejos de su cama duerme donde está (la auditoría del 7-dic: la pescadora caminaba toda la noche a
## su carpa); con frío va a su cama aunque quede lejos, porque dormir afuera con frío mata.
func test_lejos_de_su_cama_duerme_donde_esta() -> void:
	assert_true(Decider.sleeps_in_bed(Vector3.ZERO, Vector3(30, 0, 0), 15.0), "la cama a 30 m: a la cama")
	assert_false(Decider.sleeps_in_bed(Vector3.ZERO, Vector3(120, 0, 0), 15.0), "a 120 m y sin frío: donde está")
	assert_true(Decider.sleeps_in_bed(Vector3.ZERO, Vector3(120, 0, 0), PeopleBalance.HOME_COLD_C - 1.0), "con frío, a la cama aunque quede lejos")
	assert_false(Decider.sleeps_in_bed(Vector3.ZERO, Vector3.INF, 15.0), "sin cama, donde está")

## La ficha avisa si sus trabajadores duermen lejos (la auditoría del 7-dic), con el remedio.
func test_la_ficha_avisa_si_duermen_lejos() -> void:
	var s := Sites.new()
	var hut := s.place("pescador", Vector3(110, 0, 0))
	s.get_site(hut).estado = "lista"
	var p := Person.new()
	p.job = hut
	assert_string_contains(SiteCard.far_beds_text(s.get_site(hut), [p], s, Vector3.ZERO), "duermen a 110 m: hacé una choza al lado")
	var near := s.place("choza", Vector3(100, 0, 0))
	s.get_site(near).estado = "lista"
	p.home = near
	assert_eq(SiteCard.far_beds_text(s.get_site(hut), [p], s, Vector3.ZERO), "", "con su casa al lado, nada")

## Dormir en el suelo (7-dic): se ve (no está adentro), descansa GROUND_REST de lo que descansa en una cama, y el frío
## lo levanta (no cuenta como calentarse).
func test_la_siesta_en_el_suelo() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 90.0, "hidratacion": 90.0, "descanso": 20.0, "calor": 100.0}
	var nap := Plan.sleep("duerme donde está")
	nap["suelo"] = true
	p.plan = [nap]
	p.step = 0
	assert_false(p.hidden(), "en el suelo se lo ve")
	Needs.tick(p, 1.0, false, true, PeopleBalance.GROUND_REST)
	assert_almost_eq(Needs.value(p, Needs.REST), 20.0 + PeopleBalance.REST_PER_HOUR * PeopleBalance.GROUND_REST, 0.01, "descansa menos que en una cama")
	var back := Plan.sanitize(JSON.parse_string(JSON.stringify([nap])))
	assert_true(back[0].get("suelo", false), "se guarda que duerme en el suelo")

## Sin carpas (8-dic): cada uno tiende su manta en un lugar propio (no duermen unos encima de otros) y la
## suelta al tener casa; el campamento tiene lugar para muchos, en tierra y en lo despejado de cada carpa vieja.
func test_cada_uno_su_manta() -> void:
	var c := CampPlanner.plan(t, 1234)
	assert_gt(c.mantas.size(), 3 * 12, "lugar para muchos: %d" % c.mantas.size())
	for m in c.mantas:
		assert_false(t.is_water(m.x, m.z), "manta en tierra")
		var near: bool = c.carpas.any(func(cp): return Vector2(m.x - cp.xf.origin.x, m.z - cp.xf.origin.z).length() <= CampPlanner.MANTA_REACH + 0.01)
		assert_true(near, "alrededor de una carpa vieja")
		for pl in c.pilas: assert_gt(Vector2(m.x - pl.xf.origin.x, m.z - pl.xf.origin.z).length(), 1.9, "no encima de una pila")
	assert_gt(Vector2(c.mantas[0].x - c.mantas[1].x, c.mantas[0].z - c.mantas[1].z).length(), 3.0, "las primeras, en lugares distintos")
	var pp := People.new()
	var s := _sim(pp)
	s.mantas = c.mantas
	var a := _person(pp)
	var b := _person(pp)
	var ma := s.tent_of(a)
	var mb := s.tent_of(b)
	assert_ne(ma, mb, "cada uno la suya")
	assert_eq(s.tent_of(a), ma, "siempre la misma")
	a.home = 99   # se mudó (despierto): suelta la manta, y el que llega toma la primera libre
	var cc := _person(pp)
	assert_eq(s.manta_of(cc), ma, "la que dejó libre")
	assert_eq(s.tent_of(b), mb, "las de los demás no se mueven")

## Lo del revisor (8-dic): al cargar, el reparto de mantas no se guarda; el primero que pide no recibe la manta donde
## otro ya está acostado, y el acostado se queda con la suya. La alarma despierta al de la manta (lo ven los lobos) y,
## sin ninguna casa, se queda junto a su manta a la vista. Al cargar se conserva hacia dónde mira el que duerme.
func test_las_mantas_al_cargar_y_la_alarma() -> void:
	var c := CampPlanner.plan(t, 1234)
	var pp := People.new()
	var s := _sim(pp)
	s.mantas = c.mantas
	var a := _person(pp)
	var b := _person(pp)
	a.position = c.mantas[0]
	var nap := Plan.sleep("duerme al raso, sobre su manta")
	nap["raso"] = true
	a.plan = [nap]
	a.step = 0
	assert_ne(s.manta_of(b), c.mantas[0], "no se la dan al que pide primero")
	assert_eq(s.manta_of(a), c.mantas[0], "el acostado se queda con la suya")
	s._alarm(a.position, -1)
	assert_eq(String(a.current_step().get("k", "")), "ir", "la alarma lo despierta: %s" % str(a.current_step()))
	var hide: Dictionary = a.plan[a.plan.size() - 1]
	assert_eq(String(hide.k), "refugiarse")
	assert_true(hide.get("raso", false) == true, "sin casa, a la vista")
	assert_almost_eq(Vector2(float(hide.x), float(hide.z)).distance_to(Vector2(c.mantas[0].x, c.mantas[0].z)), 0.0, 0.05, "junto a su manta")
	nap["mx"] = 3.5
	nap["mz"] = -1.25
	var back: Array = Plan.sanitize([nap])
	assert_true(back[0].get("raso", false) == true and is_equal_approx(float(back[0].mx), 3.5) and is_equal_approx(float(back[0].mz), -1.25), "se guarda hacia dónde mira")

## El claro de las carpas viejas no se agrandó (los ids de los árboles de las partidas guardadas no se corren); las mantas
## que caen sobre un árbol o una roca se sacan, sin cambiar el orden de las demás.
func test_las_mantas_no_caen_sobre_un_arbol() -> void:
	var c := CampPlanner.plan(t, 1234)
	for z in c.clear: assert_lte(float(z[1]), CampPlanner.WELL_CLEAR, "ningún claro más grande que antes")
	var spots: Array = [Vector3(0, 0, 0), Vector3(5, 0, 0), Vector3(10, 0, 0), Vector3(15, 0, 0)]
	var kept := CampPlanner.off_nodes(spots, [Vector3(5.6, 0, 0.5), Vector3(14.0, 0, 0)])
	assert_eq(kept, [Vector3(0, 0, 0), Vector3(10, 0, 0)], "sin las que pisan un árbol, en el mismo orden")


## La revisión de Gemini (8-dic): de quién es cada manta no se guarda; al cargar se rearma de los planes (el
## acostado tiene la suya debajo y la del que iba hacia ella no se la dan a otro).
func test_las_mantas_se_rearman_al_cargar() -> void:
	var c := CampPlanner.plan(t, 1234)
	var pp := People.new()
	var s := _sim(pp)
	s.mantas = c.mantas
	var a := _person(pp)
	a.position = c.mantas[0]
	var nap := Plan.sleep("duerme al raso, sobre su manta")
	nap["raso"] = true
	a.plan = [nap]
	a.step = 0
	var b := _person(pp)
	b.position = c.mantas[1] + Vector3(6, 0, 0)
	var nap2 := Plan.sleep("duerme al raso, sobre su manta")
	nap2["raso"] = true
	b.plan = [Plan.go_to(c.mantas[1], "va a su manta"), nap2]
	b.step = 0
	assert_eq(s.mantas_in_use(), [], "recién cargada, sin rearmar: nadie")
	s.restore_mantas()
	var used: Array = s.mantas_in_use()
	used.sort()
	assert_eq(used, [0, 1], "la del acostado y la del que va")
	var cc := _person(pp)
	var got := s.manta_of(cc)
	assert_ne(got, c.mantas[0])
	assert_ne(got, c.mantas[1], "la del que iba no se la dan a otro")
	var far := _person(pp)   # acostado lejos de toda manta (en el centro): no se le dibuja una en otro lado
	far.position = t.spawn + Vector3(0, 0, 300)
	var nap3 := Plan.sleep("duerme donde cayó")
	nap3["raso"] = true
	far.plan = [nap3]
	far.step = 0
	s.restore_mantas()
	assert_false(s._manta.has(far.id), "lejos de toda manta, ninguna")

## La revisión de Gemini (8-dic): al herido lo llevan a la casa más cerca, no a la puerta de una carpa que ya no existe;
## sin ninguna casa, a su manta.
func test_al_herido_lo_llevan_a_una_casa_o_a_su_manta() -> void:
	var c := CampPlanner.plan(t, 1234)
	var pp := People.new()
	var s := _sim(pp)
	s.mantas = c.mantas
	s.sites = Sites.new()
	var q := _person(pp)
	assert_eq(int(s._bed_near(t.spawn, q)[1]), -1, "sin casas, al raso")
	assert_true(c.mantas.has(s._bed_near(t.spawn, q)[0]), "en su manta")
	s.tents = []
	s._manta.clear()   # la de `q`, de arriba
	var crowd: Array = []
	for k in c.mantas.size():   # todas ocupadas por gente sin casa (y sin carpas viejas): el centro, nunca INF
		var o := _person(pp)
		s._manta[o.id] = k
		crowd.append(o)
	var q2 := _person(pp)
	var spot: Vector3 = s._bed_near(t.spawn, q2)[0]
	assert_eq(s._manta.size(), c.mantas.size(), "siguen todas tomadas")
	assert_ne(spot, Vector3.INF, "con todas las mantas tomadas, nunca INF")
	assert_eq(spot, s.camp, "el centro del campamento")
	for o in crowd: pp.remove(o.id)
	s._manta.clear()
	var hut := s.sites.place("choza", t.spawn + Vector3(25, 0, 0))
	s.sites.get_site(hut).estado = "lista"
	assert_eq(int(s._bed_near(t.spawn, q)[1]), hut, "con una casa a 25 m, a la casa (antes, la carpa vieja a 9 m)")

func test_un_dia_de_comida_en_singular() -> void:
	# La partida jugada del 10-dic: "Queda comida para unos 1 días: 22 raciones"
	var st := Stocks.new()
	st.setup(_camp_piles())
	for pl in st.piles: pl.n = 0
	var per_day := PeopleBalance.SATIETY_PER_HOUR * 24.0 / 37.0 * 8.0
	st.piles[0].n = int(ceil(per_day * 1.2))
	assert_string_contains(st.warning(8), "para un día:", st.warning(8))
	st.piles[0].n = int(ceil(per_day * 2.2))
	assert_string_contains(st.warning(8), "para unos 2 días:", st.warning(8))
