extends GutTest
## La fase 8 de la auditoría de Gemini (8-dic, revision_gemini_fase_8.md): familias, viviendas, llegadas, cunas,
## partidas y el libro de cuentas. Cada prueba fija un hallazgo verificado.

func _flat_terrain() -> TerrainData:
	var t := TerrainData.new(120, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 5.0
	return t

func _adult(pp: People, sex: String = "m", age: float = 26.0, at: Vector3 = Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.sex = sex
	p.born = Person.born_for(age, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

# ── F8-01: Ledger cuenta materiales en obras/caminos (usado) y despensas/puestos (hay)

func test_f8_01_ledger_cuenta_construccion_y_despensas() -> void:
	var pp := People.new()
	_adult(pp)
	var st := Stocks.new()
	st.setup([])
	var p_wood := st.add_pile("madera", Transform3D(), Vector3.ZERO)
	var p_food := st.add_pile("pan", Transform3D(), Vector3.ZERO)
	var p_fuel := st.add_pile("leña", Transform3D(), Vector3.ZERO)
	st.deposit_at(p_wood, "madera", 10)
	st.deposit_at(p_food, "pan", 8)
	st.deposit_at(p_fuel, "leña", 5)
	var s := Sites.new()
	var hid := _built(s, "choza", Vector3(10, 0, 0))
	var led := Ledger.new()
	led.start(pp.all(), st, s)
	# Día 1: se entregan 6 troncos a una obra nueva y la casa guarda el pan y la leña en su despensa
	var obra := s.place("choza", Vector3(25, 0, 0))
	st.piles[p_wood].n -= 6
	assert_true(s.deliver(obra, "madera", 6, 1))
	st.piles[p_food].n -= 8
	s.store_food(hid, "pan", 8)
	st.piles[p_fuel].n -= 5
	s.store_fuel(hid, "leña", 5)
	var r1 := led.record(1, pp.all(), [], st, s)
	assert_eq(int(r1.usado.get("madera", 0)), 6, "los troncos entregados a una obra deben figurar en usado")
	assert_eq(int(r1.hay.get("pan", 0)), 8, "la comida en la despensa de la casa debe seguir contando en hay")
	assert_eq(int(r1.hay.get("leña", 0)), 5, "la leña guardada en la casa debe seguir contando en hay")

# ── F8-02: Una casa, una familia (Homes.plan paso 0 y FamiliesRun.home_for) y no casas en demolición

func test_f8_02_una_casa_una_familia_y_no_en_demolicion() -> void:
	var s := Sites.new()
	var h1 := _built(s, "choza", Vector3(10, 0, 0))
	s.get_site(h1)["nivel"] = 2   # 6 camas
	var pp := People.new()
	var f1a := _adult(pp, "f", 28.0)
	var f1b := _adult(pp, "m", 29.0)
	f1a.family = 1
	f1b.family = 1
	f1a.partner = f1b.id
	f1b.partner = f1a.id
	f1a.home = h1
	f1b.home = h1
	var f2a := _adult(pp, "f", 24.0)
	var f2b := _adult(pp, "m", 25.0)
	f2a.family = 2
	f2b.family = 2
	f2a.partner = f2b.id
	f2b.partner = f2a.id
	Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3.ZERO], Callable(), INF)
	assert_eq(f2a.home, -1, "una segunda familia no debe meterse en la casa de la primera familia")
	assert_eq(f2b.home, -1)
	# Dos solteros tampoco deben emparejarse dentro de la casa de otra familia
	var w := _adult(pp, "f", 22.0)
	var m := _adult(pp, "m", 23.0)
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	var fr := FamiliesRun.new()
	add_child_autofree(fr)
	fr.setup(pp, sim, s, Stocks.new(), null)
	assert_eq(fr.home_for(w, m), -1, "FamiliesRun.home_for no debe asignar la casa de otra familia")
	# Una casa vacía pero marcada para demoler no debe recibir mudanzas
	var h_dem := _built(s, "choza", Vector3(20, 0, 0))
	s.mark_demolish(h_dem)
	Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3.ZERO], Callable(), INF)
	assert_eq(w.home, -1, "no debe mudar aldeanos a una casa en demolición")
	assert_eq(fr.home_for(w, m), -1, "no debe formar pareja en una casa en demolición")

# ── F8-03: Bebé sin casa tras demolición conserva cuna en el campamento ──────

func test_f8_03_bebe_sin_casa_tiene_cuna_en_campamento() -> void:
	var s := Sites.new()
	var hid := _built(s, "choza", Vector3(50, 0, 50))
	var pp := People.new()
	var mom := _adult(pp, "f", 25.0, Vector3(50, 0, 50))
	var dad := _adult(pp, "m", 27.0, Vector3(50, 0, 50))
	mom.family = 1
	dad.family = 1
	mom.partner = dad.id
	dad.partner = mom.id
	mom.home = hid
	dad.home = hid
	var baby := pp.add_baby(mom, dad, float(Clock.day), 42, Sites.door_of(s.get_site(hid)), null)
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3(0, 0, 0))
	sim.sites = s
	add_child_autofree(sim)
	sim.forget_sites([hid])
	s.demolish(hid)
	sim.think(baby, 0.1)
	var cv := CradlesView.new()
	add_child_autofree(cv)
	cv.setup(pp, s, null)
	cv.refresh()
	assert_eq(baby.home, -1)
	assert_lt(Vector2(baby.position.x, baby.position.z).length(), 15.0, "el bebé sin casa va al campamento, no queda en el lote demolido")
	assert_eq(cv.count(), 1, "CradlesView dibuja la cuna del bebé sin casa en el campamento")

# ── F8-04: ArrivalsRun.free_beds y aviso de gente al raso respetan family_house

func test_f8_04_cupo_botes_y_aviso_respetan_casas_de_familia() -> void:
	var s := Sites.new()
	var h1 := _built(s, "choza", Vector3(10, 0, 0))
	s.get_site(h1)["nivel"] = 2   # 6 camas
	var pp := People.new()
	var f1a := _adult(pp, "f", 28.0)
	var f1b := _adult(pp, "m", 29.0)
	f1a.family = 1
	f1b.family = 1
	f1a.partner = f1b.id
	f1b.partner = f1a.id
	f1a.home = h1
	f1b.home = h1
	var solo := _adult(pp, "m", 30.0)   # soltero sin casa: no puede entrar a h1
	assert_eq(solo.home, -1)
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	var fr := FamiliesRun.new()
	add_child_autofree(fr)
	fr.setup(pp, sim, s, Stocks.new(), null)
	var ar := ArrivalsRun.new()
	ar.people = pp
	ar.sites = s
	add_child_autofree(ar)
	assert_eq(ar.free_beds(), 0, "las camas libres de una casa familiar no están disponibles para invitar otra familia en bote")
	assert_true(fr.has_method("waiting_notice"), "FamiliesRun debe ofrecer waiting_notice respetando casas familiares")
	var notice: String = fr.call("waiting_notice") if fr.has_method("waiting_notice") else ""
	assert_ne(notice, "", "debe avisar cuando un soltero duerme al raso y la única casa con camas pertenece a una familia")

# ── F8-05: People.add_family y add_arrivals emiten added en vez de changed ───

func test_f8_05_add_family_emite_added_sin_borrar_caminos() -> void:
	var pp := People.new()
	var walker := _adult(pp, "m", 25.0, Vector3(0, 0, 0))
	var changed_n := [0]
	var added_ids: Array = []
	pp.changed.connect(func(): changed_n[0] += 1)
	pp.added.connect(func(id: int): added_ids.append(id))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	walker.plan = [Plan.go_to(Vector3(30, 0, 0), "camina")]
	walker.step = 0
	sim.think(walker, 0.2)
	assert_true(sim._walks.has(walker.id), "el aldeano ya tiene su caminata activa")
	var fam := pp.add_family(3, 77, Vector3(10, 0, 10), null, 10.0)
	assert_eq(changed_n[0], 0, "add_family no debe emitir changed (rearmaría toda la aldea)")
	assert_eq(added_ids.size(), fam.size(), "add_family debe emitir added por cada recién llegado")
	assert_true(sim._walks.has(walker.id), "la caminata de los aldeanos existentes no debe borrarse al llegar un bote")

# ── F8-06: ArrivalsRun.landing revalida si un muro cerró la playa ────────────

func test_f8_06_arrivals_landing_revalida_si_se_bloquea_la_playa() -> void:
	var t := TerrainData.new(120, 2.0)
	t.sea_level = 0.0
	for z in t.size:
		for x in t.size:
			var h := -2.0 if z < 55 else (0.4 if z < 60 else 3.0)
			t.heights[z * t.size + x] = h
	var pp := People.new()
	var blocked_now := [false]
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array:
		if blocked_now[0]: return PackedVector3Array([a, a])
		return PackedVector3Array([a, b])
	sim.setup(pp, t, RID(), Vector3(120.0, 3.0, 145.0))
	add_child_autofree(sim)
	var ar := ArrivalsRun.new()
	ar.terrain = t
	ar.people_sim = sim
	add_child_autofree(ar)
	var first := ar.landing()
	assert_false(first.is_empty(), "con paso libre encuentra playa")
	blocked_now[0] = true
	sim.world_changed()
	var second := ar.landing()
	assert_true(second.is_empty(), "si una empalizada cierra el acceso a la costa, landing() debe invalidar la playa vieja")

# ── F8-07: PeopleSim.leave libera al rescatador si se lleva al familiar caído

func test_f8_07_leave_libera_al_rescatador_del_familiar_caido() -> void:
	var pp := People.new()
	var dad := _adult(pp, "m", 32.0, Vector3(0, 0, 0))
	var mom := _adult(pp, "f", 30.0, Vector3(5, 0, 0))
	var rescuer := _adult(pp, "m", 28.0, Vector3(5, 0, 0))
	dad.partner = mom.id
	mom.partner = dad.id
	dad.family = 1
	mom.family = 1
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	add_child_autofree(sim)
	mom.fallen = 1.0
	mom.carried_by = rescuer.id
	rescuer.carry = "herido"
	rescuer.carry_n = 1
	rescuer.plan = [Plan.go_to(Vector3(10, 0, 0), "lleva al herido")]
	rescuer.step = 0
	sim.leave([dad, mom])
	assert_null(pp.get_person(mom.id))
	assert_eq(rescuer.carry, "", "el rescatador debe soltar 'herido' cuando el familiar abandona la isla")
	assert_true(rescuer.plan.is_empty(), "el plan de rescate debe interrumpirse")
