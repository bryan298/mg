extends GutTest
## El paso 10b: el agua de la casa (docs/ALDEANOS.md 5.9).

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## Guardar, reservar y sacar: hasta HOME_WATER, de a un trago, dos no van por el último.
func test_el_agua_de_la_casa() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	assert_eq(s.store_water(hut, PeopleBalance.WATER_CARRY), PeopleBalance.WATER_CARRY)
	assert_eq(s.store_water(hut, PeopleBalance.WATER_CARRY), PeopleBalance.HOME_WATER - PeopleBalance.WATER_CARRY, "lo que no entra se tira")
	assert_eq(Sites.water_of(s.get_site(hut)), PeopleBalance.HOME_WATER)
	var shed := _built(s, "lenera", Vector3(-20, 0, 0))
	assert_eq(s.store_water(shed, 3), 0, "solo en una casa")
	s.get_site(hut)["agua"] = 1
	assert_true(s.reserve_water(hut, 1))
	assert_false(s.reserve_water(hut, 2), "el último trago ya lo va a tomar otro")
	assert_true(s.take_water(hut, 1))
	assert_false(s.take_water(hut, 1), "ya no queda")
	s.expect_water(hut, PeopleBalance.WATER_CARRY, 5)
	assert_eq(s.water_coming(hut), PeopleBalance.WATER_CARRY)
	s.release(5)
	assert_eq(s.water_coming(hut), 0)

## Se guarda, y los pasos nuevos sobreviven a guardar y cargar.
func test_se_guarda() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_water(hut, 3)
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.water_of(back.sites[0]), 3)
	var plan := Plan.sanitize(JSON.parse_string(JSON.stringify([Plan.fill(Vector3(1, 0, 1), "llena el balde"), Plan.drink(Vector3.ZERO, "toma agua en su choza", hut)])))
	assert_eq(plan.map(func(x): return x.k), ["llenar", "beber"])
	assert_eq(int(plan[1].casa), hut, "tomar en casa sigue siendo en casa")
	assert_almost_eq(float(plan[1].s), PeopleBalance.SIP_S, 0.001, "en casa solo el trago")

## Las cuentas y cómo se lleva.
func test_las_cuentas() -> void:
	assert_eq(Decider.water_score(PeopleBalance.HOME_WATER_LOW + 1), 0.0)
	assert_true(Decider.water_score(0) > Decider.JOB_SCORE, "sin agua en casa, antes que su puesto")
	assert_eq(PeopleView.carried_as("agua", 4), "balde")
	assert_eq(PeopleView.carried_as("pescado_fresco", 1), "canasta_pescado")
	assert_eq(PeopleView.carried_as("bayas", 4), "canasta")
	assert_eq(PeopleView.carried_as("madera", 1), "madera")
	assert_false(PeopleBalance.camp_kinds(PeopleBalance.ITEMS).has("agua"), "el agua no tiene pila en el campamento")

## En el Decider: sin agua en casa va a llenar el balde al agua más cerca; con sed y agua en casa,
## toma en casa.
func test_en_el_decider() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(25, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var pp := People.new()
	var p := _adult(pp, Vector3(20, 0, 0))
	p.home = hut
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)   # la despensa llena: la prueba es del agua
	var water := [{"uso": Vector3(-30, 0, 0), "mira": Vector3(-32, 0, 0), "nombre": "del pozo"}]
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 15.0, "bed": "su choza", "water": water}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "agua")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "llenar", "ir", "guardar"])
	assert_eq(d.reserve_water, [hut, PeopleBalance.WATER_CARRY])
	# Con sed y agua en casa (el pozo, lejos): toma en casa
	s.store_water(hut, 4)
	p.needs["hidratacion"] = 30.0
	var e := Decider.choose(p, ctx)
	assert_eq(e.why[0][0], "beber")
	assert_eq(e.plan.map(func(x): return x.k), ["ir", "beber"])
	assert_eq(int(e.plan[1].casa), hut)
	assert_eq(e.reserve_drink, hut)

## Interrumpido con el balde en la mano, el agua se tira: no aparece en ninguna pila.
func test_el_balde_interrumpido_se_tira() -> void:
	var pp := People.new()
	var p := _adult(pp, Vector3.ZERO)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = Stocks.new()
	sim.stocks.setup([{"tipo": "galleta", "uso": Vector3(5, 0, 0), "xf": Transform3D(Basis(), Vector3(6, 0, 0))}])
	var before := sim.stocks.total()
	p.carry = "agua"
	p.carry_n = PeopleBalance.WATER_CARRY
	sim._drop(p)
	assert_eq(p.carry, "")
	assert_eq(sim.stocks.total(), before, "el agua no se vuelve galleta")
