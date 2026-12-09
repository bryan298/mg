extends GutTest
## La fase 13 de la auditoría de Gemini (9-dic, revision_gemini_fase_13.md): los puntajes del aldeano, cruzados. Lo que
## era un error (una tarea que no salva la vida le gana a una necesidad que mata, o un plan que no se corta cuando no hay
## nada que perder). Sin tocar números de equilibrio. Cada prueba cae con su arreglo deshecho.

func _adult(pp: People, at: Vector3 = Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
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

## Pilas de todo en `center` (una por tipo), con lo de `fill`.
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

# ── H13-06: la ida a buscar algo para su casa, con las manos vacías, la corta el hambre ───────────────────────────

func test_la_ida_a_buscar_leña_para_casa_la_corta_el_hambre() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := _stocks(Vector3(150, 0, 0), {"pescado": 20, "leña": 10})
	var pp := People.new()
	var p := _adult(pp, Vector3(10, 0, 0))
	p.home = hut
	p.needs.saciedad = 10.0
	var sim := _sim(pp, s, st)
	var wood := st.pile_of("leña", Vector3(150, 0, 0))
	var fish := st.pile_of("pescado", Vector3(150, 0, 0))
	var door := Sites.door_of(s.get_site(hut))
	var trip := func(pile: int, what: String) -> Array:
		var store := Plan.store_home(hut, door, "guarda %s en su choza" % what)
		if what == "leña": store["fuego"] = true
		return [Plan.go_to(Vector3(150, 0, 0), "va a la pila"), Plan.take(pile, Vector3(150, 0, 0), "agarra " + what, 2), Plan.go_to(door, "vuelve"), store]
	s.store_fuel(hut, "leña", 2)   # con fuego en su casa: la leña puede esperar
	p.plan = trip.call(wood, "leña")
	p.step = 0
	assert_true(sim._urgent(p), "con fuego en casa y las manos vacías, el hambre lo corta (antes seguía hasta la pila)")
	sim._urgent_cut.clear()
	p.plan = trip.call(fish, "pescado")
	p.step = 0
	assert_true(sim._urgent(p), "la comida para la despensa, igual: va a comer")
	sim._urgent_cut.clear()
	p.step = 2
	p.carry = "pescado"
	p.carry_n = 2
	assert_false(sim._urgent(p), "con lo cargado en la mano, lo lleva: cortado, volvería a la pila")
	sim._urgent_cut.clear()
	p.carry = ""
	p.carry_n = 0
	s.get_site(hut).erase("lena")   # su casa sin fuego: la leña es lo que lo salva del frío (como el corte por frío)
	s.get_site(hut).erase("carbon")
	p.plan = trip.call(wood, "leña")
	p.step = 0
	assert_eq(Sites.heat_of(s.get_site(hut)), 0.0)
	assert_true(sim._urgent(p), "a su casa sin fuego también: va a comer (la regla del 8-dic: con hambre fuerte, comer primero)")

func test_helado_con_hambre_y_la_casa_sin_leña_busca_leña() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := _stocks(Vector3(60, 0, 0), {"leña": 10, "pescado": 20})
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 5.0
	p.needs.saciedad = 24.0
	var ctx := {"hour": 10.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(hut))}
	var d := Decider.choose(p, ctx)
	assert_ne(String(d.why[0][0]), "abrigarse", "en la choza sin leña abrigarse no sirve: el tope del hambre bajaba la leña y abrigarse ganaba cada 3 s (%s)" % str(d.why.slice(0, 3)))
	assert_eq(String(d.why[0][0]), "comer", "con hambre fuerte, come primero (la regla del 8-dic)")
	p.needs.saciedad = 80.0
	assert_eq(String(Decider.choose(p, ctx).why[0][0]), "abastecer", "sin hambre, va por la leña")

# ── H13-07: ir a buscar un muerto lo corta el hambre; con el muerto al hombro, no ──────────────────────────────────

func test_ir_a_buscar_un_muerto_lo_corta_el_hambre() -> void:
	var s := Sites.new()
	var st := _stocks(Vector3(20, 0, 0), {"pescado": 20})
	var pp := People.new()
	var p := _adult(pp, Vector3(0, 0, 0))
	p.needs.saciedad = 10.0
	var sim := _sim(pp, s, st)
	var cem := Vector3(60, 0, 0)
	p.plan = [Plan.go_to(Vector3(40, 0, 0), "va hasta el muerto"), Plan.lift(7, Vector3(40, 0, 0), "lo levanta"), Plan.go_to(cem, "lo lleva"), Plan.bury(7, 99, 0, cem, "lo entierra")]
	p.step = 0
	assert_true(sim._urgent(p), "el muerto espera: va a comer")
	sim._urgent_cut.clear()
	p.step = 2
	p.carry = "cuerpo"
	p.carry_n = 100
	assert_false(sim._urgent(p), "con el muerto al hombro, no lo suelta")

# ── H13-01: helado y con la casa sin leña, no se va a dormir; y dormido, el frío lo despierta ─────────────────────

func _cold_world() -> Array:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(0, 0, 0))
	var st := _stocks(Vector3(20, 0, 0), {"leña": 10, "pescado": 20})
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.needs.calor = 10.0
	p.needs.descanso = 15.0
	return [s, hut, st, pp, p]

func test_helado_y_con_la_casa_sin_leña_no_se_va_a_dormir() -> void:
	var w := _cold_world()
	var s: Sites = w[0]
	var p: Person = w[4]
	var ctx := {"hour": 9.0, "camp": Vector3(40, 0, 40), "from": p.position, "stocks": w[2], "sites": s, "day": Clock.day, "home": s.get_site(w[1]), "air": -3.0, "bed": "su choza", "tent": Sites.door_of(s.get_site(w[1]))}
	var d := Decider.choose(p, ctx)
	assert_ne(String(d.why[0][0]), "dormir", "dormido en la casa fría se hela: antes dormir 0,95 le ganaba a buscar leña 0,91 (%s)" % str(d.why.slice(0, 3)))

func test_dormido_y_helado_en_la_casa_sin_fuego_se_despierta() -> void:
	var w := _cold_world()
	var p: Person = w[4]
	var sim := _sim(w[3], w[0], w[2])
	sim.air_c = -3.0
	p.plan = [Plan.sleep("duerme en su choza")]
	p.step = 0
	sim._run(p, 0.5)
	assert_ne(String(p.current_step().get("k", "")), "dormir", "con leña en una pila, se levanta a buscarla")
	p.needs.calor = 60.0
	p.plan = [Plan.sleep("duerme en su choza")]
	p.step = 0
	sim._run(p, 0.5)
	assert_eq(String(p.current_step().get("k", "")), "dormir", "sin estar helado, sigue durmiendo")

# ── H13-02: con hambre fuerte, curarse y reposar no le ganan a comer ───────────────────────────────────────────────

func test_con_hambre_fuerte_come_antes_que_ir_a_curarse() -> void:
	var s := Sites.new()
	var healer := _built(s, "curandera", Vector3(30, 0, 0))
	var st := _stocks(Vector3(4, 0, 0), {"pescado": 20, "nabo": 20})
	var pp := People.new()
	var p := _adult(pp, Vector3(0, 0, 0))
	p.health = 30.0
	p.wounded = true
	p.needs.saciedad = 24.9
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0,
		"care_hut": func(_x): return s.get_site(healer), "care_bed": func(_x): return []}
	var d := Decider.choose(p, ctx)
	assert_true(d.plan.any(func(st): return st.get("k") == "comer"), "come: antes curarse valía 0,81 y comer 0,806 (%s)" % str(d.why.slice(0, 3)))
	assert_false(d.plan.any(func(st): return st.get("k") == "curarse"))
	assert_eq(String(d.why[0][0]), "comer", "y el porqué dice lo que hace (H13-05: why[0] decía comer aunque fuera a curarse)")

# ── D1 (Delfina): el oficio no la manda a una pila que para ella quedó de lado ─────────────────────────────────────

func test_el_oficio_no_manda_a_la_pila_vetada() -> void:
	var s := Sites.new()
	var mill := _built(s, "molino", Vector3(0, 0, 0))
	var st := Stocks.new()
	st.setup([])
	var grain := st.add_pile("grano", Transform3D(Basis(), Vector3(8, 0, 0)), Vector3(7, 0, 0))
	st.deposit_at(grain, "grano", 10)
	for e in Sites.yard_piles(s.get_site(mill)): st.add_pile(e[0], e[1], e[2], mill, e[3])
	var rc: Dictionary = Crafts.recipes("molino")[0]
	assert_eq(String(Decider.craft_try(rc, s.get_site(mill), st).why), "", "con el grano a mano, muele")
	var vetoed := func(i: int) -> bool: return i != grain
	assert_ne(String(Decider.craft_try(rc, s.get_site(mill), st, vetoed).why), "", "con la pila del grano de lado para él, espera")

# ── H13-05: el porqué ordena por el puntaje exacto y pone primero lo elegido ───────────────────────────────────────

func test_el_porque_dice_lo_que_eligio() -> void:
	var r := Decider.ranked({"comer": 0.8062, "curarse": 0.81})
	assert_eq(String(r[0][0]), "curarse", "0,81 le gana a 0,806 aunque los dos se lean 0,81 (antes desempataba el orden alfabético)")
	assert_eq(float(r[0][1]), 0.81)
	var t := Decider.ranked({"campamento": 0.4, "plaza": 0.4}, "plaza")
	assert_eq(String(t[0][0]), "plaza", "en un empate exacto, primero lo que eligió el azar de _best")
