extends GutTest
## La fase 14 de la auditoría de Gemini (9-dic, revision_gemini_fase_14.md): dos personas en el mismo cuadro, y lo que
## se reserva y no se suelta. Los tres de gravedad media; cada prueba cae con su arreglo deshecho.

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

func _sim(pp: People, s: Sites) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	return sim

# ── #5: el herido que muere al hombro suelta a quien lo llevaba ────────────────────────────────────────────────────

func test_el_herido_que_muere_al_hombro_suelta_a_quien_lo_llevaba() -> void:
	var s := Sites.new()
	var hut := _built(s, "curandera", Vector3(80, 0, 0))
	var pp := People.new()
	var r := _adult(pp, Vector3(10, 0, 0))
	var h := _adult(pp, Vector3(10, 0, 0))
	var sim := _sim(pp, s)
	sim.deaths = Deaths.new()
	h.fallen = 1.0
	h.carried_by = r.id
	r.carry = "herido"
	r.carry_n = 1
	r.plan = [Plan.go_to(Vector3(80, 0, 0), "lo lleva a la curandera"), Plan.lay_down(h.id, hut, "lo acuesta", 0)]
	r.step = 0
	sim.die(h, "heridas")
	assert_eq(r.carry, "", "ya no lo lleva (antes seguía hasta la cama a paso de cargado, sin nadie)")
	assert_false(r.plan.any(func(st): return st.get("k") == "acostar"), "y deja el viaje")

func test_el_que_iba_a_buscar_al_herido_tambien_lo_suelta() -> void:
	var s := Sites.new()
	var hut := _built(s, "curandera", Vector3(80, 0, 0))
	var pp := People.new()
	var r := _adult(pp, Vector3(0, 0, 0))
	var h := _adult(pp, Vector3(40, 0, 0))
	var sim := _sim(pp, s)
	sim.deaths = Deaths.new()
	h.fallen = 1.0
	r.plan = [Plan.go_to(Vector3(40, 0, 0), "va al caído"), Plan.rescue(h.id, Vector3(40, 0, 0), "lo levanta"), Plan.go_to(Vector3(80, 0, 0), "lo lleva"), Plan.lay_down(h.id, hut, "lo acuesta", 0)]
	r.step = 0
	sim.die(h, "heridas")
	assert_false(r.plan.any(func(st): return st.get("k") in ["rescatar", "acostar"]), "el revisor: seguía hasta el cuerpo con la cama tomada")

# ── #6: la presa en la mesa de una cabaña que se demuele queda en el suelo ─────────────────────────────────────────

func test_la_presa_de_la_mesa_demolida_queda_en_el_suelo() -> void:
	var s := Sites.new()
	var lodge := _built(s, "cazador", Vector3(30, 0, 0))
	var other := _built(s, "cazador", Vector3(90, 0, 0))
	var pp := People.new()
	_adult(pp)
	var sim := _sim(pp, s)
	var w := Wildlife.new()
	w.carcasses[5] = {"especie": "ciervo", "macho": true, "por": -1, "mesa": lodge, "pos": Sites.table_of(s.get_site(lodge)), "yaw": 0.0}
	w.carcasses[6] = {"especie": "ciervo", "macho": false, "por": -1, "mesa": other, "pos": Sites.table_of(s.get_site(other)), "yaw": 0.0}
	sim.wildlife = w
	sim.forget_sites([lodge])
	assert_eq(int(w.carcasses[5].mesa), -1, "la de la cabaña demolida queda en el suelo (antes, atada a una obra que no existe)")
	assert_eq(int(w.carcasses[5].cabana), other, "y pasa a la otra cabaña")
	assert_eq(int(w.carcasses[6].mesa), other, "la de la otra cabaña, en su mesa")
	w.carcasses.erase(6)
	assert_eq(Hunting.carcass_for(s.get_site(other), s.get_site(other).pos, 10.0, w, {}), 5, "su cazador la va a buscar aunque esté fuera de su zona (el revisor: nadie la buscaba)")

# ── #7: al cargar, talar, plantar, rastrillar y los caminos recuperan su reserva ───────────────────────────────────

func test_al_cargar_se_rearman_las_reservas_de_los_trabajos() -> void:
	var s := Sites.new()
	var salina := _built(s, "salina", Vector3(40, 0, 40))
	s.get_site(salina)["sal"] = 1.6   # un saco
	var h := Harvest.new()
	h.build({"pine_large": [Transform3D(Basis(), Vector3(10, 0, 0))]})
	var r := Roads.new()
	var road := int(r.add(PackedVector3Array([Vector3(0, 0, 20), Vector3(40, 0, 20)]), [{}, {}]).id)
	var t: Dictionary = r.get_road(road).tramos[0]
	t.nivel = 0
	t.meta = 1   # una mejora que pide piedra
	var pp := People.new()
	var a := _adult(pp)
	var b := _adult(pp)
	var c := _adult(pp)
	var d := _adult(pp)
	var e := _adult(pp)
	a.plan = [Plan.go_to(Vector3(10, 0, 1), "va al pino"), Plan.work(0, 20.0, "hacha", Vector3(10, 0, 0), "tala el pino", 99)]   # el hachero de una leñera: su zona, sin marca
	b.plan = [Plan.go_to(Vector3(40, 0, 41), "va a la salina"), Plan.rake(salina, Vector3(40, 0, 40), "rastrilla un saco")]
	c.plan = [Plan.tamp(road, 0, 0.0, 20.0, Vector3(5, 0, 20), "apisona el camino")]
	d.plan = [Plan.go_to(Vector3(5, 0, 20), "lleva piedra"), Plan.road_stone(road, 0, 0.0, Vector3(5, 0, 20), "echa la piedra")]
	d.carry = "piedra"
	d.carry_n = 2
	e.plan = [Plan.go_to(Vector3(10, 0, 1), "va al mismo pino")]
	for p in pp.all(): p.step = 0
	var sim := _sim(pp, s)
	sim.harvest = h
	sim.roads = r
	sim.restore_works()
	assert_eq(h.reserved_by(a.id), 0, "el pino que talaba sigue siendo suyo")
	assert_false(h.reserve(0, e.id, true), "y otro no se lo toma")
	assert_eq(s.rake_free(salina), 0, "el saco que iba a rastrillar, reservado")
	assert_eq(r.reserved_by(c.id), [road, 0], "el tramo que apisonaba, suyo")
	assert_eq(r.stone_missing(road, 0), Roads.stone_need(t) - 2, "y la piedra que trae, en camino")

func test_al_cargar_reserva_como_al_decidir() -> void:
	var s := Sites.new()
	var h := Harvest.new()
	h.build({"pine_large": [Transform3D(Basis(), Vector3(10, 0, 0)), Transform3D(Basis(), Vector3(20, 0, 0))]})
	var r := Roads.new()
	var road := int(r.add(PackedVector3Array([Vector3(0, 0, 20), Vector3(40, 0, 20)]), [{}, {}]).id)
	var pp := People.new()
	var peon := _adult(pp)
	var planter := _adult(pp)
	var tamper := _adult(pp)
	peon.plan = [Plan.work(0, 20.0, "hacha", Vector3(10, 0, 0), "tala el pino")]   # sin oficio: el pino tiene que estar marcado
	planter.plan = [Plan.plant(1, 10.0, Vector3(20, 0, 0), "planta un retoño")]
	tamper.plan = [Plan.tamp(road, 0, 7.5, 20.0, Vector3(10, 0, 20), "apisona")]   # el tramo empezaba en 7,5: el camino se partió
	for p in pp.all(): p.step = 0
	var sim := _sim(pp, s)
	sim.harvest = h
	sim.roads = r
	sim.restore_works()
	assert_eq(h.reserved_by(peon.id), -1, "el pino desmarcado antes de guardar no queda reservado (el revisor)")
	assert_eq(h.reserved_by(planter.id), 1, "el lugar donde planta, sí")
	assert_eq(r.reserved_by(tamper.id), [], "otro pedazo del camino no se reserva (el revisor: lo tomaban dos)")
