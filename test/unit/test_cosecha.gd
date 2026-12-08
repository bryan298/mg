extends GutTest
## El paso 9.1 (docs/ALDEANOS.md, 5.2): Cosechar, la primera orden del jugador. Lo marcado,
## las reservas, lo que da cada cosa, la mata que vuelve a dar, quién va y quién no, y el viaje
## entero en el bucle sin que nada se pierda.

var t: TerrainData
var plan: Dictionary

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)
	plan = VegetationPlanner.plan(t, 1234, false)

func _harvest() -> Harvest:
	var h := Harvest.new()
	h.build(plan)
	return h

func _first(h: Harvest, tipo: String) -> int:
	for i in h.nodes.size():
		if h.nodes[i].tipo == tipo: return i
	return -1

func _piles(center: Vector3) -> Array:
	var out: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		out.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	return out

func _sim(pp: People, h: Harvest, center: Vector3) -> PeopleSim:
	var s := PeopleSim.new()
	s.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	s.sync_paths = true
	s.setup(pp, null, RID(), center)
	s.stocks = Stocks.new()
	s.stocks.setup(_piles(center))
	s.harvest = h
	add_child_autofree(s)
	return s

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0}
	return p

# ── Lo marcado ──────────────────────────────────────────────────────────────

func test_salen_del_reparto_con_id_estable() -> void:
	var a := _harvest()
	var b := _harvest()
	assert_gt(a.nodes.size(), 100)
	assert_eq(a.nodes.size(), b.nodes.size())
	for tipo in ["arbol", "roca"]: assert_gte(_first(a, tipo), 0, "hay " + tipo)
	for i in mini(a.nodes.size(), 200): assert_eq(a.nodes[i].pos, b.nodes[i].pos, "el mismo id, la misma cosa")
	assert_eq(Harvest.type_of("pine_a"), "arbol")
	assert_eq(Harvest.type_of("columna_roca_a"), "", "las columnas del acantilado no se cosechan")

func test_marcar_reservar_y_cosechar_un_arbol() -> void:
	var h := _harvest()
	var id := _first(h, "arbol")
	assert_eq(h.nearest_free(t.spawn, 1), -1, "nada marcado, nada que hacer")
	assert_eq(h.mark([id], true), 1)
	assert_eq(h.nearest_free(t.spawn, 1), id)
	assert_true(h.reserve(id, 7))
	assert_false(h.reserve(id, 8), "otro no va a lo reservado")
	assert_eq(h.nearest_free(t.spawn, 1), -1)
	assert_eq(h.take(id, 8, 1), {}, "quien no lo reservó no se lo lleva")
	assert_eq(h.take(id, 7, 1), {"da": "madera", "n": 1})
	assert_true(h.gone.has(id), "el árbol no está más")
	assert_eq(h.take(id, 7, 1), {}, "dos veces no")
	assert_eq(h.mark([id], true), 0, "lo talado no se marca")

func test_la_mata_de_bayas_vuelve_a_dar() -> void:
	var h := Harvest.new()
	h.build({"mata_bayas": [Transform3D(Basis(), Vector3(10, 0, 10))]})
	h.mark([0], true)
	assert_eq(h.take(0, 1, 3), {"da": "bayas", "n": 4})
	assert_false(h.gone.has(0), "la mata queda")
	assert_false(h.ready(0, 3 + PeopleBalance.BERRY_REGROW_DAYS - 1))
	assert_true(h.ready(0, 3 + PeopleBalance.BERRY_REGROW_DAYS), "vuelve a dar en una estación")
	var winter := GameClock.DAYS_PER_SEASON * 3 + 2
	assert_eq(GameClock.season_of(winter), 3)
	assert_false(h.ready(0, winter), "en invierno no hay bayas")

func test_lo_marcado_y_lo_cosechado_se_guarda() -> void:
	var h := _harvest()
	h.mark([0, 1, 2], true)
	h.reserve(1, 5)
	h.take(1, 5, 2)
	var q := _harvest()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"c": h.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.c)
	assert_eq(q.marked.keys().size(), 2)
	assert_true(q.marked.has(0) and q.marked.has(2))
	assert_eq(q.gone.size() + q.picked.size(), 1)

# ── Quién va ────────────────────────────────────────────────────────────────

func _ctx(h: Harvest, st: Stocks, hour: float) -> Dictionary:
	return {"hour": hour, "camp": t.spawn, "from": t.spawn, "stocks": st, "harvest": h, "day": 1}

func test_los_peones_van_a_lo_marcado_y_los_chicos_no() -> void:
	var h := _harvest()
	var st := Stocks.new()
	st.setup(_piles(t.spawn))
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	assert_eq(Decider.choose(p, _ctx(h, st, 10.0)).why[0][0], "campamento", "sin nada marcado, espera")
	h.mark([_first(h, "arbol")], true)
	var d := Decider.choose(p, _ctx(h, st, 10.0))
	assert_eq(d.why[0][0], "cosechar")
	assert_eq(d.reserve_node, _first(h, "arbol"))
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "trabajar", "ir", "dejar"])
	var kid := Person.new()
	kid.born = Person.born_for(9.0, 1.0)
	assert_ne(Decider.choose(kid, _ctx(h, st, 10.0)).why[0][0], "cosechar", "los chicos no trabajan")
	assert_eq(Decider.choose(p, _ctx(h, st, 22.0)).why[0][0], "cosechar", "de noche también (la noche es solo visual, 7-dic)")
	p.needs = {"saciedad": 10.0}
	assert_eq(Decider.choose(p, _ctx(h, st, 10.0)).why[0][0], "comer", "el hambre fuerte primero")

# ── En el bucle ─────────────────────────────────────────────────────────────

func test_va_tala_y_trae_el_tronco_sin_perder_nada() -> void:
	var h := _harvest()
	var id := _first(h, "arbol")
	var tree: Vector3 = h.nodes[id].pos
	var pp := People.new()
	var p := _adult(pp, tree + Vector3(4, 0, 0))
	var s := _sim(pp, h, tree + Vector3(12, 0, 0))
	h.mark([id], true)
	Clock.hour = 10.0
	var start_food := s.stocks.total()
	for f in 1800:   # 60 s
		s.step(1.0 / 30.0)
		if s.stocks.amount("madera") > 0: break
	assert_eq(s.stocks.amount("madera"), 1, "el tronco llegó a la pila")
	assert_true(h.gone.has(id))
	assert_eq(p.carry, "")
	assert_eq(s.stats.harvested, 1)
	assert_eq(s.stocks.total(), start_food, "la comida, igual")

func test_las_bayas_se_juntan_y_se_comen() -> void:
	var h := Harvest.new()
	var bush := t.spawn + Vector3(10, 0, 0)
	h.build({"mata_bayas": [Transform3D(Basis(), bush)]})
	var pp := People.new()
	var p := _adult(pp, t.spawn)
	var s := _sim(pp, h, t.spawn)
	for pl in s.stocks.piles: pl.n = 0   # no queda nada de lo salvado
	h.mark([0], true)
	Clock.hour = 10.0
	for f in 1500: s.step(1.0 / 30.0)
	assert_eq(s.stocks.produced.get("bayas", 0), 4, "juntó una mata")
	p.needs = {"saciedad": 10.0, "hidratacion": 100.0, "descanso": 100.0}
	s.interrupt(p)
	for f in 1200: s.step(1.0 / 30.0)
	assert_gt(p.meals.count("bayas"), 0, "y se comen")
	assert_eq(s.stocks.total() + s.stocks.eaten_total() + s.stocks.spoiled_total() + (s.sites.stored_food() if s.sites else 0) + (1 if PeopleBalance.FOODS.has(p.carry) else 0), s.stocks.produced_food(), "nada se pierde")

func test_interrumpido_con_la_carga_vuelve_a_la_pila() -> void:
	var h := _harvest()
	var id := _first(h, "arbol")
	var tree: Vector3 = h.nodes[id].pos
	var pp := People.new()
	var p := _adult(pp, tree + Vector3(4, 0, 0))
	var s := _sim(pp, h, tree + Vector3(30, 0, 0))
	h.mark([id], true)
	Clock.hour = 10.0
	for f in 1200:
		s.step(1.0 / 30.0)
		if p.carry != "": break
	assert_eq(p.carry, "madera", "lo lleva")
	s.interrupt(p)
	assert_eq(p.carry, "")
	assert_eq(s.stocks.amount("madera"), 1, "volvió a la pila: nada se pierde")
	assert_eq(s.stocks.produced.get("madera", 0), 1)

func test_dos_no_van_al_mismo_arbol() -> void:
	var h := _harvest()
	var id := _first(h, "arbol")
	var tree: Vector3 = h.nodes[id].pos
	var pp := People.new()
	var a := _adult(pp, tree + Vector3(3, 0, 0))
	var b := _adult(pp, tree + Vector3(-3, 0, 0))
	var s := _sim(pp, h, tree + Vector3(12, 0, 0))
	h.mark([id], true)
	Clock.hour = 10.0
	s.step(1.0 / 30.0)
	var working := [a, b].filter(func(p): return p.why.size() > 0 and p.why[0][0] == "cosechar")
	assert_eq(working.size(), 1, "uno va, el otro espera")
	for f in 1800: s.step(1.0 / 30.0)
	assert_eq(s.stocks.amount("madera"), 1)
	for p in [a, b]: assert_false(p.plan.is_empty() and not p.walking, p.name + " no quedó trabado")

## La roca con su forma (pulido de los aldeanos, 3-dic): el que pica se para al borde de la
## PIEDRA, no de un círculo de 1,1 × escala; y la navegación recorta la misma elipse, un poco
## más chica que donde se para (si no, el lugar quedaría adentro de lo recortado).
func test_la_roca_tiene_su_forma_y_se_pica_desde_el_borde() -> void:
	# Una roca de 2 × 1 m (medios anchos 1 y 0,5) a escala 2, girada 90°: queda de 2 m en z y 4 m en x… girada
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 2.0), Vector3(50, 0, 50))
	var fp := [0.0, 0.0, 1.0, 0.5]
	var h := Harvest.new()
	h.build({"roca_b": [xf]}, {"roca_b": fp})
	var n: Dictionary = h.nodes[0]
	assert_almost_eq(float(n.hx), 2.0, 0.001)
	assert_almost_eq(float(n.hz), 1.0, 0.001)
	assert_almost_eq(float(n.r), 2.0, 0.001, "el círculo que la contiene, para la obra y el ícono")
	# Girada 90°: el largo (x del modelo) queda sobre z del mundo
	assert_almost_eq(Harvest.edge(n, Vector3(0, 0, 1)), 2.0, 0.01)
	assert_almost_eq(Harvest.edge(n, Vector3(1, 0, 0)), 1.0, 0.01)
	var from_x := h.stand_point(0, Vector3(80, 0, 50))
	assert_almost_eq(from_x.x - 50.0, 1.0 + Harvest.ROCK_REACH, 0.01, "del lado angosto, al borde y no a 2,75 m del centro")
	var from_z := h.stand_point(0, Vector3(50, 0, 80))
	assert_almost_eq(from_z.z - 50.0, 2.0 + Harvest.ROCK_REACH, 0.01)
	# La navegación: la misma elipse con el margen, y donde se para queda afuera de lo recortado
	var obs := NavBuilder.obstacle_list({"roca_b": [xf]}, {"roca_b": fp})
	assert_eq(obs.size(), 1)
	var ring := NavBuilder.shape_of(obs[0])
	var far := 0.0
	for q in ring: far = maxf(far, Vector2(q.x - 50.0, q.z - 50.0).length())
	assert_almost_eq(far, 2.0 + Harvest.ROCK_PAD, 0.05)
	assert_true(Harvest.ROCK_REACH > Harvest.ROCK_PAD, "se para afuera de lo que recorta la malla")
	# Sin huella (las pruebas viejas, una partida sin vista): el círculo de siempre
	var plain := Harvest.new()
	plain.build({"roca_b": [xf]})
	assert_almost_eq(float(plain.nodes[0].r), 2.2, 0.001)
	assert_eq(NavBuilder.obstacle_list({"roca_b": [xf]}).size(), 1)

## Lo que queda de lo cosechado (FellingView, pulido del 3-dic): un tocón por árbol talado, del
## tamaño de su especie; piedritas por roca picada, adentro de su huella; nada debajo de una obra.
func test_quedan_tocones_y_piedritas_y_no_debajo_de_una_obra() -> void:
	var tree := Transform3D(Basis(), Vector3(10, 0, 10))
	var rock := Transform3D(Basis().scaled(Vector3.ONE * 2.0), Vector3(30, 0, 30))
	var plan_l := {"birch_large": [tree], "oak_small": [Transform3D(Basis(), Vector3(50, 0, 50))], "roca_a": [rock]}
	var h := Harvest.new()
	h.build(plan_l, {"roca_a": [0.0, 0.0, 0.5, 0.5]})
	for i in h.nodes.size(): h.gone[i] = true
	var base_of := func(kind: String, idx: int) -> Transform3D: return plan_l[kind][idx]
	var out := FellingView.leftovers(h, base_of, [])
	var stumps := out.filter(func(e): return e[0] == FellingView.STUMP_KIND)
	var stones := out.filter(func(e): return e[0] in FellingView.RUBBLE_KINDS)
	assert_eq(stumps.size(), 2, "un tocón por árbol")
	assert_between(stones.size(), 3, 5, "unas piedritas por roca")
	for e in stones:
		var q: Vector3 = (e[1] as Transform3D).origin
		assert_true(Vector2(q.x - 30.0, q.z - 30.0).length() <= 1.0 + 0.001, "adentro de la huella de la roca (1 m)")
	assert_true(FellingView.stump_size("birch_large") < FellingView.stump_size("oak_large"), "el abedul tiene el tronco más fino")
	assert_true(FellingView.stump_size("oak_small") < FellingView.stump_size("oak_large"))
	# Lo mismo dos veces: sale de los datos (no del azar), así al cargar queda igual
	assert_eq(str(FellingView.leftovers(h, base_of, [])), str(out))
	# Una obra encima del abedul: ese tocón no va
	var under := FellingView.leftovers(h, base_of, [[Vector3(10, 0, 10), 3.0]])
	assert_eq(under.filter(func(e): return e[0] == FellingView.STUMP_KIND).size(), 1)

## El árbol cae acelerando, pega y rebota apenas, y queda acostado.
func test_el_arbol_cae_acelerando_y_queda() -> void:
	assert_eq(FellingView.fall_angle(0.0), 0.0)
	var a1 := FellingView.fall_angle(FellingView.FALL_S * 0.25)
	var a2 := FellingView.fall_angle(FellingView.FALL_S * 0.5)
	assert_true(a2 - a1 > a1, "acelera: la segunda cuarta cae más que la primera")
	assert_almost_eq(FellingView.fall_angle(FellingView.FALL_S), FellingView.FALL_DEG, 0.01)
	for k in 20:
		var t := FellingView.FALL_S + k * 0.1
		assert_between(FellingView.fall_angle(t), FellingView.FALL_DEG - 5.0, FellingView.FALL_DEG + 0.001, "el rebote es chico")
	assert_almost_eq(FellingView.fall_angle(FellingView.FALL_S + 3.0), FellingView.FALL_DEG, 0.05, "y queda")

## La obra se levanta de abajo hacia arriba: con el primer golpe, las soleras; entera al final.
func test_la_obra_se_levanta_de_abajo_hacia_arriba() -> void:
	assert_almost_eq(SitesView.rise_height(0.0), 0.12, 0.001)
	assert_almost_eq(SitesView.rise_height(1.0), 1.0, 0.001)
	assert_almost_eq(SitesView.rise_height(2.0), 1.0, 0.001)
	assert_true(SitesView.rise_height(0.6) > SitesView.rise_height(0.3))

## La mata juntada se queda sin bayas hasta el día en que vuelve a dar (FellingView.fruit_on;
## lo que se dibuja lo mira la sonda: sin pantalla el MultiMesh no guarda datos por planta).
func test_la_mata_juntada_queda_sin_bayas_hasta_que_vuelve_a_dar() -> void:
	var h := Harvest.new()
	h.build({"mata_bayas": [Transform3D(Basis(), Vector3(10, 0, 10))]})
	assert_true(FellingView.fruit_on(h, 0, 3), "con bayas al empezar")
	h.mark([0], true)
	assert_true(h.reserve(0, 7))
	assert_false(h.take(0, 7, 3).is_empty(), "la junta")
	assert_false(FellingView.fruit_on(h, 0, 3), "juntada: sin bayas")
	assert_false(FellingView.fruit_on(h, 0, 3 + PeopleBalance.BERRY_REGROW_DAYS - 1))
	assert_true(FellingView.fruit_on(h, 0, 3 + PeopleBalance.BERRY_REGROW_DAYS), "y vuelven")

## La mata que junta la recolectora en su oficio vuelve a dar antes (la auditoría del 7-dic: cerca del pueblo hay
## pocas matas y con una estación de espera la choza casi no daba).
func test_la_recolectora_cuida_las_matas() -> void:
	var h := Harvest.new()
	h.nodes = [{"tipo": "bayas", "pos": Vector3.ZERO, "r": 0.5}, {"tipo": "bayas", "pos": Vector3(3, 0, 0), "r": 0.5}]
	h.mark([1], true)
	assert_false(h.take(0, 1, 3, true).is_empty(), "la recolectora la junta")
	assert_false(h.take(1, 2, 3, false).is_empty(), "un peón junta la marcada")
	assert_true(h.ready(0, 3 + PeopleBalance.BERRY_TENDED_DAYS), "la cuidada vuelve en %d días" % PeopleBalance.BERRY_TENDED_DAYS)
	assert_false(h.ready(1, 3 + PeopleBalance.BERRY_TENDED_DAYS), "la otra, no")
	assert_true(h.ready(1, 3 + PeopleBalance.BERRY_REGROW_DAYS))
