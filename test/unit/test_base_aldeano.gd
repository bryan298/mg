extends GutTest
## La base del aldeano, pulida antes del paso 8: el suelo que se ve (TerrainFacets), la
## velocidad por edad, la vida (daño, muerte, barras) y una IA que no camina a cualquier lado
## ni se para metida en otro.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _sim(pp: People, query: Callable = Callable()) -> PeopleSim:
	var s := PeopleSim.new()
	s.query = query if query.is_valid() else func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	s.sync_paths = true
	s.setup(pp, null, RID(), t.spawn)
	add_child_autofree(s)
	return s

# ── El suelo que se ve ───────────────────────────────────────────────────────

func test_el_suelo_pasa_por_los_vertices_de_las_facetas() -> void:
	var f := t.facets
	assert_not_null(f, "la isla trae su suelo facetado")
	for k in 200:
		var i := 5 + (k * 7) % (f.n - 10)
		var j := 5 + (k * 13) % (f.n - 10)
		var v := f.vertex(i, j)
		assert_almost_eq(t.ground_height(v.x, v.z), v.y, 0.001, "en un vértice, su altura")

func test_el_suelo_es_continuo_y_mira_para_arriba() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var w := t.world_size()
	for k in 300:
		var x := rng.randf_range(50.0, w - 50.0)
		var z := rng.randf_range(50.0, w - 50.0)
		var a := t.ground_height(x, z)
		var b := t.ground_height(x + 0.05, z + 0.05)
		assert_lt(absf(a - b), 0.3, "sin escalones entre caras vecinas")
		assert_gt(t.ground_normal(x, z).y, 0.0)

func test_la_pista_de_la_ultima_cara_da_lo_mismo() -> void:
	var f := t.facets
	var hint: Array = []
	var x := t.spawn.x
	for k in 100:
		x += 0.37
		var r := f.height_hint(x, t.spawn.z, hint)
		hint = r[1]
		assert_almost_eq(r[0], f.height_at(x, t.spawn.z), 0.0001)

func test_sin_facetas_el_suelo_es_el_liso() -> void:
	var small := TerrainData.new(4, 2.0)
	for i in small.heights.size(): small.heights[i] = float(i)
	assert_eq(small.ground_height(3.0, 3.0), small.get_height(3.0, 3.0))

# ── La velocidad por la edad ─────────────────────────────────────────────────

func test_ancianos_y_chicos_caminan_mas_despacio() -> void:
	var p := Person.new()
	p.born = Person.born_for(30.0, 1.0)
	assert_eq(p.walk_speed(1.0), PeopleBalance.WALK_SPEED)
	p.born = Person.born_for(70.0, 1.0)
	assert_eq(p.walk_speed(1.0), PeopleBalance.WALK_SPEED_ELDER)
	p.born = Person.born_for(8.0, 1.0)
	assert_eq(p.walk_speed(1.0), PeopleBalance.WALK_SPEED_CHILD)
	assert_lt(PeopleBalance.WALK_SPEED_ELDER, PeopleBalance.WALK_SPEED_CHILD)

func test_en_el_bucle_cada_uno_a_su_paso() -> void:
	var pp := People.new()
	var young := pp.add(Person.new())
	young.born = Person.born_for(30.0, Clock.day)
	var old := pp.add(Person.new())
	old.born = Person.born_for(70.0, Clock.day)
	var s := _sim(pp)
	for p in [young, old]:
		p.position = t.spawn
		s.assign(p, [Plan.go_to(t.spawn + Vector3(40, 0, 0), "camina")])
	for f in 60: s.step(1.0 / 30.0)   # 2 s
	assert_almost_eq(young.position.distance_to(t.spawn), 2.0 * PeopleBalance.WALK_SPEED, 0.05)
	assert_almost_eq(old.position.distance_to(t.spawn), 2.0 * PeopleBalance.WALK_SPEED_ELDER, 0.05)

# ── La vida ─────────────────────────────────────────────────────────────────

func test_herir_curar_y_morir() -> void:
	var pp := People.new()
	pp.create_survivors(1234, t.spawn, t, Clock.day)
	var s := _sim(pp)
	var died := []
	var cb := func(id, n, c): died.append([id, n, c])
	Events.person_died.connect(cb)
	var p: Person = pp.all()[3]
	s.hurt(p, 30.0, "lobos")
	assert_eq(p.health, 70.0)
	Clock.hour = 10.0
	for f in 20: s.step(1.0)   # una hora de juego (de día, 20 s): vuelve, despacio
	assert_almost_eq(p.health, 70.0 + PeopleBalance.HEAL_PER_HOUR, 0.5)
	var id := p.id
	s.hurt(p, 500.0, "lobos")
	assert_null(pp.get_person(id), "sale del registro")
	assert_eq(pp.count(), 7)
	assert_eq(died, [[id, p.name, "lobos"]], "avisa quién y de qué")
	assert_false(s._lods.has(id) or s._walks.has(id) or s._serial.has(id), "el bucle lo suelta")
	for f in 30: s.step(1.0 / 30.0)   # y sigue andando sin él
	var nuevo := pp.add(Person.new())
	assert_gt(nuevo.id, 8, "su id no se reusa")
	Events.person_died.disconnect(cb)

func test_la_vida_se_guarda() -> void:
	var p := Person.new()
	p.health = 42.5
	var q := Person.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": p.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	assert_eq(q.health, 42.5)
	q.load_state({"salud": -5.0})
	assert_gt(q.health, 0.0, "una partida no carga a alguien muerto y en pie")

func test_las_barras_como_farthest_frontier() -> void:
	assert_false(HealthBars.visible_for(0.0, HealthBars.COMBAT), "fuera de combate: sin barra")
	assert_true(HealthBars.visible_for(5.0, HealthBars.COMBAT), "lo atacó un enemigo: con barra")
	assert_true(HealthBars.visible_for(0.0, HealthBars.ALL))
	assert_false(HealthBars.visible_for(5.0, HealthBars.NONE))

func test_solo_un_enemigo_muestra_la_barrita() -> void:
	var pp := People.new()
	pp.create_survivors(1234, t.spawn, t, Clock.day)
	var s := _sim(pp)
	var a: Person = pp.all()[1]
	var b: Person = pp.all()[2]
	s.hurt(a, 20.0, "hambre")
	s.hurt(b, 20.0, "lobos", true)
	assert_false(HealthBars.visible_for(a.combat_left, HealthBars.COMBAT), "el hambre no la muestra")
	assert_true(HealthBars.visible_for(b.combat_left, HealthBars.COMBAT), "un lobo sí")
	for f in 20: s.step(1.0)   # pasa el combate
	assert_false(HealthBars.visible_for(b.combat_left, HealthBars.COMBAT), "y se va sola después")

# ── Una IA que no hace cosas raras ───────────────────────────────────────────

func test_nadie_se_para_metido_en_otro() -> void:
	var taken := [Vector3(0, 0, 0), Vector3(3, 0, 0)]
	var c := Decider.free_spot([Vector3(0.5, 0, 0), Vector3(3.2, 0, 0.3), Vector3(1.5, 0, 2.0)], taken)
	assert_eq(c, Vector3(1.5, 0, 2.0), "el primero libre")
	var all_taken := Decider.free_spot([Vector3(0.2, 0, 0), Vector3(0.9, 0, 0)], taken)
	assert_eq(all_taken, Vector3(0.9, 0, 0), "si no hay libre, el más libre")

func test_de_noche_cada_uno_en_su_lugar() -> void:
	var pp := People.new()
	pp.create_survivors(7, t.spawn, t, Clock.day)
	var s := _sim(pp)
	Clock.hour = 23.0
	for f in 900: s.step(1.0 / 30.0)   # 30 s: van al campamento
	var list := pp.all()
	var closest := INF
	for i in list.size():
		for j in range(i + 1, list.size()):
			closest = minf(closest, Vector2(list[i].position.x, list[i].position.z).distance_to(Vector2(list[j].position.x, list[j].position.z)))
	assert_gt(closest, 0.8, "ninguno metido en otro: %.2f m" % closest)
	Clock.hour = 10.0

func test_un_destino_al_que_no_se_llega_se_cambia() -> void:
	# Un camino que se corta a la mitad (como uno que da contra el agua): elige otro destino
	var half := func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, a.lerp(Vector3(b.x, a.y, b.z), 0.5)])
	var pp := People.new()
	pp.create_survivors(3, t.spawn, t, Clock.day)
	for p in pp.all():   # lejos del campamento, para que el camino cortado no alcance
		p.position = t.spawn + Vector3(30.0, 0.0, 0.0)
		p.needs = {}
	var s := _sim(pp, half)
	Clock.hour = 10.0
	for f in 600: s.step(1.0 / 30.0)
	assert_gt(s.stats.get("retargets", 0), 0, "probó otros destinos")
	for p in pp.all(): assert_false(p.plan.is_empty() and not p.walking, p.name + " no quedó trabado")
