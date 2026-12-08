extends GutTest
## Guardar para el invierno (docs/ALDEANOS.md 5.30, pedido del usuario): desde el otoño la casa llena la
## despensa y el agua hasta el tope y guarda de más, para no salir helada a buscarlas en invierno.

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

const OTONO := 2
const INVIERNO := 3

## Desde el otoño, y en invierno; en primavera y verano, lo de siempre.
func test_la_estacion() -> void:
	assert_false(Sites.stocks_up(0), "primavera")
	assert_false(Sites.stocks_up(1), "verano")
	assert_true(Sites.stocks_up(OTONO))
	assert_true(Sites.stocks_up(INVIERNO))
	# Sale a llenar hasta el tope solo en el otoño; en invierno gasta lo guardado (el revisor del 6-dic)
	assert_true(Sites.fills_up(OTONO))
	assert_false(Sites.fills_up(INVIERNO))
	assert_false(Sites.fills_up(1))

## La casa guarda de más; el puesto de mercado, lo de siempre.
func test_cuanto_entra() -> void:
	var s := Sites.new()
	var hut := s.get_site(_built(s, "choza", Vector3(20, 0, 0)))
	assert_eq(Sites.food_room_of(hut, 1), PeopleBalance.HOME_FOOD, "en verano, la despensa de siempre")
	assert_eq(Sites.water_room_of(hut, 1), PeopleBalance.HOME_WATER)
	assert_eq(Sites.food_room_of(hut, OTONO), int(round(PeopleBalance.HOME_FOOD * PeopleBalance.WINTER_FOOD_MULT)), "en otoño, de más")
	assert_eq(Sites.water_room_of(hut, INVIERNO), int(round(PeopleBalance.HOME_WATER * PeopleBalance.WINTER_WATER_MULT)))
	assert_gt(Sites.food_room_of(hut, OTONO), PeopleBalance.HOME_FOOD)
	assert_gt(Sites.water_room_of(hut, OTONO), PeopleBalance.HOME_WATER)
	var stall := s.get_site(_built(s, "puesto", Vector3(-20, 0, 0)))
	assert_eq(Sites.food_room_of(stall, INVIERNO), PeopleBalance.MARKET_FOOD, "el puesto no cambia")
	assert_eq(Sites.water_room_of(stall, INVIERNO), PeopleBalance.MARKET_WATER)

## Cuándo sale a buscar: lo de siempre en verano; desde el otoño, apenas entra una carga entera.
func test_cuando_sale_a_buscar() -> void:
	var s := Sites.new()
	var hut := s.get_site(_built(s, "choza", Vector3(20, 0, 0)))
	assert_eq(Sites.food_low_for(hut, 1), Sites.food_low_of(hut))
	assert_eq(Sites.water_low_for(hut, 1), PeopleBalance.HOME_WATER_LOW)
	assert_eq(Sites.food_low_for(hut, OTONO), Sites.food_room_of(hut, OTONO) - PeopleBalance.FOOD_CARRY, "hasta el tope: la carga entera entra")
	assert_eq(Sites.water_low_for(hut, OTONO), Sites.water_room_of(hut, OTONO) - PeopleBalance.WATER_CARRY)
	# Con la casa a medias: en verano nada; en otoño, a buscar (y más ganas cuanto menos tiene)
	var half_w := PeopleBalance.HOME_WATER_LOW + 2
	assert_eq(Decider.water_score(half_w, Sites.water_low_for(hut, 1)), 0.0, "verano: con medio balde no sale")
	assert_gt(Decider.water_score(half_w, Sites.water_low_for(hut, OTONO)), 0.0, "otoño: sale a llenar las tinas")
	assert_gt(Decider.water_score(0, Sites.water_low_for(hut, OTONO)), Decider.water_score(half_w, Sites.water_low_for(hut, OTONO)))
	var half_f := Sites.food_low_of(hut) + 3
	assert_eq(Decider.pantry_score(half_f, Sites.food_low_for(hut, 1)), 0.0)
	assert_gt(Decider.pantry_score(half_f, Sites.food_low_for(hut, OTONO)), 0.0, "otoño: llena la despensa")
	# En invierno, con lo de siempre: gasta lo guardado y sale recién con poco (el revisor del 6-dic:
	# seguía llenando hasta el tope y lo guardado no se gastaba nunca)
	assert_eq(Sites.food_low_for(hut, INVIERNO), Sites.food_low_of(hut))
	assert_eq(Sites.water_low_for(hut, INVIERNO), PeopleBalance.HOME_WATER_LOW)
	assert_eq(Decider.water_score(half_w, Sites.water_low_for(hut, INVIERNO)), 0.0, "invierno: con medio balde no sale")
	# Vacía, igual que siempre: le gana a su puesto
	assert_gt(Decider.water_score(0, Sites.water_low_for(hut, INVIERNO)), Decider.JOB_SCORE)
	assert_gt(Decider.pantry_score(0, Sites.food_low_for(hut, INVIERNO)), Decider.JOB_SCORE)

## Guardar en la casa respeta la estación de hoy (la pone PeopleSim).
func test_guarda_de_mas_desde_el_otono() -> void:
	var s := Sites.new()
	var id := _built(s, "choza", Vector3(20, 0, 0))
	s.season = 1
	assert_eq(s.store_water(id, 20), PeopleBalance.HOME_WATER, "en verano, lo de siempre")
	assert_eq(s.store_food(id, "nabo", 40), PeopleBalance.HOME_FOOD)
	s.season = OTONO
	assert_eq(s.store_water(id, 20), Sites.water_room_of(s.get_site(id), OTONO) - PeopleBalance.HOME_WATER, "en otoño entra más")
	assert_eq(s.store_food(id, "queso", 40), Sites.food_room_of(s.get_site(id), OTONO) - PeopleBalance.HOME_FOOD)
	# Pasado el invierno no se tira nada: solo no entra más hasta que baje
	s.season = 0
	assert_eq(Sites.water_of(s.get_site(id)), Sites.water_room_of(s.get_site(id), OTONO))
	assert_eq(s.store_water(id, 4), 0)
	assert_eq(s.store_food(id, "nabo", 4), 0)

## El mercader también llena hasta el tope desde el otoño.
func test_el_mercader_llena_para_el_invierno() -> void:
	var s := Sites.new()
	var stall := s.get_site(_built(s, "puesto", Vector3(20, 0, 0)))
	s.store_food(int(stall.id), "queso", 10)
	s.store_water(int(stall.id), 10)
	s.store_firewood(int(stall.id), 10)
	var hid := _built(s, "choza", Vector3(10, 0, 0))
	s.store_food(hid, "nabo", PeopleBalance.HOME_FOOD)
	s.store_firewood(hid, int(PeopleBalance.HOME_FIREWOOD))
	s.store_water(hid, PeopleBalance.HOME_WATER)
	s.season = 1
	assert_true(Market.delivery_job(stall, s).is_empty(), "en verano la casa llena no necesita nada")
	s.season = OTONO
	var job := Market.delivery_job(stall, s)
	assert_eq(int(job.get("casa", -1)), hid, "en otoño, a llenarla de más")

## Lo guardado para el invierno sobrevive a guardar y cargar (antes la carga lo recortaba al tope de siempre).
func test_se_guarda_lo_del_invierno() -> void:
	var s := Sites.new()
	var id := _built(s, "choza", Vector3(20, 0, 0))
	s.season = INVIERNO
	var room_w := Sites.water_room_of(s.get_site(id), INVIERNO)
	var room_f := Sites.food_room_of(s.get_site(id), INVIERNO)
	assert_eq(s.store_water(id, room_w), room_w)
	assert_eq(s.store_food(id, "nabo", room_f), room_f)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.water_of(back.sites[0]), room_w)
	assert_eq(Sites.pantry_total(back.sites[0]), room_f)

## En invierno, con lo mismo guardado, la leña de una casa con frío va antes que llenar (el revisor del 6-dic:
## con el umbral de llenar de más también en invierno, 4 raciones valían 0,56 contra 0,46, y el agua con 2,
## 0,57 contra 0,42, más que la leña 3/8 con −3°, 0,557). En el otoño las ganas de llenar sí suben: es lo que
## hace que se llene.
func test_en_invierno_la_lena_va_antes_que_llenar() -> void:
	var s := Sites.new()
	var hut := s.get_site(_built(s, "choza", Vector3(20, 0, 0)))
	var wood := Decider.firewood_score(3.0, -3.0)
	assert_almost_eq(Decider.pantry_score(4, Sites.food_low_for(hut, INVIERNO)), Decider.pantry_score(4, Sites.food_low_of(hut)), 0.0001, "4 raciones: las ganas de siempre")
	assert_almost_eq(Decider.water_score(2, Sites.water_low_for(hut, INVIERNO)), Decider.water_score(2), 0.0001, "agua 2: las de siempre")
	assert_lt(Decider.pantry_score(4, Sites.food_low_for(hut, INVIERNO)), wood, "la leña con frío va antes")
	assert_lt(Decider.water_score(2, Sites.water_low_for(hut, INVIERNO)), wood)
	assert_gt(Decider.water_score(2, Sites.water_low_for(hut, OTONO)), Decider.water_score(2), "en el otoño, más ganas: así se llena")

## El mercader en invierno, con −3°: la leña de una casa en 2/8 antes que el agua de otra en 2 (el revisor
## del 6-dic: contra el tope de invierno el agua pesaba 0,83 y la leña 0,75, y la casa helada esperaba).
func test_el_mercader_lleva_lena_antes_que_agua_en_invierno() -> void:
	for season in [1, INVIERNO]:
		var s := Sites.new()
		var stall := _built(s, "puesto", Vector3(20, 0, 0))
		s.season = season
		s.store_food(stall, "queso", 10)
		s.store_water(stall, 10)
		s.store_firewood(stall, 10)
		var a := _built(s, "choza", Vector3(10, 0, 0))
		var b := _built(s, "choza", Vector3(30, 0, 0))
		s.store_food(a, "nabo", 12)
		s.store_food(b, "nabo", 12)
		s.store_firewood(a, 2)
		s.store_water(a, PeopleBalance.HOME_WATER)
		s.store_firewood(b, int(PeopleBalance.HOME_FIREWOOD))
		s.store_water(b, 2)
		var job := Market.delivery_job(s.get_site(stall), s, -1.0, -3.0)
		assert_eq(String(job.get("que", "")), "leña", "estación %d: primero la leña" % season)
		assert_eq(int(job.get("casa", -1)), a)

## Helado: a buscar comida o agua para su casa se corta (va a calentarse); de vuelta, ya cargado, no
## (va a su casa igual). La leña: con fuego en su casa también se corta (vuelve a calentarse; 8-dic, Ximena se
## murió yendo a una pila a 220 m con 3 atados en su casa); con la casa fría, el viaje entero (el revisor del 6-dic).
func test_helado_no_sale_a_buscar_agua() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(40, 0, 40))
	s.store_firewood(hut, 8)
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = Vector3(30, 0, 30)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.home = hut
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3(20, 0, 20))
	sim.sites = s
	sim.tents = [Vector3(21, 0, 21)]
	add_child_autofree(sim)
	Clock.hour = 11.0
	Needs.set_value(p, Needs.WARMTH, 5.0)
	var water_trip := [Plan.go_to(Vector3(80, 0, 80), "va a buscar agua del pozo para su choza"), Plan.fill(Vector3(81, 0, 81), "llena el balde", false),
		Plan.go_to(Sites.door_of(s.get_site(hut)), "lleva agua a su choza"), Plan.store_home(hut, Vector3(40, 0, 40), "guarda el agua en su choza")]
	p.plan = water_trip.duplicate(true)
	p.step = 0
	assert_true(sim._urgent(p), "helado, no sale a buscar agua")
	p.plan = water_trip.duplicate(true)
	p.step = 2
	p.carry = "agua"
	assert_false(sim._urgent(p), "de vuelta con el balde, sigue a su casa")
	p.carry = ""
	var wood_trip := [Plan.go_to(Vector3(80, 0, 80), "va a buscar leña para su choza"), Plan.go_to(Sites.door_of(s.get_site(hut)), "lleva leña a su choza"),
		Plan.store_home(hut, Vector3(40, 0, 40), "guarda leña en su choza")]
	p.plan = wood_trip.duplicate(true)
	p.step = 0
	assert_true(sim._urgent(p), "con fuego en su casa, helado no sale a buscar leña: vuelve a calentarse")
	s.get_site(hut)["lena"] = 0.0
	p.plan = wood_trip.duplicate(true)
	p.step = 0
	assert_false(sim._urgent(p), "con la casa fría, la leña a su casa no se corta (sin ella no calienta)")
	s.store_firewood(hut, 8)
	p.plan = wood_trip.duplicate(true)
	p.step = 1
	p.carry = "leña"
	assert_false(sim._urgent(p), "de vuelta con la leña, sigue a su casa aunque tenga fuego")

## La estación de las casas la pone PeopleSim en cada paso: sin esa línea el Decider mandaba a llenar de más y
## store_food lo rechazaba, viaje tras viaje (el revisor del 6-dic: ninguna prueba lo miraba).
func test_people_sim_pone_la_estacion() -> void:
	var keep := [Clock.day, Clock.hour]
	var flat := TerrainData.new(40, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	_built(s, "choza", Vector3(20, 5, 20))
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3(10, 5, 10))
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 10.0
	for d in [3, 3 + GameClock.DAYS_PER_SEASON * 2, 3 + GameClock.DAYS_PER_SEASON * 3, 3 + GameClock.DAYS_PER_SEASON * 4]:
		Clock.day = d
		sim.step(0.1)
		assert_eq(s.season, GameClock.season_of(d), "día %d" % d)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
