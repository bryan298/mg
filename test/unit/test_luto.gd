extends GutTest
## El luto (paso 11.5·4d; docs/ALDEANOS.md 5.19): quién, cuánto dura (3 días con tumba, 6 sin), lo
## que baja el ánimo y el paso, la aldea con muertos sin enterrar, la visita a la tumba, la carta y la
## casa de luto. (En el juego, en la sonda: sonda_luto.gd.)

var _next_id := 300

func _person(name: String, years := 40.0) -> Person:
	var p := Person.new()
	p.id = _next_id
	_next_id += 1
	p.name = name
	p.born = Person.born_for(years, 10.0)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _rec(died: float, tumba := -1, buried := 0.0, enemy := false) -> Dictionary:
	return {"id": 1, "nombre": "Ilda Corvo", "murio": died, "tumba": tumba, "enterrado": buried, "enemigo": enemy}

func test_cuanto_dura() -> void:
	assert_almost_eq(Mourning.until(_rec(10.0)), 16.0, 0.001, "sin tumba: 6 días")
	assert_almost_eq(Mourning.until(_rec(10.0, 2, 10.5)), 13.0, 0.001, "enterrado enseguida: 3 días desde que murió")
	assert_almost_eq(Mourning.until(_rec(10.0, 2, 14.5)), 14.5, 0.001, "enterrado tarde: el entierro cierra el luto")
	assert_almost_eq(Mourning.until(_rec(10.0, 2, 30.0)), 16.0, 0.001, "nunca más de 6")
	assert_almost_eq(Mourning.until(_rec(10.0, Deaths.PIT, 10.5)), 16.0, 0.001, "la fosa común no es tumba")

func test_quienes_y_por_quien() -> void:
	var ilda := _person("Ilda")
	var bran := _person("Bran")
	var kid := _person("Nerea", 8.0)
	var mom := _person("Oda", 70.0)
	var other := _person("Teo")
	ilda.partner = bran.id
	kid.parents = [ilda.id, bran.id]
	ilda.parents = [mom.id]
	var k := Mourning.kin(ilda, [ilda, bran, kid, mom, other])
	k.sort()
	var want := [bran.id, kid.id, mom.id]
	want.sort()
	assert_eq(k, want, "la pareja, los hijos y los padres; nadie más")
	var d := Deaths.new()
	var r1 := d.add(ilda, "vejez", 10.0, Vector3.ZERO, 0.0)
	var old := _person("Galo", 80.0)
	var r2 := d.add(old, "vejez", 9.0, Vector3.ZERO, 0.0)
	Mourning.remember(bran, ilda.id)
	Mourning.remember(bran, ilda.id)
	Mourning.remember(bran, old.id)
	assert_eq(bran.mourns, [ilda.id, old.id], "sin repetir")
	assert_eq(int(Mourning.active(bran.mourns, d, 11.0).id), ilda.id, "por el que termina más tarde")
	assert_true(Mourning.active(bran.mourns, d, 16.5).is_empty(), "pasados los 6 días, nada")
	r1["enemigo"] = true
	assert_eq(int(Mourning.active(bran.mourns, d, 11.0).id), old.id, "a un enemigo no se lo llora")
	assert_true(r2 != null)
	for i in 10: Mourning.remember(bran, 900 + i)
	assert_eq(bran.mourns.size(), Mourning.KIN_REMEMBERED, "los más viejos se olvidan")

func test_lo_que_dice_la_carta() -> void:
	assert_eq(Mourning.card_text(_rec(10.0), 11.5), "de luto por Ilda Corvo (5 días más)")
	assert_eq(Mourning.card_text(_rec(10.0, 0, 10.2), 12.3), "de luto por Ilda Corvo (un día más)")
	assert_eq(Mourning.card_text({}, 11.0), "")
	var p := _person("Bran")
	p.grief = _rec(10.0)
	assert_eq(VillagerCard.mood_words(p, 40.0, 11.5), "de luto por Ilda Corvo (5 días más)")
	p.grief = {}
	p.gloom = true
	assert_eq(VillagerCard.mood_words(p, 70.0, 11.5), "contento, con muertos sin enterrar")

func test_el_animo_y_el_paso() -> void:
	var p := _person("Bran")
	var base := Needs.mood(p)
	var speed := Needs.speed_factor(p)
	p.grief = _rec(10.0)
	assert_almost_eq(Needs.mood(p), base - Mourning.MOOD, 0.001, "de luto, 15 menos")
	assert_almost_eq(Needs.speed_factor(p), speed * Mourning.SPEED, 0.001, "y un 10 % más lento")
	p.gloom = true
	assert_almost_eq(Needs.mood(p), base - Mourning.MOOD - Mourning.GLOOM, 0.001, "con la aldea sin enterrar a sus muertos, 5 más")

func test_la_aldea_sin_cementerio() -> void:
	var d := Deaths.new()
	var s := Sites.new()
	assert_false(Mourning.village_gloom(d, s), "sin muertos, nada")
	var raider := _person("Forastero")
	d.add(raider, "una herida", 10.0, Vector3.ZERO, 0.0)["enemigo"] = true
	assert_false(Mourning.village_gloom(d, s), "un enemigo sin enterrar no entristece")
	var ilda := _person("Ilda")
	d.add(ilda, "vejez", 10.0, Vector3.ZERO, 0.0)
	assert_true(Mourning.village_gloom(d, s), "uno de la aldea sin enterrar y sin cementerio")
	var c := s.place_cemetery(Vector3(20, 0, 0), 0.0, 3, 1)
	assert_true(Mourning.village_gloom(d, s), "un cementerio en obra no alcanza")
	s.get_site(c).estado = "lista"
	assert_false(Mourning.village_gloom(d, s), "con cementerio terminado, la aldea espera tranquila")

func test_se_guarda() -> void:
	var p := _person("Bran")
	p.mourns = [5, 9]
	p.grief = _rec(10.0)
	var q := Person.new()
	q.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq(q.mourns, [5, 9])
	assert_true(q.grief.is_empty(), "el luto de ahora se recalcula, no se guarda")

func test_a_veces_va_a_la_tumba() -> void:
	var s := Sites.new()
	var c := s.place_cemetery(Vector3(30, 0, 0), 0.4, 3, 1)
	s.get_site(c).estado = "lista"
	var pp := People.new()
	var p := pp.add(_person("Bran"))
	p.position = Vector3(5, 0, 0)
	var ctx := {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "sites": s, "day": 12, "now": 0.0, "air": 15.0}
	var went := 0
	var chosen := 0
	var tries := 40
	for i in tries:
		p.rng.seed = 1000 + i
		p.visited_day = -1
		p.visit_roll = Vector2i(-1, 0)
		p.grief = _rec(10.0, 1, 10.5)
		p.grief["obra"] = c
		var d := Decider.choose(p, ctx)
		assert_eq(p.visit_roll.x, 12, "se tira una vez por día")
		if p.visit_roll.y == 0:
			assert_eq(p.visited_day, -1, "el día que no le toca no se gasta la visita")
			assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "tumba"), "y no vuelve a tirar ese día")
			continue
		went += 1
		assert_eq(d.why[0][0], "tumba", "le toca y no tiene nada más urgente: va")
		chosen += 1
		assert_eq(p.visited_day, 12, "fue: el día queda gastado")
		assert_eq(d.plan.map(func(x): return x.k), ["ir", "esperar"])
		assert_true(d.plan[1].duelo, "arrodillado")
		var spot := Mourning.visit_spot(s.get_site(c), 1)
		assert_almost_eq(Vector2(float(d.plan[0].x), float(d.plan[0].z)).distance_to(Vector2(spot.x, spot.z)), 0.0, 0.6, "a los pies de su tumba")
		assert_eq(Plan.sanitize(JSON.parse_string(JSON.stringify(d.plan)))[1].get("duelo"), true, "se guarda arrodillado")
		assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "tumba"), "el mismo día, no otra vez")
	assert_eq(chosen, went, "cada vez que le tocó, fue (las aserciones del plan corrieron %d veces)" % chosen)
	assert_true(went > tries * 0.2 and went < tries * 0.8, "a veces (%d de %d)" % [went, tries])
	assert_gt(Mourning.VISIT_SCORE, Decider.JOB_SCORE, "el que tiene puesto también va")
	p.visited_day = -1
	p.visit_roll = Vector2i(-1, 0)
	p.grief["tumba"] = -1
	assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "tumba"), "sin tumba no hay adónde ir")
	p.visited_day = 12
	p.visit_roll = Vector2i(12, 1)
	var q := Person.new()
	q.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq([q.visited_day, q.visit_roll], [12, Vector2i(12, 1)], "la visita del día se guarda: al cargar no vuelve a ir")
	assert_eq(PeopleView.anim_for(false, {"k": "esperar", "duelo": true}, 0.0), PeopleView.ANIM_GRIEF)
	assert_eq(PeopleView.anim_for(false, {"k": "esperar"}, 0.0), PeopleView.ANIM_IDLE)

func test_la_casa_de_luto() -> void:
	var s := Sites.new()
	var hut := s.place("choza", Vector3(10, 0, 0))
	var other := s.place("choza", Vector3(40, 0, 0))
	s.get_site(hut).estado = "lista"
	s.get_site(other).estado = "lista"
	var a := _person("Bran")
	a.home = hut
	a.grief = _rec(10.0)
	var b := _person("Teo")
	b.home = other
	assert_eq(MourningView.mourning_houses(s.sites, [a, b]), [hut], "solo la casa de quien está de luto")
	var c := _person("Nerea", 8.0)
	c.home = hut
	c.grief = _rec(10.0)
	assert_eq(MourningView.mourning_houses(s.sites, [a, b, c]), [hut], "una vez por casa")
