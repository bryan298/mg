extends GutTest
## Los talleres (docs/ALDEANOS.md 5.23): el molino, la panadería, el telar, la sastrería, la zapatería, el
## aserradero, el horno de tejas, la cantera y el barrero. La receta, por qué espera, el plan del
## Decider y el bucle entero: lo que entra se vuelve lo que sale, sin perder ni crear nada.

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

## Un taller terminado, con su pila.
func _taller(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id: return i
	return -1

func test_las_recetas() -> void:
	assert_eq(Crafts.kinds().size(), 9, "nueve talleres")
	for t in ["molino", "panaderia", "tejedor", "sastre", "zapatero", "aserradero", "horno_tejas", "cantera", "barrero"]:
		var r := Crafts.recipe(t)
		assert_false(r.is_empty(), t)
		var out := String(r.a)
		assert_true(PeopleBalance.FOODS.has(out) or PeopleBalance.ITEMS.has(out), "%s da algo del catálogo (%s)" % [t, out])
		if Crafts.needs_input(r): assert_true(PeopleBalance.FOODS.has(String(r.de)) or PeopleBalance.ITEMS.has(String(r.de)), "%s pide algo del catálogo" % t)
		assert_true((Sites.BUILDINGS[t].pilas as Array).any(func(e): return String(e[0]) == out), "%s tiene la pila de lo que da" % t)
		assert_gt(float(r.s), 0.0)
	# Las cadenas: el grano del campo llega al pan; el lino a la ropa; la piel a los zapatos; la arcilla a las tejas
	assert_eq(String(Crafts.recipe("molino").a), String(Crafts.recipe("panaderia").de), "el molino le da a la panadería")
	assert_eq(String(Crafts.recipe("tejedor").a), String(Crafts.recipe("sastre").de), "el telar le da a la sastrería")
	assert_eq(String(Crafts.recipe("barrero").a), String(Crafts.recipe("horno_tejas").de), "el barrero le da al horno")
	assert_eq(String(Crafts.recipe("molino").de), "grano", "el grano de la trilla")
	assert_eq(String(Crafts.recipe("tejedor").de), "lino", "el lino de los campos")
	assert_false(Crafts.needs_input(Crafts.recipe("cantera")))
	assert_true(PeopleBalance.FOODS.has("pan"), "el pan se come")
	assert_false(Crafts.is_craft("choza"))

func test_por_que_espera() -> void:
	var r := Crafts.recipe("molino")
	assert_eq(Crafts.wait_why(r, 2, 0), "", "con grano, muele")
	assert_eq(Crafts.wait_why(r, 1, 0), "no hay grano en las pilas", "con menos de lo que pide la tanda, espera")
	assert_string_contains(Crafts.wait_why(r, 10, Crafts.FULL), "llena", "con su pila llena, para")
	assert_eq(Crafts.wait_why(Crafts.recipe("cantera"), 0, 3), "", "la cantera no pide nada")
	assert_eq(Crafts.batch(r), {"sale": {"harina": 2}, "entra": {"grano": 2}})

func test_en_el_decider() -> void:
	var st := _stocks(Vector3.ZERO, {"grano": 6})
	var s := Sites.new()
	var id := _taller(s, st, "molino", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(id)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "taller"], "grano de la pila, a la mesa, a moler")
	assert_eq(st.piles[d.reserve].tipo, "grano")
	assert_eq(int(d.plan[1].n), 2)
	assert_eq(String(d.plan[-1].que), "muele el grano")
	for i in st.piles.size(): if st.piles[i].tipo == "grano": st.piles[i].n = 0
	var w := Decider.choose(p, ctx)
	assert_eq(w.why[0][0], "puesto")
	assert_true("no hay grano" in String(w.plan[1].que), String(w.plan[1].que))
	# La cantera no pide nada: va a la mesa y corta piedra
	var q_id := _taller(s, st, "cantera", Vector3(-30, 0, 0))
	var q := _adult(pp, Vector3(-28, 0, 2))
	q.job = q_id
	var c := Decider.choose(q, ctx.merged({"from": q.position, "job": s.get_site(q_id)}, true))
	assert_eq(c.plan.map(func(x): return x.k), ["ir", "taller"])
	assert_eq(String(c.plan[-1].herramienta), "martillo")

## El bucle entero: del grano al pan, con un molinero y un panadero. La comida no se pierde ni se crea:
## el grano que se muele sale de la comida y el pan que se hornea entra.
func test_del_grano_al_pan() -> void:
	var st := _stocks(Vector3.ZERO, {"grano": 8})
	var s := Sites.new()
	var mill := _taller(s, st, "molino", Vector3(22, 0, 0))
	var bakery := _taller(s, st, "panaderia", Vector3(22, 0, 14))
	var pp := People.new()
	var miller := _adult(pp, Vector3(20, 0, 2))
	miller.job = mill
	var baker := _adult(pp, Vector3(20, 0, 12))
	baker.job = bakery
	for id in [mill, bakery]:
		s.get_site(id)["cupo"] = 1
		s.get_site(id)["auto"] = false
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	var food0 := st.total()
	for f in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, bakery)].n) >= 6: break
	assert_gte(int(st.piles[_own(st, bakery)].n), 6, "hubo pan (dos hornadas)")
	assert_gte(int(st.used.get("grano", 0)), 4, "se molió grano")
	var hands_food := 0
	var hands_flour := 0
	for q in pp.all():
		if Stocks.is_food(q.carry): hands_food += q.carry_n
		if q.carry == "harina": hands_flour += q.carry_n
	assert_eq(st.total() + hands_food + st.eaten_total() + st.spoiled_total(), food0 + st.produced_food(), "la comida cuadra (el grano molido sale, el pan entra)")
	assert_eq(st.amount("harina") + hands_flour + int(st.used.get("harina", 0)), int(st.produced.get("harina", 0)), "la harina cuadra")

## La cantera saca piedra de la nada (es lo producido) hasta llenar su pila; el aserradero hace tablones.
func test_la_cantera_y_el_aserradero() -> void:
	var st := _stocks(Vector3.ZERO, {"madera": 3})
	var s := Sites.new()
	var quarry := _taller(s, st, "cantera", Vector3(-25, 0, 0))
	var saw := _taller(s, st, "aserradero", Vector3(25, 0, 0))
	var pp := People.new()
	var a := _adult(pp, Vector3(-22, 0, 3))
	a.job = quarry
	var b := _adult(pp, Vector3(22, 0, 3))
	b.job = saw
	for id in [quarry, saw]:
		s.get_site(id)["cupo"] = 1
		s.get_site(id)["auto"] = false
	var sim := PeopleSim.new()
	sim.query = func(p0: Vector3, p1: Vector3) -> PackedVector3Array: return PackedVector3Array([p0, Vector3(p1.x, p0.y, p1.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	Clock.hour = 9.0
	for f in 20000:
		sim.step(1.0 / 30.0)
		if int(st.piles[_own(st, quarry)].n) >= 3 and int(st.piles[_own(st, saw)].n) >= 9: break
	assert_gte(int(st.piles[_own(st, quarry)].n), 3, "piedra de la cantera")
	assert_eq(int(st.produced.get("piedra", 0)), st.amount("piedra") + (1 if a.carry == "piedra" else 0), "la piedra de la cantera cuenta como picada")
	assert_eq(int(st.piles[_own(st, saw)].n), 9, "los tres troncos, nueve tablones")
	assert_eq(int(st.used.get("madera", 0)), 3, "los troncos se gastaron")
	assert_eq(st.amount("madera"), 0)
