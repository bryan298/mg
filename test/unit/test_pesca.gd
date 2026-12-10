extends GutTest
## El paso 11b (docs/ALDEANOS.md): la pesca. Los lugares de pesca en la orilla (ShorePlanner).

## Una costa de prueba: tierra a la izquierda y mar a la derecha (desde x ≈ 53), con una
## barranca al norte y un charco tierra adentro.
func _coast() -> TerrainData:
	var t := TerrainData.new(40, 2.0)
	t.sea_level = 0.0
	for iz in 41:
		for ix in 41:
			var x := ix * 2.0
			var h := 2.0 - (x - 40.0) * 0.15                         # baja suave (8°) y entra al mar en x ≈ 53
			if iz > 32: h = 1.5 + float(iz - 32) * 3.0                  # la barranca, al norte
			t.heights[t.idx(ix, iz)] = h
	# Un charco tierra adentro (apenas abajo del nivel del mar, en una hondonada chica)
	t.heights[t.idx(10, 10)] = -0.1
	return t

func test_los_lugares_de_pesca_estan_en_la_orilla_mirando_al_agua() -> void:
	var t := _coast()
	var spots := ShorePlanner.fishing_spots(t, 5.0)
	# (Afuera del mapa el terreno es mar hondo: los bordes de la costa de prueba también son orilla)
	var east := 0
	for s in spots:
		var p: Vector3 = s.pos
		var m: Vector3 = s.mira
		assert_false(t.is_water(p.x, p.z), "se para en tierra seca")
		assert_true(t.is_water(m.x, m.z), "mira al agua")
		assert_true(t.water_level_at(m.x, m.z) - t.get_height(m.x, m.z) >= ShorePlanner.SHORE_DEPTH, "agua honda, no un charco")
		assert_almost_eq(p.y, t.ground_height(p.x, p.z), 0.01, "parado en el suelo")
		assert_eq(s.agua, "mar")
		assert_false(Vector2(p.x, p.z).distance_to(Vector2(20, 20)) < 6.0, "el charco no da peces")
		if p.x > 40.0 and p.x < 56.0 and p.z > 4.0 and p.z < 60.0:   # la costa este, la de verdad
			east += 1
			assert_true(m.x > p.x, "en la costa este, el agua está al este")
		assert_false(p.z > 66.0 and p.x > 40.0, "arriba de la barranca no hay lugar de pesca")
	assert_true(east >= 6, "la costa este (56 m) tiene sus lugares (%d)" % east)
	for i in spots.size():
		for j in range(i + 1, spots.size()):
			var a: Vector3 = spots[i].pos
			var b: Vector3 = spots[j].pos
			assert_true(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) >= 5.0 - 0.001, "uno cada 5 m")
	assert_eq(ShorePlanner.fishing_spots(t, 5.0), spots, "siempre los mismos")

## Una choza del pescador terminada con su pila, y dos lugares de pesca en su zona (al final de
## la cosecha, después de un árbol del reparto).
func _fishing_world() -> Dictionary:
	var h := Harvest.new()
	h.build({"pine_large": [Transform3D(Basis(), Vector3(60, 0, 60))]})
	var tree_id := 0
	h.add_fishing([{"pos": Vector3(10, 0, 0), "mira": Vector3(13, 0, 0), "agua": "mar"},
		{"pos": Vector3(10, 0, 6), "mira": Vector3(13, 0, 6), "agua": "mar"}])
	var s := Sites.new()
	var hut := s.place("pescador", Vector3(0, 0, 0))
	s.get_site(hut).estado = "lista"
	var st := Stocks.new()
	st.setup([])
	for e in Sites.yard_piles(s.get_site(hut)): st.add_pile(e[0], e[1], e[2], hut)
	return {"h": h, "s": s, "hut": hut, "st": st, "tree": tree_id}

func test_los_lugares_de_pesca_van_al_final_y_no_se_marcan() -> void:
	var w := _fishing_world()
	var h: Harvest = w.h
	assert_eq(h.nodes[w.tree].tipo, "arbol", "lo del reparto conserva su id")
	assert_eq(h.nodes[1].tipo, "pesca", "la pesca, después")
	assert_eq(h.mark([1, 2], true), 0, "la pesca no se marca: es del pescador")
	assert_eq(h.in_rect(Rect2(-1000, -1000, 2000, 2000), func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)), [w.tree], "la herramienta no la agarra")
	assert_eq(h.stand_point(1, Vector3(-30, 0, 0)), Vector3(10, 0, 0), "se para en el lugar mismo, en la orilla")
	assert_eq(h.mark_pos(1), Vector3(13, 0, 0), "el medallón va sobre el agua")

func test_pescar_deja_el_lugar_descansando_y_se_guarda() -> void:
	var w := _fishing_world()
	var h: Harvest = w.h
	assert_true(h.reserve(1, 7, true))
	var got := h.take(1, 7, 1, true, 30.0)
	assert_eq(got, {"da": "pescado_fresco", "n": int(PeopleBalance.HARVEST.pesca.n)})
	assert_eq(int(PeopleBalance.HARVEST.pesca.n), 3, "tres por rato (5-dic)")
	assert_false(h.ready(1, 1, 30.0 + PeopleBalance.FISH_REST_H - 0.1), "descansa unas horas")
	assert_true(h.ready(1, 1, 30.0 + PeopleBalance.FISH_REST_H + 0.1), "y después vuelve a dar")
	assert_eq(h.nearest_in(Vector3.ZERO, 22.0, "pesca", Vector3.ZERO, 1, 31.0), 2, "mientras tanto, el otro lugar")
	var back := Harvest.new()
	back.build({"pine_large": [Transform3D(Basis(), Vector3(60, 0, 60))]})
	back.add_fishing([{"pos": Vector3(10, 0, 0), "mira": Vector3(13, 0, 0), "agua": "mar"},
		{"pos": Vector3(10, 0, 6), "mira": Vector3(13, 0, 6), "agua": "mar"}])
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"c": h.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.c)
	assert_false(back.ready(1, 1, 31.0), "el descanso se guarda")
	assert_false(back.gone.has(1), "el lugar no se gasta")

func test_el_pescador_pesca_mirando_al_agua() -> void:
	var w := _fishing_world()
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = Vector3(2, 0, 2)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.job = w.hut
	var ctx := {"hour": 10.0, "camp": Vector3(-30, 0, 0), "from": p.position, "stocks": w.st, "harvest": w.h, "sites": w.s,
		"day": 3, "now": 10.0, "water": [], "job": w.s.get_site(w.hut)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	var work: Dictionary = d.plan[1]
	assert_eq(work.k, "trabajar")
	assert_eq(work.anim, "pescar")
	assert_eq(Plan.facing(work), Vector2(13, 0) if int(work.nodo) == 1 else Vector2(13, 6), "mira al agua, no al lugar")
	var s0: float = PeopleBalance.HARVEST.pesca.s
	assert_true(float(work.s) >= s0 * 0.74 and float(work.s) <= s0 * 1.31, "cuánto tarda en picar es de cada vez (%.1f)" % float(work.s))
	assert_eq(d.plan[3].k, "dejar", "y lo lleva a la pila de la choza")
	ctx.day = GameClock.DAYS_PER_SEASON * 3 + 2
	var dw := Decider.choose(p, ctx)
	assert_true(float(dw.plan[1].s) >= s0 * 0.74 and float(dw.plan[1].s) <= s0 * 1.31, "en invierno tarda lo mismo: no pasa horas sentado al frío (el revisor del 9-dic)")
	# Con los dos lugares descansando, espera y dice por qué
	w.h.rested[1] = 50.0
	w.h.rested[2] = 50.0
	ctx.day = 3
	var di := Decider.choose(p, ctx)
	assert_eq(di.why[0][0], "puesto")
	assert_string_contains(Plan.describe(di.plan[1]), "peces")

func test_el_pescado_fresco_no_tiene_pila_en_el_campamento() -> void:
	assert_false("pescado_fresco" in PeopleBalance.camp_kinds(PeopleBalance.FOODS))
	assert_eq(PeopleBalance.camp_kinds(PeopleBalance.FOODS).size(), 5, "las cinco de siempre: el campamento no cambia")
	assert_true("pescador" in Jobs.FIRST, "es comida: el automático la llena primero")
	assert_eq(VillagerCard.carry_words("pescado_fresco", 1), "un pescado")


# ── Lo que encontró el revisor en la pesca (3-dic) ──────────────────────────

## Al cargar una partida, el que estaba pescando sigue pescando (antes pasaba a "talar" el agua).
func test_al_cargar_sigue_pescando() -> void:
	var plan := [Plan.work(3, 28.0, "pescar", Vector3(13, 0, 0), "pesca", 5)]
	var back := Plan.sanitize(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": {"plan": plan}}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p.plan)
	assert_eq(back[0].anim, "pescar")
	assert_eq(Plan.sanitize([{"k": "trabajar", "nodo": 1, "s": 5.0, "anim": "bailar"}])[0].anim, "talar", "lo que no se conoce sigue siendo talar")

## En invierno los lagos se congelan: ahí no se pesca; en el mar sí.
func test_en_invierno_el_lago_está_helado() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "lago"}, {"pos": Vector3(0, 0, 6), "mira": Vector3(3, 0, 6), "agua": "mar"}])
	var winter := GameClock.DAYS_PER_SEASON * 3 + 2
	assert_true(h.ready(0, 3) and h.ready(1, 3), "en primavera, los dos")
	assert_false(h.ready(0, winter), "el lago, helado")
	assert_true(h.ready(1, winter), "el mar no se hiela")
	assert_eq(h.why_none(Vector3.ZERO, 3.0, "pesca", winter, 10.0), "helado")

## Por qué no hay nada para hacer, dicho como corresponde.
func test_por_qué_no_hay_pesca() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "mar"}])
	assert_eq(h.why_none(Vector3.ZERO, 5.0, "pesca", 3, 10.0), "", "hay")
	h.reserve(0, 9, true)
	assert_eq(h.why_none(Vector3.ZERO, 5.0, "pesca", 3, 10.0), "ocupado")
	h.release(9)
	h.rested[0] = 20.0
	assert_eq(h.why_none(Vector3.ZERO, 5.0, "pesca", 3, 10.0), "descansa")
	h.rested.clear()
	h.mark_unreachable(0, 30.0)
	assert_eq(h.why_none(Vector3.ZERO, 5.0, "pesca", 3, 10.0), "lejos")
	assert_eq(h.why_none(Vector3(100, 0, 0), 5.0, "pesca", 3, 10.0), "nada")

## Nadie pesca adentro de una choza: los lugares que tapa una obra no sirven (y vuelven si se cancela).
func test_los_lugares_tapados_por_una_obra() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "mar"}, {"pos": Vector3(0, 0, 8), "mira": Vector3(3, 0, 8), "agua": "mar"}])
	h.cover_with([[Vector3(0.5, 0, 0.5), 2.9]])
	assert_false(h.ready(0, 3), "el de abajo de la choza, no")
	assert_true(h.ready(1, 3), "el otro, sí")
	assert_eq(h.nearest_in(Vector3.ZERO, 22.0, "pesca", Vector3.ZERO, 3, 1.0), 1)
	h.cover_with([])
	assert_true(h.ready(0, 3), "cancelada la obra, vuelve")

## La pila de la choza del pescador no puede caer en el agua.
func test_la_pila_no_cae_en_el_agua() -> void:
	var t := TerrainData.new(20, 2.0)
	t.sea_level = 0.0
	for iz in 21:
		for ix in 21:
			t.heights[t.idx(ix, iz)] = 1.0 if ix * 2.0 < 22.5 else -1.0   # tierra hasta x = 22.5, después el mar
	assert_false(Sites.piles_on_water({"tipo": "pescador", "pos": Vector3(15, 0, 20), "yaw": 0.0}, t), "lejos del agua: bien")
	assert_true(Sites.piles_on_water({"tipo": "pescador", "pos": Vector3(20.5, 0, 20), "yaw": 0.0}, t), "la pila (a 2,7 m) cae en el mar")

## De noche se deja de pescar: el que estaba pescando recoge la caña (el pez no picó; no se pierde
## nada). Antes una pesca empezada al atardecer seguía hasta medianoche.
func test_de_noche_sigue_pescando() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(10, 0, 0), "mira": Vector3(13, 0, 0), "agua": "mar"}])
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = Vector3(10, 0, 0)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3(0, 0, 0))
	sim.harvest = h
	sim.tents = [Vector3(1, 0, 1)]
	add_child_autofree(sim)
	h.reserve(0, p.id, true)
	p.plan = [Plan.work(0, 40.0, "pescar", Vector3(13, 0, 0), "pesca", 1)]
	p.step = 0
	var keep := Clock.hour
	Clock.hour = 23.0
	for f in 30: sim.step(1.0 / 30.0)
	Clock.hour = keep
	assert_true(p.plan.any(func(s): return s.get("anim") == "pescar"), "sigue pescando de noche (la noche es solo visual, 7-dic)")
	assert_eq(h.reserved_by(p.id), 0, "con su lugar")
	assert_eq(p.carry, "", "sin pescado de la nada")

## Lo que tapa una obra llega a las esquinas de su planta (con el margen de la malla): un círculo
## del radio dejaba lugares de pesca adentro de las paredes (segunda mirada del revisor).
func test_lo_que_tapa_una_obra_llega_a_las_esquinas() -> void:
	for tipo in Sites.BUILDINGS:
		var info: Dictionary = Sites.BUILDINGS[tipo]
		if info.has("solido"):
			var corner := Vector2(float(info.solido[0]) * 0.5 + Sites.SOLID_PAD, float(info.solido[1]) * 0.5 + Sites.SOLID_PAD).length()
			assert_true(Sites.cover_radius(tipo) > corner, "%s: %.2f > %.2f" % [tipo, Sites.cover_radius(tipo), corner])
	assert_true(Sites.cover_radius("deposito") > 3.87, "el depósito, hasta las esquinas de su cerca")

## El muelle (el revisor, tercera mirada): dos chozas vecinas no comparten uno, el que está se
## queda mientras su lugar sirva, y una obra encima lo corre al siguiente lugar libre.
func test_los_muelles_de_las_chozas() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "mar"},
		{"pos": Vector3(0, 0, 5), "mira": Vector3(3, 0, 5), "agua": "mar"},
		{"pos": Vector3(0, 0, 10), "mira": Vector3(3, 0, 10), "agua": "mar"}])
	var a: int = h.nodes.size() - 3
	# Dos chozas con el mismo lugar más cerca: la segunda toma otro
	var huts := [[1, Vector3(-3, 0, 1)], [2, Vector3(-3, 0, -1)]]
	var got := SitesView.assign_piers(h, huts, {})
	assert_eq(got.get(1), a, "la primera toma el más cerca")
	assert_ne(got.get(2), got.get(1), "la segunda no se monta encima")
	assert_eq(got.get(2), a + 1)
	# El que está se queda aunque ahora haya otro igual de cerca
	var kept := SitesView.assign_piers(h, [[1, Vector3(-3, 0, 5)]], {1: a})
	assert_eq(kept.get(1), a, "no salta de lugar si el suyo sigue sirviendo")
	# Una obra tapa el lugar del muelle: se corre al siguiente libre
	h.cover_with([[Vector3(0, 0, 0), 2.0]])
	var moved := SitesView.assign_piers(h, [[1, Vector3(-3, 0, 1)]], {1: a})
	assert_eq(moved.get(1), a + 1, "el muelle tapado se corre")
	# No salta a otra costa: más allá de la zona de la choza, sin muelle
	assert_false(SitesView.assign_piers(h, [[1, Vector3(-3, 0, 1)]], {1: a}, 3.5).has(1), "el libre está a 5 m y la zona es de 3,5")
	assert_false(SitesView.assign_piers(h, [[1, Vector3(-30, 0, 0)]], {1: a + 1}, 22.0).has(1), "el suyo quedó lejos: se quita")
	# Sin lugar libre, sin muelle
	h.cover_with([[Vector3(0, 0, 5), 20.0]])
	assert_false(SitesView.assign_piers(h, [[1, Vector3(-3, 0, 1)]], {1: a}).has(1))

## El tope por puesto (9-dic, el usuario, como Manor Lords): con la pila de su choza llena (24 de pescado) deja de pescar
## y espera en el puesto, diciendo por qué; con lugar, pesca.
func test_con_su_pila_llena_el_pescador_espera() -> void:
	var w := _fishing_world()
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = Vector3(2, 0, 2)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.job = w.hut
	var own := -1
	for i in w.st.piles.size():
		if int(w.st.piles[i].get("obra", -1)) == int(w.hut) and String(w.st.piles[i].tipo) == "pescado_fresco": own = i
	assert_gte(own, 0, "la choza tiene su pila")
	var ctx := {"hour": 10.0, "camp": Vector3(-30, 0, 0), "from": p.position, "stocks": w.st, "harvest": w.h, "sites": w.s,
		"day": 3, "now": 10.0, "water": [], "job": w.s.get_site(w.hut)}
	w.st.deposit_at(own, "pescado_fresco", 23)
	assert_eq(Decider.choose(p, ctx).why[0][0], "oficio", "con 23, pesca")
	w.st.deposit_at(own, "pescado_fresco", 1)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "puesto", "con 24 (la pila llena), espera")
	assert_true(d.plan.any(func(st): return "llena" in String(st.get("que", ""))), "y dice por qué: %s" % str(d.plan.map(func(st): return st.get("que", ""))))

func test_el_tope_es_de_todos_los_puestos_que_producen() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	for tipo in PeopleBalance.CAPPED_JOBS + ["granja", "lenera"]:
		var id := s.place(tipo, Vector3(0, 0, 0))
		var site := s.get_site(id)
		var kind := String(Sites.BUILDINGS[tipo].pilas[0][0])
		var i := st.add_pile(kind, Transform3D(), Vector3.ZERO, id)
		st.deposit_at(i, kind, Crafts.FULL - 1)
		assert_eq(Decider.full_pile_why(st, site), "", "%s: con %d, trabaja" % [tipo, Crafts.FULL - 1])
		st.deposit_at(i, kind, 1)
		if tipo in ["granja", "lenera"]: assert_eq(Decider.full_pile_why(st, site), "", "%s sin tope: la cosecha no espera / la leñera la para su meta de invierno" % tipo)
		else: assert_ne(Decider.full_pile_why(st, site), "", "%s: con %d (el tope de los talleres), espera" % [tipo, Crafts.FULL])

## El aviso del puesto lleno: dice quién lo vacía. Un taller con dos recetas avisa recién con las dos llenas.
func test_el_aviso_del_puesto_lleno() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var fish := s.place("pescador", Vector3(0, 0, 0))
	var pf := st.add_pile("pescado_fresco", Transform3D(), Vector3.ZERO, fish)
	assert_true(Decider.full_output(st, s.get_site(fish)).is_empty(), "vacía, nada")
	st.deposit_at(pf, "pescado_fresco", Crafts.FULL)
	var f := Decider.full_output(st, s.get_site(fish))
	assert_eq(String(f.get("tipo", "")), "pescado_fresco")
	assert_string_contains(Decider.full_job_text(s.get_site(fish), "pescado_fresco", int(f.n)), "un granero cerca la vacía")
	assert_string_contains(Decider.full_job_text(s.get_site(fish), "pescado_fresco", int(f.n)), "La choza del pescador está llena")
	var wood := s.place("lenador", Vector3(30, 0, 0))
	assert_string_contains(Decider.full_job_text(s.get_site(wood), "madera", 24), "un depósito cerca la vacía")   # la tanda de almacenes: el depósito tiene gente
	var salt := s.place("saladero", Vector3(120, 0, 0))
	assert_string_contains(Decider.full_job_text(s.get_site(salt), "pescado", 24), "El saladero está lleno", "lleno o llena según el edificio (el revisor)")
	var saw := s.place("aserradero", Vector3(60, 0, 0))
	assert_string_contains(Decider.full_job_text(s.get_site(saw), "tablones", 24), "un almacén cerca la vacía")
	var smoke := s.place("ahumadero", Vector3(90, 0, 0))
	var pc := st.add_pile("carne_ahumada", Transform3D(), Vector3.ZERO, smoke)
	var pp := st.add_pile("pescado_ahumado", Transform3D(), Vector3.ZERO, smoke)
	st.deposit_at(pp, "pescado_ahumado", Crafts.FULL)
	assert_true(Decider.full_output(st, s.get_site(smoke)).is_empty(), "con el pescado ahumado lleno todavía ahuma carne: no avisa")
	st.deposit_at(pc, "carne_ahumada", Crafts.FULL)
	assert_false(Decider.full_output(st, s.get_site(smoke)).is_empty(), "con las dos llenas, avisa")
	assert_false(Decider.full_output(st, s.get_site(fish), int(Crafts.FULL * 0.9)).is_empty(), "lleno también cuenta para el 90 %")

## En invierno sale un tercio del pescado (el usuario, 9-dic): cada pesca da 1 en vez de 3.
func test_en_invierno_cada_pesca_da_un_tercio() -> void:
	var w := _fishing_world()
	var summer := 3
	var winter := GameClock.DAYS_PER_SEASON * 3 + 2
	assert_eq(GameClock.season_of(winter), 3)
	var got_s: Dictionary = w.h.take(w.h._first_fish, 1, summer, true, 0.0)
	assert_eq(int(got_s.n), int(PeopleBalance.HARVEST.pesca.n), "en verano, 3")
	var got_w: Dictionary = w.h.take(w.h._first_fish + 1, 1, winter, true, 0.0)
	assert_eq(int(got_w.n), 1, "en invierno, 1: un tercio")

## El aviso, una vez; vuelve a avisar recién si la pila bajó a la mitad (con el 90 %, cada viaje del granero lo rearmaba).
func test_el_aviso_avisa_una_vez_hasta_la_mitad() -> void:
	var said := {}
	assert_true(Decider.full_alert(said, 7, true, false, true), "se llenó: avisa")
	assert_false(Decider.full_alert(said, 7, true, false, true), "sigue llena: no repite")
	assert_false(Decider.full_alert(said, 7, false, false, true), "un viaje se llevó 6 (18): no se rearma")
	assert_false(Decider.full_alert(said, 7, true, false, true), "se vuelve a llenar: no repite")
	assert_false(Decider.full_alert(said, 7, false, true, true), "bajó a la mitad: se rearma")
	assert_true(Decider.full_alert(said, 7, true, false, true), "y al llenarse otra vez, avisa")
	assert_false(Decider.full_alert({}, 8, true, false, false), "sin gente en el puesto, no avisa")
