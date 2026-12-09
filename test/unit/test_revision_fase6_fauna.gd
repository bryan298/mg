extends GutTest
## Revisión de Gemini, fases 4 y 6 (8-dic): la fauna y los bueyes.
##   - fase 6 #1: la manada no recluta al lobo herido, y el que se está levantando no muerde hasta terminar;
##   - fase 6 #5.4: los lobos salen a recorrer a la hora en que anochece para el reloj (y para el rescate);
##   - fase 6 #8.2: la mordida y el colmillazo miran la misma correa que el pensamiento;
##   - fase 6 #3a: el buey no atraviesa una empalizada cuando la malla no llega (ni por un camino viejo);
##   - fase 4 #4: el lobo herido que quedó lejos de su guarida (al cargar) vuelve a ella.

const DEN := Vector3(100, 5, 100)

func _flat() -> TerrainData:
	var f := TerrainData.new(100, 2.0)
	for i in f.heights.size(): f.heights[i] = 5.0
	return f

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Una guarida en DEN (de `especie`, con `n` animales y el territorio `radio`); la gente en `pp`.
func _world(especie: String, n: int, radio: float, pp: People) -> Array:
	var flat := _flat()
	var w := Wildlife.new()
	w.setup([{"i": 0, "especie": especie, "centro": DEN, "radio": radio, "tope": 6, "inicial": n, "giro": 0.0}], 7, 10)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.tents = [Vector3(100, 5, 170)]
	sim.camp = Vector3(100, 5, 175)
	var run := WildlifeRun.new()
	run.setup(w, flat, sim)
	sim.wildlife = w
	sim.wildlife_run = run
	add_child_autofree(sim)
	autofree(run)
	return [w, sim, run]

func _keep_clock(hour: float) -> Array:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = hour
	return keep

func _restore_clock(keep: Array) -> void:
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

# ── Fase 6 #1 ──────────────────────────────────────────────────────────────

func test_el_lobo_herido_no_se_suma_a_la_manada() -> void:
	var keep := _keep_clock(11.0)
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 6)))
	var x := _world("lobo", 2, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var ids: Array = w.animals.keys()
	var hurt: Dictionary = w.animals[ids[0]]
	var sound: Dictionary = w.animals[ids[1]]
	hurt.vida = 12.0   # por debajo de Fight.WOLF_FLEE: se repone echado
	run._body(ids[0]).estado = "echado"
	run._body(ids[1]).estado = "quieto"
	run._pack(sound, ana, "ataca")
	assert_eq(run.state(ids[0]), "echado", "el herido se queda reponiéndose")
	assert_eq(run.attackers(ana.id), 1, "en la manada que la ataca cuenta uno solo")
	# El control: sano, se suma (y primero se levanta)
	hurt.vida = Fight.WOLF_HP
	run._body(ids[1]).estado = "quieto"
	run._pack(sound, ana, "ataca")
	assert_eq(run.state(ids[0]), "ataca", "sano, se suma")
	assert_almost_eq(float(run._body(ids[0]).despierta), WildlifeRun.WAKE_S, 0.001, "el que estaba echado primero se levanta")
	assert_eq(run.attackers(ana.id), 2)
	_restore_clock(keep)

func test_el_que_se_levanta_no_muerde_hasta_terminar() -> void:
	var keep := _keep_clock(11.0)
	var pp := People.new()
	var ana := pp.add(_person(DEN + Vector3(0, 0, 6)))
	var x := _world("lobo", 1, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	var a: Dictionary = w.animals[id]
	a.pos = ana.position + Vector3(1.0, 0, 0)   # a 1 m: al alcance de la mordida
	var b := run._body(id)
	b.estado = "echado"
	run._pack(a, ana, "ataca")
	assert_eq(run.state(id), "ataca")
	b.bite_t = 0.0   # la primera mordida, apenas pueda
	var dt := 0.05
	var t := 0.0
	while t < WildlifeRun.WAKE_S - 0.1:
		run._bite_step(a, b, dt)
		t += dt
	assert_eq(int(run.stats.mordidas), 0, "levantándose (%.2f s de %.1f) no muerde" % [t, WildlifeRun.WAKE_S])
	while t < WildlifeRun.WAKE_S + 0.3:
		run._bite_step(a, b, dt)
		t += dt
	assert_gt(int(run.stats.mordidas), 0, "de pie, muerde")
	_restore_clock(keep)

# ── Fase 6 #5.4 ────────────────────────────────────────────────────────────

func test_los_lobos_y_el_rescate_con_la_misma_hora() -> void:
	# Los lobos siguen saliendo a las 19 (no se facilita el juego); el rescate y el entierro usan esa misma hora
	assert_true(WildlifeRun.roams(19.5), "a las 19,5 ya recorren")
	assert_false(WildlifeRun.roams(18.5))
	assert_true(WildlifeRun.roams(3.0))
	var keep := _keep_clock(19.5)
	var pp := People.new()
	var x := _world("lobo", 1, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	w.animals[id].pos = DEN + Vector3(0, 0, 4)
	for i in 10: run.tick(0.1)
	assert_eq(run.state(id), "ronda", "a las 19,5 recorre")
	_restore_clock(keep)

# ── Fase 6 #8.2 ────────────────────────────────────────────────────────────

func test_el_lobo_no_muerde_fuera_de_la_correa() -> void:
	var keep := _keep_clock(11.0)   # de día: suelta a 26 + 12 m de la guarida
	var pp := People.new()
	var leash := 26.0 + float(Wildlife.SPECIES.lobo.suelta_dia)
	var ana := pp.add(_person(DEN + Vector3(0, 0, leash + 1.5)))
	var x := _world("lobo", 1, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	var a: Dictionary = w.animals[id]
	a.pos = ana.position - Vector3(0, 0, 1.0)
	var b := run._body(id)
	b.estado = "ataca"
	b.mira = ana.id
	b.bite_t = 0.0
	for i in 4: run._bite_step(a, b, 0.05)
	assert_eq(int(run.stats.mordidas), 0, "ya salió del territorio: no la muerde mientras vuelve a pensar")
	# El control: adentro de la correa, sí
	ana.position = DEN + Vector3(0, 0, leash - 3.0)
	a.pos = ana.position - Vector3(0, 0, 1.0)
	b.bite_t = 0.0
	for i in 4: run._bite_step(a, b, 0.05)
	assert_gt(int(run.stats.mordidas), 0, "adentro, la muerde")
	_restore_clock(keep)

func test_el_jabali_no_corta_fuera_de_lo_que_defiende() -> void:
	var keep := _keep_clock(11.0)
	var pp := People.new()
	var reach_m := 14.0 + float(Wildlife.SPECIES.jabali.suelta)
	var ana := pp.add(_person(DEN + Vector3(0, 0, reach_m + 1.0)))
	var x := _world("jabali", 1, 14.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	var a: Dictionary = w.animals[id]
	a.pos = ana.position - Vector3(0, 0, 1.0)
	var b := run._body(id)
	b.estado = "carga"
	b.mira = ana.id
	b.bite_t = 0.0
	for i in 4: run._tusk_step(a, b, 0.05)
	assert_eq(int(run.stats.colmillazos), 0, "se fue de su lugar: no lo corta")
	# Al que lo hirió lo persigue más lejos (medido con el jabalí): ahí sí
	b.provocado = true
	b.bite_t = 0.0
	for i in 4: run._tusk_step(a, b, 0.05)
	assert_gt(int(run.stats.colmillazos), 0, "provocado, lo sigue cortando")
	# Provocado, pero el jabalí ya pasó su lugar + PROVOKED_M: tampoco
	var before := int(run.stats.colmillazos)
	ana.health = PeopleBalance.HEALTH_MAX   # (que el colmillazo de recién no la haya volteado: si no, no la corta por eso)
	ana.fallen = -1.0
	assert_not_null(pp.get_person(ana.id))
	ana.position = DEN + Vector3(0, 0, reach_m + WildlifeRun.PROVOKED_M + 2.0)
	a.pos = ana.position - Vector3(0, 0, 1.0)
	b.bite_t = 0.0
	for i in 4: run._tusk_step(a, b, 0.05)
	assert_eq(int(run.stats.colmillazos), before, "más allá de lo que persigue, no")
	_restore_clock(keep)

# ── Fase 4 #4 ──────────────────────────────────────────────────────────────

## Como al cargar: un WildlifeRun nuevo (el cuerpo arranca echado) con el lobo herido a 60 m de su guarida.
func test_el_lobo_herido_lejos_vuelve_a_su_guarida() -> void:
	var keep := _keep_clock(11.0)
	var pp := People.new()
	var x := _world("lobo", 1, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	var a: Dictionary = w.animals[id]
	a.vida = 10.0
	a.pos = DEN + Vector3(0, 0, 60)
	var fled := false
	for i in 600:
		run.tick(0.1)
		if run.state(id) == "huye": fled = true
	assert_true(fled, "se levantó y volvió")
	assert_lt(Vector2(a.pos.x - DEN.x, a.pos.z - DEN.z).length(), WildlifeRun.LAIR_M * 2.0, "junto a su guarida")
	assert_eq(run.state(id), "echado", "y ahí se echa a reponerse")
	_restore_clock(keep)

## Si un muro no lo deja llegar, prueba de a ratos (no cada pensamiento: el parpadeo que ya corrigió el revisor).
func test_el_lobo_herido_que_no_llega_no_parpadea() -> void:
	var keep := _keep_clock(11.0)
	var pp := People.new()
	var x := _world("lobo", 1, 26.0, pp)
	var w: Wildlife = x[0]
	var run: WildlifeRun = x[2]
	var id: int = w.animals.keys()[0]
	var a: Dictionary = w.animals[id]
	a.vida = 10.0
	a.pos = DEN + Vector3(0, 0, 60)
	run.barriers = [[DEN + Vector3(-40, 0, 40), DEN + Vector3(40, 0, 40)]]   # una empalizada entre él y su guarida
	var changes := 0
	var last := run.state(id)
	var crossed := false
	for i in 900:
		run.tick(0.1)
		if run.state(id) != last:
			changes += 1
			last = run.state(id)
		if a.pos.z <= DEN.z + 40.0: crossed = true
	assert_false(crossed, "no cruza el muro")
	assert_true(changes >= 1, "probó volver")
	assert_lt(changes, 5, "prueba de a ratos (cambió %d veces en 90 s)" % changes)
	_restore_clock(keep)

# ── Fase 6 #3a: los bueyes y la empalizada ────────────────────────────────

## Los bueyes en la estaca (al sur), un corral terminado al norte y, en el medio, una empalizada terminada sin portón
## (z = 0). La malla no llega: el camino frena antes del muro (o, con `no_path`, no hay camino).
func _oxen_world(with_wall: bool, no_path := false) -> Array:
	var o := Oxen.new()
	o.start(Vector3(0, 0, -12))
	var s := Sites.new()
	var wall := s.place_wall("empalizada", Vector3(-15, 0, 0), Vector3(15, 0, 0), 0, true) if with_wall else -1
	var pen := s.place("corral", Vector3(0, 0, 14))
	s.get_site(pen).estado = "lista"
	var pp := People.new()
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		if no_path: return PackedVector3Array()
		return PackedVector3Array([a, Vector3(a.x, a.y, -1.5)]) if with_wall else PackedVector3Array([a, b])
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.running = true
	add_child_autofree(sim)
	var run := OxenRun.new()
	run.setup(o, s, null, sim, {})
	autofree(run)
	return [o, s, run, wall]

func test_el_buey_no_atraviesa_la_empalizada() -> void:
	for no_path in [false, true]:
		var x := _oxen_world(true, no_path)
		var o: Oxen = x[0]
		var run: OxenRun = x[2]
		var crossed := false
		for i in 900:
			run._process(0.1)
			if o.oxen.any(func(ox): return float(ox.pos.z) >= 0.0): crossed = true
		var how := "sin camino" if no_path else "la malla frena antes"
		assert_false(crossed, "no cruzan el muro (%s)" % how)
		for ox in o.oxen:
			assert_false(run.walking(int(ox.id)), "%s llegó hasta donde pudo y se quedó (%s)" % [ox.nombre, how])
			assert_gt(float(ox.pos.z), -4.0, "%s caminó hasta el muro (%s)" % [ox.nombre, how])

## Demolido el muro (Sites.demolish lo saca de la lista y avisa `removed`), ya no frena: no queda un muro fantasma.
func test_el_muro_demolido_ya_no_frena() -> void:
	var x := _oxen_world(true)
	var o: Oxen = x[0]
	var s: Sites = x[1]
	var run: OxenRun = x[2]
	run._home_pending = false
	var w := s.get_site(int(x[3]))
	s.sites.erase(w)
	s.removed.emit(int(w.id))
	run._home_pending = false
	var ox: Dictionary = o.oxen[0]
	run._walks[int(ox.id)] = {"pts": PackedVector3Array([ox.pos, Vector3(ox.pos.x, 0, 6)]), "s": 0.0}
	for i in 400: run._process(0.1)
	assert_gt(float(ox.pos.z), 4.0, "pasa por donde estaba el muro: %s" % str(ox.pos))

func test_sin_muro_el_buey_llega_al_corral() -> void:
	var x := _oxen_world(false)
	var o: Oxen = x[0]
	var s: Sites = x[1]
	var run: OxenRun = x[2]
	for i in 1200: run._process(0.1)
	for ox in o.oxen:
		var pen := s.get_site(int(ox.corral))
		assert_true(Oxen.inside_pen(pen, ox.pos), "%s está en el corral: %s" % [ox.nombre, str(ox.pos)])

## Un camino viejo (de antes de terminarse el muro) que lo lleva derecho a través: se planta, como la gente.
func test_un_camino_viejo_no_lo_hace_cruzar() -> void:
	var x := _oxen_world(true)
	var o: Oxen = x[0]
	var run: OxenRun = x[2]
	run._home_pending = false
	var ox: Dictionary = o.oxen[0]
	run._walks[int(ox.id)] = {"pts": PackedVector3Array([ox.pos, Vector3(ox.pos.x, 0, 10)]), "s": 0.0}
	for i in 300: run._process(0.1)
	assert_lt(float(ox.pos.z), 0.0, "no cruza")
	assert_false(run.walking(int(ox.id)), "se plantó junto al muro")
	assert_gt(float(ox.pos.z), -1.0, "llegó hasta él")

## El que quedó parado sobre un tramo cuando se terminó sale para el lado que le quede (como la gente).
func test_el_que_quedo_sobre_el_muro_sale() -> void:
	var x := _oxen_world(false)
	var o: Oxen = x[0]
	var s: Sites = x[1]
	var run: OxenRun = x[2]
	run._home_pending = false
	var ox: Dictionary = o.oxen[0]
	ox.pos = Vector3(5, 0, -12)
	s.place_wall("empalizada", Vector3(-15, 0, -12), Vector3(15, 0, -12), 0, true)   # se termina con el buey encima
	run._home_pending = false
	run._walks[int(ox.id)] = {"pts": PackedVector3Array([ox.pos, Vector3(5, 0, -6)]), "s": 0.0}
	for i in 200: run._process(0.1)
	assert_gt(float(ox.pos.z), -7.0, "salió del muro: %s" % str(ox.pos))
