extends GutTest
## El entierro (paso 11.5·4c; docs/ALDEANOS.md 5.19): qué cuerpo, adónde y quién; el de la aldea al
## cementerio, el enemigo a la fosa común; los lugares no se pisan.

var _next_id := 100

func _dead(d: Deaths, name: String, at: Vector3, enemy := false) -> int:
	var p := Person.new()
	p.id = _next_id   # cada uno el suyo: sin People, todos nacían con el mismo y get_dead devolvía siempre al primero
	_next_id += 1
	p.name = name
	p.born = Person.born_for(40.0, 10.0)
	var rec := d.add(p, "vejez", 10.0, at, 0.0)
	if enemy: rec["enemigo"] = true
	return p.id

func _cem(s: Sites, at: Vector3, cols := 3, rows := 1) -> int:
	var id := s.place_cemetery(at, 0.0, cols, rows)
	s.get_site(id).estado = "lista"
	return id

func test_adonde_va_cada_uno() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	var near := _cem(s, Vector3(10, 0, 0))
	var far := _cem(s, Vector3(80, 0, 0))
	var ilda := _dead(d, "Ilda", Vector3(0, 0, 0))
	assert_eq(b.destination(d.get_dead(ilda), s), {"obra": near, "lugar": 0}, "al cementerio más cerca, al primer lugar")
	var raider := _dead(d, "Asaltante", Vector3(0, 0, 0), true)
	assert_true(b.destination(d.get_dead(raider), s).is_empty(), "sin fosa común, el enemigo no va al cementerio")
	var pit := s.place("fosa", Vector3(-20, 0, 0))
	s.get_site(pit).estado = "lista"
	assert_eq(b.destination(d.get_dead(raider), s), {"obra": pit, "lugar": -1}, "a la fosa común")
	s.get_site(pit).cuerpos = Sites.FOSA_CAP
	assert_true(b.destination(d.get_dead(raider), s).is_empty(), "llena, no")
	s.get_site(near).tumbas = {0: 1, 1: 2, 2: 3}
	assert_eq(int(b.destination(d.get_dead(ilda), s).obra), far, "el cercano lleno: al otro")

func test_quien_lo_lleva_y_los_lugares() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	var c := _cem(s, Vector3(10, 0, 0))
	var a := _dead(d, "A", Vector3(0, 0, 0))
	var z := _dead(d, "Z", Vector3(50, 0, 0))
	var job := b.next_job(d, s, Vector3(1, 0, 0))
	assert_eq([job.muerto, job.obra, job.lugar], [a, c, 0], "el más cerca")
	b.claim(a, 7, c, 0)
	assert_eq(b.carrier_of(a), 7)
	var job2 := b.next_job(d, s, Vector3(1, 0, 0))
	assert_eq([job2.muerto, job2.lugar], [z, 1], "el otro, al lugar siguiente: el primero está reservado")
	b.release(7)
	assert_eq(b.carrier_of(a), -1)
	assert_false(b.plot_held(c, 0), "soltar libera el lugar")
	d.bury(a, 0, 11.0)
	s.get_site(c).tumbas[0] = a
	assert_eq(int(b.next_job(d, s, Vector3(1, 0, 0)).muerto), z, "el enterrado ya no cuenta")
	assert_eq(Burials.buried_text("Ilda Corvo"), "Enterraron a Ilda Corvo en el cementerio.")

func test_donde_se_para() -> void:
	var s := Sites.new()
	var c := _cem(s, Vector3(10, 0, 0))
	var site := s.get_site(c)
	var spot := Burials.dig_spot(site, 0)
	assert_almost_eq(Vector2(spot.x - Cemetery.plot_world(site, 0).x, spot.z - Cemetery.plot_world(site, 0).z).length(), Cemetery.PLOT_W * 0.5 + 0.35, 0.01, "al costado de la tumba")
	var pit := s.place("fosa", Vector3(-20, 0, 0))
	var boca := Burials.pit_spot(s.get_site(pit))
	assert_almost_eq(boca.x, -20.0, 0.01)
	assert_almost_eq(boca.z, float(Sites.BUILDINGS.fosa.fondo) * 0.5 + 0.6, 0.01, "en la boca, adelante (+Z) del pozo")

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func test_el_peon_libre_lo_lleva_al_cementerio() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	var c := _cem(s, Vector3(40, 0, 0))
	var ilda := _dead(d, "Ilda", Vector3(10, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(3, 0, 0))
	var ctx := {"hour": 9.0, "camp": Vector3.ZERO, "from": p.position, "sites": s, "day": Clock.day, "now": 0.0, "air": 15.0, "deaths": d, "burials": b}
	var dc := Decider.choose(p, ctx)
	assert_eq(dc.why[0][0], "enterrar", "sin otra cosa que hacer, entierra")
	assert_eq(dc.plan.map(func(x): return x.k), ["ir", "levantar", "ir", "enterrar"])
	assert_eq(dc.reserve_burial, [ilda, c, 0])
	assert_string_contains(String(dc.plan[3].que), "Ilda")
	assert_eq(Plan.sanitize(JSON.parse_string(JSON.stringify(dc.plan))), dc.plan, "se guarda a mitad de camino y se retoma igual")
	b.claim(ilda, 99, c, 0)
	assert_false(Decider.choose(p, ctx).why.any(func(w): return w[0] == "enterrar"), "si lo lleva otro, no")
	b.release(99)
	var far := Decider.choose(p, ctx.merged({"hour": 18.6}, true))
	assert_false(far.why.any(func(w): return w[0] == "enterrar"), "a las 18:36 no se empieza: caminar y cavar terminaría pasada la hora de acostarse")
	assert_true(Decider.choose(p, ctx.merged({"hour": 16.0}, true)).why.any(func(w): return w[0] == "enterrar"), "a la tarde, sí")
	var kid := Person.new()
	kid.born = Person.born_for(6.0, Clock.day)
	kid.position = Vector3(3, 0, 0)
	pp.add(kid)
	ctx["hour"] = 9.0
	var kctx := ctx.duplicate()
	kctx["from"] = kid.position
	assert_false(Decider.choose(kid, kctx).why.any(func(w): return w[0] == "enterrar"), "los chicos no")
	assert_true(Decider.choose(p, ctx).why.any(func(w): return w[0] == "enterrar"), "con el mismo contexto, el adulto sí")

func test_la_fosa_abierta_y_la_tapada() -> void:
	var s := Sites.new()
	var c := _cem(s, Vector3(10, 0, 0))
	assert_true(s.open_grave(c, 0, 5))
	assert_false(s.open_grave(c, 0, 6), "el lugar ya es de otro")
	assert_false(s.open_grave(c, 99, 6), "fuera de la grilla")
	assert_eq(s.get_site(c).tumbas, {0: 5})
	s.close_grave(5)
	assert_eq(s.get_site(c).tumbas, {}, "interrumpido: el lugar vuelve a estar libre")
	var pit := s.place("fosa", Vector3(-20, 0, 0))
	assert_false(s.throw_in_pit(pit), "en obra, no")
	s.get_site(pit).estado = "lista"
	assert_true(s.throw_in_pit(pit))
	s.get_site(pit).cuerpos = Sites.FOSA_CAP
	assert_false(s.throw_in_pit(pit), "llena, no")
	var spot: Array = Burials.laid_spot(s.get_site(c), 0)
	var back: Vector3 = Basis(Vector3.UP, 0.0).inverse() * (Vector3(spot[0]) - s.get_site(c).pos)
	var sz := Cemetery.size_of(3, 1)
	assert_lt(absf(back.z), sz.y * 0.5 - Cemetery.WALL_T, "el cuerpo espera adentro del muro, a los pies")

func test_al_hombro_enterrado_y_guardado() -> void:
	var d := Deaths.new()
	var ilda := _dead(d, "Ilda", Vector3(10, 0, 0))
	var raider := _dead(d, "Forastero", Vector3(0, 0, 5), true)
	d.carry(ilda, true)
	assert_true(Deaths.carried(d.get_dead(ilda)))
	var b := Burials.new()
	var s := Sites.new()
	_cem(s, Vector3(20, 0, 0))
	assert_true(b.next_job(d, s, Vector3.ZERO).is_empty(), "al hombro de otro: no se lo busca (y el forastero no tiene fosa)")
	d.carry(ilda, false)
	assert_eq(int(b.next_job(d, s, Vector3.ZERO).muerto), ilda, "en el suelo, sí")
	d.carry(ilda, false, Vector3(3, 0, 3), 1.0)
	assert_eq(d.get_dead(ilda).pos, Vector3(3, 0, 3), "lo dejaron en otro lugar")
	d.bury(ilda, 2, 11.5, 7)
	d.bury(raider, Deaths.PIT, 11.5, 8)
	assert_eq(d.unburied().size(), 0, "la fosa común también cuenta como enterrado")
	var q := Deaths.new()
	q.load_state(JSON.parse_string(JSON.stringify(d.save_state())))
	assert_eq([int(q.get_dead(ilda).tumba), int(q.get_dead(ilda).obra)], [2, 7])
	assert_eq(int(q.get_dead(raider).tumba), Deaths.PIT)
	assert_true(bool(q.get_dead(raider).enemigo))
	assert_false(Deaths.carried(q.get_dead(ilda)), "lo de al hombro no se guarda")
	assert_eq(PeopleView.shoulder_kind("cuerpo", 100), "cuerpo_100")
	assert_eq(PeopleView.shoulder_kind("cuerpo", 57), "cuerpo_60", "un chico: más chico")
	assert_eq(VillagerCard.carry_words("cuerpo", 100), "un cuerpo en su mortaja", "el número es el tamaño, no cuántos")

func test_al_que_no_se_llega_queda_de_lado() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	_cem(s, Vector3(10, 0, 0))
	var a := _dead(d, "A", Vector3(0, 0, 0))
	assert_true(b.mark_unreachable(a, 5.0))
	assert_false(b.mark_unreachable(a, 5.0), "se avisa una sola vez")
	assert_true(b.next_job(d, s, Vector3.ZERO, 1.0).is_empty(), "hasta las 5, no")
	assert_eq(int(b.next_job(d, s, Vector3.ZERO, 6.0).muerto), a, "después, sí")

func test_las_lapidas_en_el_panel() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var c := _cem(s, Vector3(10, 0, 0), 4, 2)
	var site := s.get_site(c)
	assert_eq(SiteCard.burial_text(site, d), "0 de 8 tumbas ocupadas.", "vacío: solo cuántos")
	var names := ["Ilda", "Bran", "Oda", "Teo", "Mael", "Runa", "Galo"]
	for i in names.size():
		var id := _dead(d, names[i], Vector3.ZERO)
		d.bury(id, i, 10.0 + i, c)
		site.tumbas[i] = id
	var open := _dead(d, "Cavando", Vector3.ZERO)
	site.tumbas[7] = open   # la que se está cavando: sin lápida todavía
	var text := SiteCard.burial_text(site, d)
	assert_string_contains(text, "Lleno: 8 tumbas", "la que se cava también ocupa su lugar")
	assert_string_contains(text, "Acá descansan:")
	assert_string_contains(text, "· Galo · ", "el último, primero")
	assert_false(text.contains("Ilda"), "de a %d: los más viejos no entran" % SiteCard.EPITAPHS_SHOWN)
	assert_string_contains(text, "y 2 más.")
	assert_false(text.contains("Cavando"))

func test_la_fosa_comun_reserva_su_cupo() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	var pit := s.place("fosa", Vector3(-20, 0, 0))
	s.get_site(pit).estado = "lista"
	s.get_site(pit).cuerpos = Sites.FOSA_CAP - 1
	var r1 := _dead(d, "Uno", Vector3(0, 0, 0), true)
	var r2 := _dead(d, "Dos", Vector3(1, 0, 0), true)
	var job := b.next_job(d, s, Vector3.ZERO)
	assert_eq(int(job.lugar), -1)
	b.claim(int(job.muerto), 7, pit, -1)
	assert_true(b.next_job(d, s, Vector3.ZERO).is_empty(), "la última plaza ya va en camino: el otro no sale")
	b.release(7)
	assert_false(b.next_job(d, s, Vector3.ZERO).is_empty(), "soltada, vuelve a haber lugar")
	assert_true(r1 != r2)

func test_al_cargar_a_mitad_del_entierro() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	var b := Burials.new()
	var c := _cem(s, Vector3(10, 0, 0))
	var a := _dead(d, "A", Vector3.ZERO)
	var dig := Plan.bury(a, c, 0, Vector3.ZERO, "cava")
	assert_true(Burials.keeps_digging(dig, 4.0, d.get_dead(a)), "cavando: sigue")
	assert_false(Burials.keeps_digging(dig, 0.0, d.get_dead(a)), "recién llegado, con el cuerpo al hombro (que no se guarda): decide de nuevo")
	assert_false(Burials.keeps_digging(Plan.bury(a, c, -1, Vector3.ZERO, "echa"), 2.0, d.get_dead(a)), "a la fosa común: lo llevaba al hombro")
	s.get_site(c).tumbas[0] = a
	s.get_site(c).tumbas[1] = 999   # un muerto que no está (partida vieja): no se toca
	assert_eq(b.orphan_graves(s.get_site(c), d), [0], "la fosa abierta de nadie se tapa")
	b.claim(a, 3, c, 0)
	assert_eq(b.orphan_graves(s.get_site(c), d), [], "la del que sigue cavando, no")
	d.bury(a, 0, 11.0, c)
	b.release(3)
	assert_eq(b.orphan_graves(s.get_site(c), d), [], "enterrado: es su tumba")
	assert_false(Burials.keeps_digging(dig, 4.0, d.get_dead(a)), "ya enterrado: no sigue (nunca dos veces)")

func test_la_tumba_bajo_el_mouse() -> void:
	var s := Sites.new()
	var d := Deaths.new()
	for yaw in [0.0, 0.7]:
		var c := s.place_cemetery(Vector3(30, 0, -10), yaw, 4, 2)
		var site := s.get_site(c)
		for i in Cemetery.capacity(4, 2):
			assert_eq(Cemetery.plot_at(site, Cemetery.plot_world(site, i)), i, "el centro de cada tumba es la suya (giro %.1f)" % yaw)
			var edge := Cemetery.plot_world(site, i) + Basis(Vector3.UP, yaw) * Vector3(Cemetery.PLOT_W * 0.45, 0, Cemetery.PLOT_D * 0.45)
			assert_eq(Cemetery.plot_at(site, edge), i, "y su borde también")
		assert_eq(Cemetery.plot_at(site, site.pos + Basis(Vector3.UP, yaw) * Vector3(0, 0, Cemetery.size_of(4, 2).y * 0.5 - 0.5)), -1, "el paso de la tranquera: ninguna")
		assert_eq(Cemetery.plot_at(site, site.pos + Vector3(50, 0, 50)), -1, "afuera: ninguna")
	var tip: GraveTip = autofree(GraveTip.new())
	tip.sites = s
	tip.deaths = d
	var cem := s.get_site(s.sites[0].id)
	cem.estado = "lista"
	var ilda := _dead(d, "Ilda", Vector3.ZERO)
	d.bury(ilda, 2, 10.0, int(cem.id))
	cem.tumbas[2] = ilda
	assert_eq(tip.text_at(Cemetery.plot_world(cem, 2)), Deaths.epitaph(d.get_dead(ilda)), "lo que dice su lápida")
	assert_eq(tip.text_at(Cemetery.plot_world(cem, 3)), "", "vacía: nada")
	var dig := _dead(d, "Cavando", Vector3.ZERO)
	cem.tumbas[3] = dig
	assert_eq(tip.text_at(Cemetery.plot_world(cem, 3)), "", "la que se está cavando todavía no tiene lápida")
