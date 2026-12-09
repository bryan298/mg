extends GutTest
## La fase 1 de la auditoría de Gemini (8-dic, revision_gemini_fase_1.md): la vida básica del aldeano. Cada prueba fija
## uno de los once hallazgos verificados y arreglados.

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

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _well(at: Vector3) -> Array:
	return [{"uso": at, "mira": at + Vector3(-2, 0, 0), "nombre": "del pozo"}]

func _sim(pp: People, st: Stocks, s: Sites, camp: Vector3) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), camp)
	sim.stocks = st
	sim.sites = s
	sim.water = _well(camp + Vector3(-8, 0, 0))
	add_child_autofree(sim)
	return sim

## 1. Lejos de la cámara, el tiempo caminado gasta las necesidades igual, y el que huye corre igual.
func test_lejos_de_la_camara_camina_y_gasta_igual() -> void:
	var got := []
	for far in [false, true]:
		var pp := People.new()
		var p := _adult(pp, Vector3(0, 0, 0))
		var run := Plan.go_to(Vector3(0, 0, 400), "huye")
		run["corre"] = 1.75
		p.plan = [run]
		p.step = 0
		var sim := _sim(pp, _stocks(Vector3(300, 0, 300), {}), Sites.new(), Vector3(300, 0, 300))
		if far:
			var cam := Camera3D.new()
			add_child_autofree(cam)
			cam.global_position = Vector3(0, 10, -300)
			sim.camera = cam
		for i in 300: sim.step(0.1)
		sim.flush()
		got.append([Needs.value(p, Needs.SATIETY), p.position.z])
	assert_almost_eq(float(got[1][0]), float(got[0][0]), 0.3, "lejos baja el hambre como cerca: %s" % str(got))
	assert_almost_eq(float(got[1][1]), float(got[0][1]), 1.0, "y corre lo mismo: %s" % str(got))

## 2. El carbón para la casa fría con 5 °C: no se corta en bucle (y como la casa fría abriga, primero se calienta).
func test_el_carbon_no_se_corta_en_bucle() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp, {"leña": 10, "carbon": 10, "galleta": 20})
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(30, 0, 0))
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)
	s.store_water(hut, PeopleBalance.HOME_WATER)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	var sim := _sim(pp, st, s, camp)
	sim.air_c = 5.0
	Clock.hour = 11.0
	Needs.set_value(p, Needs.WARMTH, 12.0)
	var d0 := int(sim.stats.decisions)
	for i in 100: sim.step(0.1)
	assert_lt(int(sim.stats.decisions) - d0, 5, "antes: 21 decisiones y 20 cortes en 10 s")
	assert_true(PeopleSim._fuel_trip({"que": "guarda carbón en su choza"}), "el texto viejo del carbón")
	assert_true(PeopleSim._fuel_trip({"fuego": true, "que": "x"}), "la marca")

## 3. En la cama de la curandera con sed: se levanta a tomar (antes se moría acostado en 4 horas).
func test_el_paciente_con_sed_se_levanta() -> void:
	var camp := Vector3.ZERO
	var s := Sites.new()
	var hid := _built(s, "curandera", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hid)))
	var sim := _sim(pp, _stocks(camp, {"galleta": 20}), s, camp)
	p.health = 12.0
	Needs.set_value(p, Needs.THIRST, 2.0)
	p.plan = [Plan.patient(hid, 0, PeopleSim.REST_S, "se repone en la choza de la curandera")]
	p.step = 0
	assert_true(sim._urgent(p), "con sed, se levanta")
	assert_false(sim._urgent(p), "y no otra vez enseguida (una vez por hora: sin con qué, no va y viene de la cama)")
	sim._urgent_cut.erase(p.id)
	for i in 1200: sim.step(0.1)
	assert_gt(p.health, 0.0, "vivo")
	assert_gt(Needs.value(p, Needs.THIRST), 20.0, "tomó agua")

## 4. Refugiado en una casa al lado de una guarida: con sed, sale (antes, 30 horas adentro hasta morir).
func test_el_refugiado_al_lado_de_la_guarida_sale_con_sed() -> void:
	var camp := Vector3(200, 0, 200)
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 0))
	var pp := People.new()
	var door := Sites.door_of(s.get_site(hut))
	var p := _adult(pp, door)
	p.home = hut
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": "lobo", "centro": Vector3(0, 0, 0), "radio": 24.0, "tope": 2, "inicial": 1, "giro": 0.0}], 7, 10)
	var sim := _sim(pp, _stocks(camp, {"galleta": 20}), s, camp)
	var run := WildlifeRun.new()
	run.setup(w, TerrainData.new(200, 2.0), sim)
	sim.wildlife = w
	sim.wildlife_run = run
	autofree(run)
	Needs.set_value(p, Needs.THIRST, 30.0)
	p.plan = [Plan.shelter(hut, 40.0, "se refugia de los lobos", door)]
	p.step = 0
	assert_true(run.danger_at(door, -8.0), "la puerta, en la guarida")
	var left := false
	for i in 2400:
		sim.step(0.25)
		if String(p.current_step().get("k", "")) != "refugiarse": left = true
		if left or p.health <= 0.0: break
	assert_true(left, "con sed sale")
	assert_gt(p.health, 50.0)

## 5. La manta al raso no abriga más que trabajar afuera: abrigarse ahí no vale nada (y la casa, aun sin leña, sí).
func test_abrigarse_en_la_manta_no_le_gana_a_construir() -> void:
	var p := Person.new()
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 10.0}
	assert_eq(Decider.shelter_score(p, -2.0, {}, {}), 0.0, "sin casa: la manta no abriga")
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 0))
	assert_true(Decider.shelter_helps(-2.0, s.get_site(hut), {}, []), "la casa sin leña, sí (paredes)")
	assert_gt(Decider.shelter_score(p, -2.0, s.get_site(hut), {}), 0.5)

## 6. Con las pilas vacías y comida en su despensa, el hambre lo despierta.
func test_la_despensa_cuenta_para_despertarse() -> void:
	var camp := Vector3.ZERO
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_food(hut, "galleta", 6)
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	var sim := _sim(pp, _stocks(camp, {}), s, camp)
	Needs.set_value(p, Needs.SATIETY, 5.0)
	Needs.set_value(p, Needs.REST, 30.0)
	assert_false(sim._food_left(), "las pilas, vacías")
	assert_true(sim._food_left(p), "su despensa, no")
	assert_true(Decider.wakes(p, sim._food_left(p), sim.has_water(p)), "se despierta a comer")

## 7 y 10. Con hambre o sed fuertes, ni la leña (un viaje que no se corta) ni dormir le ganan a comer.
func test_el_hambre_fuerte_le_gana_a_la_leña_y_a_dormir() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp, {"leña": 10, "galleta": 20})
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var a := _adult(pp, Vector3(5, 0, 5))
	a.home = hut
	Needs.set_value(a, Needs.WARMTH, 0.0)
	Needs.set_value(a, Needs.SATIETY, 12.0)
	var ctx := {"hour": 10.0, "camp": camp, "from": a.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -5.0, "bed": "su choza", "water": _well(camp), "tent": Sites.door_of(s.get_site(hut))}
	var d := Decider.choose(a, ctx)
	assert_eq(String(d.why[0][0]), "comer", "con −5 °C, helado y la saciedad en 12: %s" % str(d.why.slice(0, 4)))
	var b := _adult(pp, Vector3(6, 0, 5))
	b.home = hut
	Needs.set_value(b, Needs.SATIETY, 16.0)
	Needs.set_value(b, Needs.REST, 10.0)
	d = Decider.choose(b, ctx.merged({"from": b.position, "air": 15.0}, true))
	assert_eq(String(d.why[0][0]), "comer", "cansado y con hambre fuerte, primero come: %s" % str(d.why.slice(0, 4)))
	# Con el aire entre 3 y 8 °C la casa fría abriga: la leña no le gana a calentarse (antes valía 1,55)
	var c := _adult(pp, Vector3(7, 0, 5))
	c.home = hut
	Needs.set_value(c, Needs.WARMTH, 10.0)
	d = Decider.choose(c, ctx.merged({"from": c.position, "air": 5.0}, true))
	assert_ne(String(d.why[0][0]), "abastecer", "%s" % str(d.why.slice(0, 4)))

## 8. El refugiado sin casa en una casa ajena con fuego siente la casa, no la manta.
func test_el_refugiado_siente_la_casa_donde_entro() -> void:
	var camp := Vector3.ZERO
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_fuel(hut, "leña", 4)
	var pp := People.new()
	var door := Sites.door_of(s.get_site(hut))
	var p := _adult(pp, door)
	var sim := _sim(pp, _stocks(camp, {}), s, camp)
	p.plan = [Plan.shelter(hut, 40.0, "se refugia", door)]
	p.step = 0
	assert_eq(String(sim.shelter_of(p).lugar), "casa")

## 9. El mercader que reparte lejos se corta con hambre fuerte (la despensa del puesto no es la suya).
func test_el_mercader_con_hambre_se_corta() -> void:
	var camp := Vector3.ZERO
	var pp := People.new()
	var p := _adult(pp, Vector3(5, 0, 5))
	var sim := _sim(pp, _stocks(camp, {"galleta": 20}), Sites.new(), camp)
	p.plan = [Plan.go_to(Vector3(10, 0, 0), "va al puesto"), Plan.take_home(1, "galleta", Vector3.ZERO, "carga", 2, true), Plan.go_to(Vector3(100, 0, 0), "le lleva comida a una casa"), Plan.store_home(2, Vector3(100, 0, 0), "deja comida en la casa")]
	p.step = 2
	Needs.set_value(p, Needs.SATIETY, 5.0)
	assert_true(sim._urgent(p))
	p.home = 1   # y de su propia despensa, no
	p.step = 1
	assert_false(sim._urgent(p), "comiendo de su despensa no se corta")

## 11. El bebé que cumple 2 deja la cuna; el ánimo nombra el dormir al raso y frena los oficios nuevos.
func test_la_cuna_y_el_animo() -> void:
	var camp := Vector3.ZERO
	var s := Sites.new()
	var pp := People.new()
	var kid := pp.add(Person.new())
	kid.born = Person.born_for(1.5, Clock.day)
	kid.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := _sim(pp, _stocks(camp, {}), s, camp)
	sim.think(kid, 1.0)
	assert_eq(String(kid.current_step().get("que", "")), "duerme en su cuna")
	kid.born = Person.born_for(2.1, Clock.day)
	sim.think(kid, 1.0)
	assert_ne(String(kid.current_step().get("que", "")), "duerme en su cuna", "a los 2 deja la cuna")
	assert_eq(String(Mood.REASON_WORDS.get("sin_casa", "")), "dormir al raso")
	assert_true("taller" in Mood.WORK_KINDS and "carbonera" in Mood.WORK_KINDS)
