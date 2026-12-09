extends GutTest
## Las fases 2 y 3 de la auditoría de Gemini (8-dic, revision_gemini_fase_2.md y _3.md): los estados de la gente y
## llegar o no llegar. Cada prueba fija un hallazgo verificado y arreglado.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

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

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## `cut_at`: el camino hacia ahí (a menos de 2 m) se corta 25 m antes (encerrado o del otro lado del agua).
func _sim(pp: People, s: Sites, camp: Vector3, cut_at: Vector3 = Vector3.INF) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		if cut_at != Vector3.INF and Vector2(b.x - cut_at.x, b.z - cut_at.z).length() < 2.0:
			var dir := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			return PackedVector3Array([a, Vector3(b.x, a.y, b.z) - dir * 25.0])
		return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), camp)
	sim.stocks = _stocks(camp, {"galleta": 20})
	sim.sites = s
	sim.water = [{"uso": camp + Vector3(-8, 0, 0), "mira": camp + Vector3(-10, 0, 0), "nombre": "del pozo"}]
	add_child_autofree(sim)
	return sim

# ── Fase 2 ─────────────────────────────────────────────────────────────────

## 1. Al cazador en la cama de la curandera (o enfermo) no lo llaman a defender de los lobos; al sano, sí.
func test_al_cazador_acostado_no_lo_llaman_a_pelear() -> void:
	var s := Sites.new()
	var lodge := _built(s, "cazador", Vector3(20, 0, 20))
	var hut := _built(s, "curandera", Vector3(30, 0, 20))
	var pp := People.new()
	var victim := _adult(pp, Vector3(40, 0, 40))
	var sick := _adult(pp, Vector3(30, 0, 22))
	var fit := _adult(pp, Vector3(22, 0, 22))
	for h in [sick, fit]:
		h.job = lodge
		h.bow_shots = Archery.BOW_SHOTS
		h.arrows = Archery.QUIVER
	sick.health = 14.0
	sick.plan = [Plan.patient(hut, 0, PeopleSim.REST_S, "se repone en la choza de la curandera")]
	sick.step = 0
	fit.plan = [Plan.wait(60.0, "espera en su puesto")]
	fit.step = 0
	var sim := _sim(pp, s, Vector3.ZERO)
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.animals[9] = {"id": 9, "especie": "lobo", "lugar": 0, "macho": true, "pos": Vector3(42, 0, 42), "yaw": 0.0}
	sim.wildlife = w
	sim._call_hunters(9, victim)
	assert_eq(String(sick.current_step().get("k", "")), "paciente", "sigue en la cama")
	assert_true(fit.current_step().get("defensa", false) == true, "el sano sale a defender")

## 3. El rescate no baja al vigía de la torre.
func test_el_rescate_no_baja_al_vigia() -> void:
	var pp := People.new()
	var fallen := _adult(pp, Vector3(10, 0, 0))
	var guard := _adult(pp, Vector3(14, 0, 0))
	guard.plan = [Plan.watch(1, Vector3(14, 4, -2), 600.0, "vigila desde la torre")]
	guard.step = 0
	guard.walking = false
	var other := _adult(pp, Vector3(60, 0, 0))
	other.plan = [Plan.wait(60.0, "espera")]
	other.step = 0
	var sim := _sim(pp, Sites.new(), Vector3.ZERO)
	sim.fall(fallen)
	sim._send_rescuer(fallen)
	assert_eq(String(guard.current_step().get("k", "")), "vigilar", "sigue arriba")

## 4. Al que ya está a cubierto (adentro o arriba) ni la carga del jabalí ni el acecho de los lobos lo sacan.
func test_a_cubierto_no_lo_sacan() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Sites.door_of(s.get_site(hut)))
	p.home = hut
	p.plan = [Plan.sleep("duerme en su choza")]
	p.step = 0
	var sim := _sim(pp, s, Vector3.ZERO)
	var w := Wildlife.new()
	w.setup([], 7, 10)
	w.animals[3] = {"id": 3, "especie": "jabali", "lugar": 0, "macho": true, "pos": Vector3(22, 0, 2), "yaw": 0.0}
	sim.wildlife = w
	assert_true(p.out_of_reach())
	sim.boar_charge(p, 3)
	sim.wolves_spotted(p, 0)
	assert_eq(String(p.current_step().get("k", "")), "dormir", "sigue durmiendo adentro")

## 6 y 7. El que duerme en el suelo no toca la campana (como el de la manta); el vigía no ocupa un lugar al pie de la torre.
func test_la_campana_y_los_lugares() -> void:
	var pp := People.new()
	var nap := Plan.sleep("duerme donde está")
	nap["suelo"] = true
	var a := _adult(pp, Vector3(5, 0, 5))
	a.plan = [nap]
	a.step = 0
	var guard := _adult(pp, Vector3(8, 0, 5))
	guard.plan = [Plan.watch(1, Vector3(8, 4, 3), 600.0, "vigila")]
	guard.step = 0
	guard.walking = false
	var b := _adult(pp, Vector3(6, 0, 6))
	var sim := _sim(pp, Sites.new(), Vector3.ZERO)
	assert_false(sim._can_ring(a), "durmiendo en el suelo, no lo mandan a la soga")
	assert_false(sim._taken_near(b).has(guard.position), "el vigía está arriba")

# ── Fase 3 ─────────────────────────────────────────────────────────────────

## 1 y 2. A la cama que no se alcanza no se mete "adentro" desde lejos: duerme en el suelo donde quedó, a la vista.
func test_no_se_mete_adentro_desde_lejos() -> void:
	var camp := Vector3.ZERO
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(80, 0, 0))
	var door := Sites.door_of(s.get_site(hut))
	var pp := People.new()
	var p := _adult(pp, door + Vector3(0, 0, 30))
	p.home = hut
	Needs.set_value(p, Needs.REST, 10.0)
	var sim := _sim(pp, s, camp, door)
	sim.air_c = 0.0
	var slept := false
	for i in 600:
		sim.step(0.1)
		if String(p.current_step().get("k", "")) == "dormir" and not p.walking:
			slept = true
			assert_false(p.hidden(), "no queda escondido en medio del campo")
			assert_gt(Vector2(p.position.x - door.x, p.position.z - door.z).length(), 10.0)
			break
	assert_true(slept, "se durmió donde quedó: %s" % str(p.current_step()))

## 3. El caído al que no se llega: el rescatador no va y viene sin parar (antes, 28 decisiones en 30 s).
func test_al_caido_encerrado_no_van_y_vienen() -> void:
	var pp := People.new()
	var r := _adult(pp, Vector3(0, 0, 0))
	var q := _adult(pp, Vector3(40, 0, 0))
	var sim := _sim(pp, Sites.new(), Vector3.ZERO, q.position)
	sim.fall(q)
	var d0 := int(sim.stats.decisions)
	for i in 300: sim.step(0.1)
	assert_lt(int(sim.stats.decisions) - d0, 8, "decide pocas veces")
	assert_true(sim._rescues_for(r).has(q.id), "este no vuelve a intentarlo un rato (otro, sí)")
	assert_false(sim.rescues().has(q.id), "para los demás sigue abierto")

## 3 y 6. La campana a la que no se llega queda de lado; cuando cambia el mundo (y la malla está al día), se vuelve a probar.
func test_la_campana_de_lado_y_el_mundo_que_cambia() -> void:
	var s := Sites.new()
	var bell := _built(s, "campana", Vector3(30, 0, 30))
	var pp := People.new()
	var p := _adult(pp, Vector3(0, 0, 0))
	var sim := _sim(pp, s, Vector3.ZERO)
	p.plan = [Plan.go_to(Vector3(30, 0, 30), "corre a la campana"), Plan.ring_bell(bell, Vector3(30, 0, 30), 30.0, "toca la campana")]
	p.step = 0
	assert_true(sim._unreachable_work(p), "la soga del otro lado")
	assert_true(sim.vetoed(p.id, "o%d" % bell), "este no vuelve a ir un rato")
	assert_false(s.blocked(bell, sim.now_hours()), "la campana no queda de lado para todos (el revisor)")
	sim.world_changed()
	assert_false(sim.vetoed(p.id, "o%d" % bell), "con el portón, se vuelve a probar")

## 3. La cama del herido que no se alcanza queda de lado: lo llevan a otra.
func test_la_cama_del_herido_de_lado() -> void:
	var s := Sites.new()
	var near := _built(s, "choza", Vector3(10, 0, 0))
	var far := _built(s, "choza", Vector3(40, 0, 0))
	var pp := People.new()
	var q := _adult(pp, Vector3(0, 0, 0))
	var sim := _sim(pp, s, Vector3.ZERO)
	assert_eq(int(sim._bed_near(Vector3.ZERO, q)[1]), near)
	sim._veto_for(q.id, "o%d" % near)
	assert_eq(int(sim._bed_near(Vector3.ZERO, q)[1]), far, "a la de al lado no llegan con este herido: a la otra")
	var q2 := _adult(pp, Vector3(1, 0, 0))
	assert_eq(int(sim._bed_near(Vector3.ZERO, q2)[1]), near, "con otro herido, la de al lado sigue sirviendo")
