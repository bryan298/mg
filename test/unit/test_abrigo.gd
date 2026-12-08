extends GutTest
## El abrigo de piel y la curtiduría (paso 12e; docs/ALDEANOS.md 5.21; como Farthest Frontier: 1 piel + 2 de
## agua = 1 abrigo): las reglas; el curtidor llena las tinas, trae una piel de la pila del cazador y cose
## el abrigo; el que no tiene va a buscarlo y se lo pone; abriga afuera y en la carpa (no adentro con fuego);
## se guarda y se gasta.

func test_las_reglas() -> void:
	assert_eq(Clothing.warmth("afuera", true), Clothing.COAT_C)
	assert_eq(Clothing.warmth("carpa", true), Clothing.COAT_C)
	assert_eq(Clothing.warmth("casa", true), 0.0, "con el fuego de la casa no hace falta")
	assert_eq(Clothing.warmth("afuera", false), 0.0)
	assert_true(Clothing.wearing(12.0, 10.0))
	assert_false(Clothing.wearing(-1.0, 10.0), "sin abrigo")
	assert_true(Clothing.wants_coat(-1.0, 10.0), "sin abrigo, quiere uno")
	assert_true(Clothing.wants_coat(11.5, 10.0), "al suyo le queda poco")
	assert_false(Clothing.wants_coat(40.0, 10.0))
	assert_eq(Clothing.words(30.0, 10.0, true), "con abrigo de piel (le dura 20 días)")
	assert_eq(Clothing.words(-1.0, 10.0, false), "sin abrigo")
	assert_string_contains(Clothing.tan_wait(0, 4, 0, true), "no hay pieles")
	assert_string_contains(Clothing.tan_wait(2, 0, 0, false), "agua")
	assert_string_contains(Clothing.tan_wait(2, 4, Clothing.COATS_CAP, true), "llena")
	assert_eq(Clothing.tan_wait(2, 0, 0, true), "", "sin agua en las tinas pero con de dónde traer: trabaja (la trae)")
	var p := Person.new()
	p.coat_until = 33.5
	var r := Person.new()
	r.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_almost_eq(r.coat_until, 33.5, 0.001, "se guarda")

func _person(at: Vector3, years := 30.0) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-10.0, 0.0, -12.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

func test_la_curtiduria_hace_un_abrigo_y_alguien_se_lo_pone() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 8.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var tid := s.place("curtiduria", Vector3(40, 5, 40))
	var tan := s.get_site(tid)
	tan.estado = "lista"
	tan.auto = false
	tan.cupo = 1
	var pp := People.new()
	var tanner := pp.add(_person(Vector3(40, 5, 44)))
	tanner.job = tid
	tanner.coat_until = 40.0   # ya tiene: el abrigo que haga es para otro
	var ana := pp.add(_person(Vector3(30, 5, 50)))
	ana.plan = [Plan.wait(300.0, "espera")]
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(tan.pos)
	sim.water = [{"uso": Vector3(52, 5, 40), "mira": Vector3(53, 5, 40), "nombre": "del arroyo"}]
	sim.tents = [Vector3(20, 5, 20)]
	var hides := sim.stocks.drop_pile("piel", tan.pos)
	sim.stocks.deposit_at(hides, "piel", 2)
	add_child_autofree(sim)
	var seen := {}
	for i in 4000:
		sim.step(0.1)
		seen[String(tanner.current_step().get("k", ""))] = true
		if int(sim.stats.get("abrigos", 0)) > 0: break
	assert_true(seen.has("llenar_tinas") and seen.has("curtir"), "llenó las tinas y curtió: %s" % str(seen.keys()))
	assert_eq(int(sim.stats.get("abrigos", 0)), 1, "un abrigo")
	assert_eq(sim.stocks.amount("piel"), 1, "gastó una piel")
	assert_eq(int(tan.get("agua_tinas", 0)), 0, "gastó los dos baldes que trajo (dos viajes)")
	assert_eq(sim.stocks.amount("abrigo") + int(sim.stocks.used.get("abrigo", 0)), int(sim.stocks.produced.get("abrigo", 0)), "la cuenta del abrigo cierra")
	# Ana no tiene abrigo: va a buscarlo y se lo pone
	ana.plan = []
	for i in 1500:
		sim.step(0.1)
		if Clothing.wearing(ana.coat_until, 10.5): break
	assert_true(Clothing.wearing(ana.coat_until, float(Clock.day) + Clock.hour / 24.0), "se puso el abrigo")
	assert_eq(sim.stocks.amount("abrigo"), 0, "lo sacó de la pila")
	assert_eq(int(sim.stocks.used.get("abrigo", 0)), 1, "y salió de la cuenta: lo tiene puesto")
	assert_eq(ana.carry, "", "no lo lleva en la mano: lo tiene puesto")
	# Abriga afuera
	var t_with := sim.felt_of(ana)
	ana.coat_until = -1.0
	var t_without := sim.felt_of(ana)
	assert_almost_eq(t_with - t_without, Clothing.COAT_C, 0.01, "afuera abriga %.0f grados" % Clothing.COAT_C)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Un solo abrigo en la pila (el revisor): un chico sin abrigo y uno que todavía tiene el suyo dos días
## más, al lado de la pila; un adulto sin abrigo, más lejos. Se lo lleva el adulto. Y nadie va a buscarlo
## desde más de WEAR_REACH_M.
func _world_with_one_coat(pp: People, size_cells: int) -> PeopleSim:
	var flat := TerrainData.new(size_cells, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.stocks.deposit("abrigo", 1)
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del arroyo"}]
	sim.tents = [Vector3(40, 5, 40)]
	add_child_autofree(sim)
	return sim

func test_el_primer_abrigo_es_para_un_adulto_sin_abrigo() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var pp := People.new()
	var kid := pp.add(_person(Vector3(21, 5, 20), 10.0))
	var worn := pp.add(_person(Vector3(19, 5, 21)))
	worn.coat_until = 12.0   # le quedan dos días: quiere uno nuevo, pero tiene
	var adult := pp.add(_person(Vector3(45, 5, 45)))
	var sim := _world_with_one_coat(pp, 60)
	assert_true(Clothing.wants_coat(worn.coat_until, 10.4), "el gastado también quiere uno")
	for i in 900:
		sim.step(0.1)
		if Clothing.wearing(adult.coat_until, 10.4) or Clothing.wearing(kid.coat_until, 10.4) or worn.coat_until > 12.0: break
	assert_true(Clothing.wearing(adult.coat_until, 10.4), "se lo lleva el adulto sin abrigo")
	assert_false(Clothing.wearing(kid.coat_until, 10.4), "el chico espera a que sobren")
	assert_almost_eq(worn.coat_until, 12.0, 0.001, "el que tiene no renueva mientras haya quien no tiene")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_no_va_a_buscarlo_desde_lejos() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var pp := People.new()
	var far := pp.add(_person(Vector3(230, 5, 230)))
	var sim := _world_with_one_coat(pp, 130)
	sim.water = [{"uso": Vector3(226, 5, 226), "mira": Vector3(227, 5, 226), "nombre": "del arroyo"}]
	sim.tents = [Vector3(225, 5, 230)]
	var went := false
	for i in 300:
		sim.step(0.1)
		if far.plan.any(func(st): return st.get("k") == "ponerse"): went = true
	var pile: Vector3 = sim.stocks.piles[sim.stocks.pile_of("abrigo", far.position)].uso
	assert_gt(Vector2(far.position.x - pile.x, far.position.z - pile.z).length(), Clothing.WEAR_REACH_M, "la pila está lejos")
	assert_false(went, "a más de %.0f m no deja lo suyo por un abrigo" % Clothing.WEAR_REACH_M)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Los ocho del naufragio y los que llegan por mar traen su abrigo (decisión del usuario, 5-dic: como los
## inmigrantes de Farthest Frontier); el bebé que nace en la isla, no.
func test_los_naufragos_y_los_que_llegan_traen_abrigo() -> void:
	var flat := TerrainData.new(40, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var pp := People.new()
	pp.create_survivors(1234, Vector3(40, 5, 40), flat, 1.0)
	assert_true(pp.all().all(func(p): return Clothing.wearing(p.coat_until, 1.5) and absf(p.coat_until - (1.0 + Clothing.COAT_DAYS)) < 0.001), "los ocho, con abrigo")
	var more: Array = pp.add_arrivals(2, 1234, Vector3(40, 5, 40), 5.0, flat, 9.0)
	var fam: Array = pp.add_family(3, 1234, Vector3(40, 5, 40), flat, 12.0)
	assert_true((more + fam).all(func(p): return Clothing.wearing(p.coat_until, 12.5)), "los que llegan, también")
	var mom: Person = fam[0] if fam[0].sex == "f" else fam[1]
	var dad: Person = fam[1] if mom == fam[0] else fam[0]
	var baby := pp.add_baby(mom, dad, 13.0, 1234, Vector3(40, 5, 40), flat)
	if baby: assert_false(Clothing.wearing(baby.coat_until, 13.5), "el bebé que nace, no")

## Como los otros talleres, la curtidora no empieza un abrigo (90 s) si la noche se lo corta: lo perdía (la auditoría del
## 7-dic). Con las tinas llenas y una piel a mano: a las 8 curte; a las 16.30 espera y dice por qué.
func test_curte_tambien_a_la_tarde() -> void:
	var keep := [Clock.day, Clock.hour]
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var out := {}
	for hour in [8.0, 16.5]:
		Clock.day = 10
		Clock.hour = hour
		var s := Sites.new()
		var tid := s.place("curtiduria", Vector3(40, 5, 40))
		var tan := s.get_site(tid)
		tan.estado = "lista"
		tan.auto = false
		tan.cupo = 1
		tan["agua_tinas"] = Clothing.WATER_PER_COAT
		var pp := People.new()
		var tanner := pp.add(_person(Vector3(40, 5, 44)))
		tanner.job = tid
		tanner.coat_until = 40.0
		var sim := PeopleSim.new()
		sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
		sim.sync_paths = true
		sim.setup(pp, flat, RID(), Vector3.ZERO)
		sim.sites = s
		sim.stocks = _stocks(tan.pos)
		sim.water = [{"uso": Vector3(52, 5, 40), "mira": Vector3(53, 5, 40), "nombre": "del arroyo"}]
		sim.tents = [Vector3(20, 5, 20)]
		sim.stocks.deposit_at(sim.stocks.drop_pile("piel", tan.pos), "piel", 1)
		add_child_autofree(sim)
		var seen := {}
		for i in 60:
			sim.step(0.1)
			seen[String(tanner.current_step().get("k", ""))] = true
			seen[String(tanner.current_step().get("que", ""))] = true
		out[hour] = seen
	assert_true((out[8.0] as Dictionary).has("curtir") or (out[8.0] as Dictionary).has("va a buscar una piel"), "a las 8 curte: %s" % str(out[8.0].keys()))
	assert_true((out[16.5] as Dictionary).has("curtir") or (out[16.5] as Dictionary).has("va a buscar una piel"), "a las 16.30 también: la noche es solo visual (7-dic): %s" % str(out[16.5].keys()))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
