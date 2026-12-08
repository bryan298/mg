extends GutTest
## Que el ánimo tenga consecuencias (paso 11.5·6; docs/investigacion/animo_mercado.md): el ánimo de
## días, las bandas calibradas con el año emulado, el trabajo un poco más lento en los extremos, las
## llegadas por mar según el ánimo de la aldea y la familia desesperada que avisa y se va.

var _next_id := 500

func _person(years := 30.0, full := true) -> Person:
	var p := Person.new()
	p.id = _next_id
	_next_id += 1
	p.name = "Persona %d" % p.id
	p.born = Person.born_for(years, 10.0)
	p.home = 0   # con casa: estas pruebas miden lo demás; el "sin casa" tiene la suya
	if full: p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func test_las_razones_suman_el_animo() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 30:
		var p := _person()
		p.needs = {"saciedad": rng.randf_range(0, 100), "hidratacion": rng.randf_range(0, 100), "descanso": rng.randf_range(0, 100), "calor": rng.randf_range(0, 100)}
		p.health = rng.randf_range(10, 100)
		p.meals.assign(["nabo", "queso", "nabo", "galleta"].slice(0, rng.randi_range(0, 4)))
		p.gloom = rng.randf() < 0.5
		if rng.randf() < 0.5: p.grief = {"id": 1, "nombre": "X", "murio": 10.0, "tumba": -1}
		var sum := Needs.MOOD_BASE
		for e in Needs.mood_parts(p): sum += float(e[2])
		assert_almost_eq(Needs.mood(p), clampf(sum, 0.0, 100.0), 0.0001, "el medallón no miente: las razones suman el ánimo")
	# Y cada razón pesa lo que dice (valores fijos: si a `mood` se le suma o se le saca un término, falla)
	var q := _person()
	q.needs = {"saciedad": 60.0, "hidratacion": 100.0, "descanso": 80.0, "calor": 30.0}
	q.health = 50.0
	q.grief = {"id": 1, "nombre": "X", "murio": 10.0, "tumba": -1}
	q.gloom = true
	var by := {}
	for e in Needs.mood_parts(q): by[e[0]] = float(e[2])
	assert_eq(by.keys(), ["hambre", "sed", "cansancio", "variedad", "salud", "frio", "luto", "sin_enterrar", "sin_casa"])
	assert_almost_eq(by.sin_casa, 0.0, 0.001, "con casa no resta")
	assert_almost_eq(by.hambre, -14.0, 0.001)
	assert_almost_eq(by.sed, 0.0, 0.001)
	assert_almost_eq(by.cansancio, -3.0, 0.001)
	assert_almost_eq(by.salud, -10.0, 0.001)
	assert_almost_eq(by.frio, -6.0, 0.001)
	assert_almost_eq(by.luto, -Mourning.MOOD, 0.001)
	assert_almost_eq(by.sin_enterrar, -Mourning.GLOOM, 0.001)
	assert_almost_eq(Needs.mood(q), clampf(85.0 - 14.0 - 3.0 - 10.0 - 6.0 - Mourning.MOOD - Mourning.GLOOM + Needs.variety(q.meals) * 15.0, 0.0, 100.0), 0.001)
	q.home = -1   # al raso (8-dic): resta lo suyo
	assert_almost_eq(Needs.mood(q), clampf(85.0 - 14.0 - 3.0 - 10.0 - 6.0 - Mourning.MOOD - Mourning.GLOOM - Needs.HOMELESS_MOOD + Needs.variety(q.meals) * 15.0, 0.0, 100.0), 0.001, "dormir al raso baja el ánimo")

func test_el_animo_de_dias_y_las_bandas() -> void:
	assert_eq(Mood.smooth(-1.0, 60.0, 1.0), 60.0, "sin ánimo de días todavía, arranca en el de ahora")
	assert_almost_eq(Mood.smooth(60.0, 20.0, 6.0), 50.0, 0.001, "un mal rato lo mueve poco")
	assert_eq(Mood.smooth(60.0, 20.0, 48.0), 20.0, "dos días así, ya está ahí")
	assert_eq([Mood.band(10), Mood.band(25), Mood.band(45), Mood.band(60), Mood.band(80)], ["desesperado", "desanimado", "tranquilo", "contento", "animado"])
	assert_eq([Mood.work_factor(10), Mood.work_factor(25), Mood.work_factor(45), Mood.work_factor(90)], [Mood.WORK_DESPAIR, Mood.WORK_LOW, 1.0, 1.0], "el ánimo alto no acelera (como Manor Lords)")

func test_la_aldea_y_los_que_llegan() -> void:
	var a := _person()
	a.mood_avg = 30.0
	var b := _person()
	b.mood_avg = 50.0
	var baby := _person(0.3)
	baby.born = 9.9
	baby.mood_avg = 0.0
	assert_almost_eq(Mood.village([a, b, baby], 10.0), 40.0, 0.001, "el bebé no cuenta")
	assert_eq(Mood.arrivals_factor(30.0), 0.0, "desanimada, no viene nadie")
	assert_eq(Mood.arrivals_factor(45.0), 1.0)
	assert_eq(Mood.arrivals_factor(60.0), Mood.ARRIVE_CONTENT, "contenta, antes")
	assert_false(Arrivals.should_announce(20, 3, 1, 4, 10.0, 0.01, 0.0), "con la aldea desanimada no se anuncia ningún bote")
	assert_true(Arrivals.should_announce(20, 3, 1, 4, 10.0, Arrivals.CHANCE_PER_DAY * 1.2, Mood.ARRIVE_CONTENT), "contenta, una tirada que antes no alcanzaba, ahora sí")
	assert_false(Arrivals.should_announce(20, 3, 1, 4, 10.0, Arrivals.CHANCE_PER_DAY * 1.2), "sin el ánimo, como siempre")

func test_el_que_piensa_irse() -> void:
	assert_eq(Mood.leave_step(50.0, 10.0, false, 20.0), "", "no desesperado: nada")
	assert_eq(Mood.leave_step(10.0, 10.0, false, 12.0), "", "dos días: todavía nada")
	assert_eq(Mood.leave_step(10.0, 10.0, false, 13.0), "avisa", "tres días desesperado: avisa")
	assert_eq(Mood.leave_step(10.0, 10.0, true, 14.0), "", "avisó: espera")
	assert_eq(Mood.leave_step(10.0, 10.0, true, 15.0), "se va", "dos días después del aviso, se va")
	assert_false(Mood.can_leave(7, 2, 30.0, -1.0), "nunca bajando de 6")
	assert_true(Mood.can_leave(8, 2, 30.0, -1.0))
	assert_false(Mood.can_leave(12, 2, 30.0, 27.0), "a lo sumo una familia cada 5 días")
	var p := _person()
	var partner := _person()
	var kid := _person(8.0)
	var stepkid := _person(5.0)
	var grown := _person(25.0)
	var other := _person()
	p.partner = partner.id
	kid.parents = [p.id, partner.id]
	stepkid.parents = [partner.id]
	grown.parents = [p.id, partner.id]
	var fam := Mood.family_of(p, [p, partner, kid, stepkid, grown, other], 10.0)
	assert_eq(fam.map(func(q): return q.id), [p.id, partner.id, kid.id, stepkid.id], "se va con su pareja y los hijos chicos de los dos; el hijo grande se queda")
	p.needs = {"saciedad": 0.0, "hidratacion": 30.0, "descanso": 80.0, "calor": 10.0}
	var reasons := Mood.worst_reasons(p)
	assert_eq(reasons[0], "el hambre")
	assert_string_contains(Mood.warn_text(p, reasons), "piensa en irse de la isla: el hambre")

func _sim(pp: People) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	return autofree(sim)

func test_en_la_simulacion() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 20
	Clock.hour = 10.0
	var pp := People.new()
	var fam: Array = []
	for i in 9: fam.append(pp.add(_person()))
	var p: Person = fam[0]
	var partner: Person = fam[1]
	p.partner = partner.id
	partner.partner = p.id
	var neighbor: Person = fam[2]
	neighbor.partner = partner.id   # un enredo: alguien que la tenía de pareja queda sin
	var sim := _sim(pp)
	p.plan = [Plan.work(0, 10.0, "talar", Vector3.ZERO, "tala un árbol")]
	p.mood_avg = 10.0
	assert_eq(sim.work_factor(p), Mood.WORK_DESPAIR, "desesperado, trabaja más lento")
	p.plan = [Plan.go_to(Vector3(5, 0, 0), "camina")]
	assert_eq(sim.work_factor(p), 1.0, "caminar, igual")
	p.mood_avg = 50.0
	p.plan = [Plan.work(0, 10.0, "talar", Vector3.ZERO, "tala un árbol")]
	assert_eq(sim.work_factor(p), 1.0)
	# Desesperado: avisa a los 3 días y se va a los 5, con su pareja
	p.mood_avg = 10.0
	p.despair_since = float(Clock.day) + Clock.hour / 24.0 - 3.5
	sim.check_moods()
	assert_true(p.leave_warned, "avisó")
	assert_eq(pp.count(), 9, "todavía no se fue")
	p.despair_since -= 2.0
	sim.check_moods()
	assert_eq(pp.count(), 7, "se fue con su pareja")
	assert_null(pp.get_person(partner.id))
	assert_eq(neighbor.partner, -1, "quien la tenía de pareja queda sin")
	assert_eq(int(sim.stats.get("left", 0)), 2)
	# Se repone: deja de pensar en irse
	var q: Person = fam[3]
	q.mood_avg = 10.0
	q.despair_since = float(Clock.day) - 4.0
	q.leave_warned = true
	q.mood_avg = 40.0
	sim.check_moods()
	assert_eq([q.despair_since, q.leave_warned], [-1.0, false], "repuesto, ya no piensa irse")
	var r := Person.new()
	r.load_state(JSON.parse_string(JSON.stringify(q.save_state())))
	assert_eq(r.mood_avg, 40.0, "el ánimo de días se guarda")
	# Un chico desesperado no se va solo: avisa y decide un adulto
	var kid: Person = pp.add(_person(9.0))
	kid.mood_avg = 5.0
	kid.despair_since = float(Clock.day) - 9.0
	kid.leave_warned = true
	sim.check_moods()
	assert_not_null(pp.get_person(kid.id), "el chico no se va solo")
	# La pausa entre familias: otra desesperada no se va el mismo día
	var s1: Person = fam[4]
	s1.mood_avg = 10.0
	s1.despair_since = float(Clock.day) - 6.0
	s1.leave_warned = true
	sim.check_moods()
	assert_not_null(pp.get_person(s1.id), "a lo sumo una familia cada 5 días")
	Clock.day += 6
	s1.mood_avg = 10.0
	sim.check_moods()
	assert_null(pp.get_person(s1.id), "pasada la pausa, se va")
	# Y nunca dejando menos de 6: quedan 7, y una pareja se iría dejando 5
	assert_eq(pp.count(), 7)
	var s2: Person = fam[5]
	var s3: Person = fam[6]
	s2.partner = s3.id
	s3.partner = s2.id
	s2.mood_avg = 10.0
	s2.despair_since = float(Clock.day) - 6.0
	s2.leave_warned = true
	Clock.day += 6
	sim.check_moods()
	assert_eq(pp.count(), 7, "con tan pocos, no se va nadie")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
