extends GutTest
## Las nasas de anguilas (10-dic, la tercera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Traps). Una obra menor en
## la orilla de un lago que revisa el pescador cuya zona la cubre: pica según la estación (más con lluvia, nada en
## invierno), lo de adentro se pudre a las 48 horas, cada revisión la gasta y rota se repara con lino. Los números son
## PROPUESTOS: las pruebas los leen de las constantes.

var _day0 := 0
var _hour0 := 0.0

func before_each() -> void:   # las pruebas cambian el reloj: se devuelve siempre (el revisor del 10-dic)
	_day0 = Clock.day
	_hour0 = Clock.hour

func after_each() -> void:
	Clock.day = _day0
	Clock.hour = _hour0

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

func _built(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

## Un lugar de pesca de lago junto a `at` (donde se para el que revisa la nasa).
func _lake(at: Vector3) -> Harvest:
	var h := Harvest.new()
	h.add_fishing([{"pos": at + Vector3(0.5, 0, 0), "mira": at + Vector3(3, 0, 0), "agua": "lago"}, {"pos": at + Vector3(40, 0, 0), "mira": at + Vector3(43, 0, 0), "agua": "mar"}])
	return h

func _own(st: Stocks, id: int) -> int:
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == "anguila": return i
	return -1

# ── La cuenta pura ──────────────────────────────────────────────────────────────────────────────────────────────────

func test_pica_segun_la_estacion() -> void:
	var s := {}
	Traps.tick(s, 24.0, 0, 0.0, 24.0)
	assert_almost_eq(float(s.atrapado), Traps.RATE[0], 0.0001, "primavera: lo de un día")
	var fall := {}
	Traps.tick(fall, 24.0, 2, 0.0, 24.0)
	assert_almost_eq(float(fall.atrapado), Traps.RATE[2], 0.0001, "otoño pica más")
	var wet := {}
	Traps.tick(wet, 24.0, 2, Traps.RAIN_AT, 24.0)
	assert_almost_eq(float(wet.atrapado), Traps.RATE[2] * Traps.RAIN_X, 0.0001, "y con lluvia más todavía")
	var winter := {}
	Traps.tick(winter, 48.0, 3, 1.0, 48.0)
	assert_eq(float(winter.get("atrapado", 0.0)), 0.0, "en invierno el lago está helado")
	var broken := {"uso": Traps.LIFE}
	Traps.tick(broken, 48.0, 2, 0.0, 48.0)
	assert_eq(float(broken.get("atrapado", 0.0)), 0.0, "rota no pesca")

func test_lo_de_adentro_se_pudre_a_las_48_horas() -> void:
	var s := {"atrapado": 2.4}
	assert_eq(Traps.tick(s, 1.0, 0, 0.0, 100.0), 0)
	assert_almost_eq(float(s.desde), 100.0, 0.0001, "desde la primera anguila entera")
	assert_eq(Traps.tick(s, 1.0, 0, 0.0, 100.0 + Traps.ROT_H - 1.0), 0, "todavía no")
	assert_eq(Traps.hours_left(s, 100.0 + Traps.ROT_H - 1.0), 1.0)
	var lost := Traps.tick(s, 1.0, 0, 0.0, 100.0 + Traps.ROT_H)
	assert_eq(lost, 2, "a las 48 horas se pudre todo lo de adentro")
	assert_eq(Traps.inside(s), 0)
	assert_lt(float(s.atrapado), 1.0, "queda la fracción que va picando")
	assert_eq(int(s.podridas), 2, "la ficha las cuenta")

func test_cuando_toca_revisarla() -> void:
	var s := {"atrapado": 1.2, "desde": 100.0}
	assert_false(Traps.ripe(s, 101.0), "con una sola y recién: espera otra")
	assert_true(Traps.ripe(s, 100.0 + Traps.LATE_H), "con una que ya lleva tanto: antes de que se pudra")
	s["atrapado"] = float(Traps.CHECK_AT)
	assert_true(Traps.ripe(s, 101.0), "con dos, va")
	assert_eq(Traps.task(s, 101.0, 10, 0), "revisar")
	assert_eq(Traps.task(s, 101.0, 0, 0), "", "con su pila llena no")
	assert_eq(Traps.wait_why(s, 101.0, 0, 0, 2), "su pila está llena")
	s["uso"] = Traps.LIFE
	assert_eq(Traps.task(s, 101.0, 10, 1), "revisar", "rota y con anguilas: primero lo de adentro, que se pudre")
	s["atrapado"] = 0.3
	assert_eq(Traps.task(s, 101.0, 10, 1), "reparar", "después, repararla")
	assert_eq(Traps.task(s, 101.0, 10, 0), "", "sin lino no")
	assert_eq(Traps.wait_why(s, 101.0, 10, 0, 2), "está rota: hay que repararla con lino")
	s["uso"] = 0
	assert_eq(Traps.wait_why(s, 101.0, 10, 0, 3), "en invierno el lago está helado: no pican")

func test_revisarla_la_gasta() -> void:
	var s := {"atrapado": 3.5, "desde": 50.0}
	assert_eq(Traps.collect(s, 2), 2, "hasta lo que entra en su pila")
	assert_eq(int(s.uso), 1, "cada revisión la gasta")
	assert_eq(Traps.inside(s), 1, "lo que no entró queda adentro")
	assert_almost_eq(float(s.desde), 50.0, 0.0001, "y sigue contando desde la primera")
	assert_eq(Traps.collect(s, 10), 1)
	assert_eq(float(s.desde), -1.0, "vacía, el reloj se para")
	for i in Traps.LIFE: s["atrapado"] = 2.0; Traps.collect(s, 10)
	assert_true(Traps.broken(s), "a las %d revisiones se rompe" % Traps.LIFE)
	Traps.repair(s)
	assert_false(Traps.broken(s), "el lino la arregla")

func test_lo_que_dice_la_ficha() -> void:
	var s := {"atrapado": 2.0, "desde": 10.0, "uso": 3, "podridas": 4}
	var t := Traps.state_text(s, 2, 0.0, 20.0, "", 10)
	assert_true(t.contains("Pican unas 1.75 anguilas por día."), t)
	assert_true(t.contains("Adentro: 2 (se pudren en 38 horas"), t)
	assert_true(t.contains("Aguanta 7 revisiones más."), t)
	assert_true(t.contains("Se pudrieron adentro: 4."), t)
	assert_false(t.contains("Ningún pescador"), "la cubre una choza")
	assert_true(Traps.state_text({}, 0, 0.0, 0.0, "Nadie la revisa.", 10).begins_with("Nadie la revisa."), "por qué nadie la revisa, primero")
	assert_true(Traps.state_text({"uso": Traps.LIFE}, 0, 0.0, 0.0, "", 10).contains("Está rota"))
	assert_true(Traps.state_text({"atrapado": 2.0, "desde": 10.0}, 2, 0.0, 20.0, "", 0).contains("Su pila está llena"), "con la pila llena se pudre adentro: lo dice")
	assert_true(Traps.state_text({"uso": Traps.LIFE - 1}, 2, 0.0, 20.0, "", 10).contains("Aguanta 1 revisión más."), "en singular")

# ── En el juego ─────────────────────────────────────────────────────────────────────────────────────────────────────

func test_va_en_la_orilla_de_un_lago() -> void:
	var h := _lake(Vector3.ZERO)
	assert_gte(h.lake_spot_near(Vector3.ZERO, Traps.SHORE_M), 0, "junto al lugar de pesca del lago")
	assert_eq(h.lake_spot_near(Vector3(40, 0, 0), Traps.SHORE_M), -1, "el del mar no sirve")
	assert_eq(h.lake_spot_near(Vector3(10, 0, 0), Traps.SHORE_M), -1, "lejos del lago tampoco")
	assert_true("nasa" in TownHall.LEVELS[2].desbloquea, "la desbloquea el ayuntamiento nivel 2")
	assert_true(PeopleBalance.FOODS.has("anguila") and "anguila" in Marketplace.MEAT_FISH)

func test_dos_pescadores_no_van_a_la_misma_nasa() -> void:
	var st := _stocks(Vector3.ZERO, {"lino": 3})
	var s := Sites.new()
	var hut := _built(s, st, "pescador", Vector3(6, 0, 0))
	var near := _built(s, st, "nasa", Vector3(0, 0, 0))
	var far := _built(s, st, "nasa", Vector3(0, 0, 60))   # fuera de la zona de la choza
	s.get_site(near)["atrapado"] = 3.0
	s.get_site(near)["desde"] = 10.0
	s.get_site(far)["atrapado"] = 3.0
	s.get_site(far)["desde"] = 10.0
	var pp := People.new()
	var a := _adult(pp, Vector3(5, 0, 1))
	var b := _adult(pp, Vector3(5, 0, -1))
	a.job = hut
	b.job = hut
	var ctx := {"sites": s, "harvest": _lake(Vector3.ZERO), "stocks": st}
	var job := Decider.trap_job_of(a, s.get_site(hut), ctx, 20.0)
	assert_eq(int(job.obra), near, "la de su zona")
	assert_eq(String(job.tarea), "revisar")
	ctx["nasas"] = {near: a.id}
	assert_true(Decider.trap_job_of(b, s.get_site(hut), ctx, 20.0).is_empty(), "si ya va otro, no (y la de afuera de la zona no es suya)")
	assert_false(Decider.trap_job_of(a, s.get_site(hut), ctx, 20.0).is_empty(), "el que ya va la sigue teniendo")
	assert_true(s.trap_tended(s.get_site(near)), "la choza la cubre")
	assert_false(s.trap_tended(s.get_site(far)), "a esta no")

func test_el_pescador_revisa_y_repara_la_nasa() -> void:
	var st := _stocks(Vector3.ZERO, {"lino": 2})
	var s := Sites.new()
	var hut := _built(s, st, "pescador", Vector3(8, 0, 4))
	var nasa := _built(s, st, "nasa", Vector3(0, 0, 0))
	s.get_site(hut)["cupo"] = 1
	s.get_site(hut)["auto"] = false
	s.get_site(nasa)["atrapado"] = 3.0
	s.get_site(nasa)["desde"] = 0.0
	s.get_site(nasa)["uso"] = Traps.LIFE - 1   # la revisión que viene la rompe
	var pp := People.new()
	var p := _adult(pp, Vector3(7, 0, 4))
	p.job = hut
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.harvest = _lake(Vector3.ZERO)
	add_child_autofree(sim)
	Clock.day = 2 * Clock.DAYS_PER_SEASON + 2   # otoño
	Clock.hour = 9.0
	s.get_site(nasa)["desde"] = sim.now_hours()
	var food0 := st.total()
	var saw := {}
	for f in 20000:
		sim.step(1.0 / 30.0)
		var cur: Dictionary = p.current_step()
		if String(cur.get("k", "")) == "nasa": saw[String(cur.get("accion", ""))] = true
		if saw.has("reparar") and not Traps.broken(s.get_site(nasa)) and p.carry == "": break
	assert_true(saw.has("revisar") and saw.has("reparar"), "la revisó y la reparó: %s" % str(saw.keys()))
	assert_gte(int(st.piles[_own(st, nasa)].n), 3, "las anguilas en la pila de la nasa")
	assert_eq(int(st.produced.get("anguila", 0)), int(st.piles[_own(st, nasa)].n), "recién al sacarlas son comida")
	assert_false(Traps.broken(s.get_site(nasa)), "reparada")
	assert_eq(int(st.used.get("lino", 0)), Traps.REPAIR_LINO, "con un atado de lino")
	var hands := 0
	for q in pp.all(): if st.is_food(q.carry): hands += q.carry_n
	assert_eq(st.total() + s.stored_food() + st.eaten_total() + st.spoiled_total() + hands, food0 + st.produced_food(), "las raciones cuadran")
	# Se guarda y se lee
	var back := Sites.new()
	s.get_site(nasa)["podridas"] = 5
	s.get_site(nasa)["desde"] = 123.5
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_almost_eq(float(back.get_site(nasa).get("atrapado", 0.0)), float(s.get_site(nasa).get("atrapado", 0.0)), 0.01)
	assert_eq(int(back.get_site(nasa).get("uso", 0)), int(s.get_site(nasa).get("uso", 0)))
	assert_eq(int(back.get_site(nasa).get("podridas", 0)), 5)
	assert_almost_eq(float(back.get_site(nasa).get("desde", -1.0)), 123.5, 0.01, "el reloj de lo que se pudre sigue al cargar")
	var read := Plan.sanitize([Plan.trap(nasa, Vector3(3, 0, 0), "reparar", Traps.REPAIR_S, "remienda")])
	assert_eq(String(read[0].accion), "reparar", "el paso de la nasa sobrevive al guardado")
	# El tiempo corre sobre las nasas: en otoño pican; lo que nadie saca se pudre
	s.get_site(nasa)["atrapado"] = 0.0
	s.get_site(nasa).erase("desde")
	var rot := 0
	for h in 72: rot += s.tend_traps(1.0, 2, 0.0, 1000.0 + float(h) + 1.0)
	assert_gt(rot, 0, "tres días sin revisar en otoño: se pudren adentro")

func test_dos_pescadores_en_el_juego_no_van_a_la_misma_nasa() -> void:
	# Los dos deciden en el mismo cuadro: el segundo tiene que ver el plan del primero (PeopleSim._trap_claims)
	var st := _stocks(Vector3.ZERO, {})
	var s := Sites.new()
	var hut := _built(s, st, "pescador", Vector3(8, 0, 4))
	var nasa := _built(s, st, "nasa", Vector3(0, 0, 0))
	s.get_site(hut)["cupo"] = 2
	s.get_site(hut)["auto"] = false
	s.get_site(nasa)["atrapado"] = 3.0
	var pp := People.new()
	var a := _adult(pp, Vector3(7, 0, 4))
	var b := _adult(pp, Vector3(7, 0, 5))
	a.job = hut
	b.job = hut
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.harvest = _lake(Vector3.ZERO)
	add_child_autofree(sim)
	Clock.day = 2 * Clock.DAYS_PER_SEASON + 2
	Clock.hour = 9.0
	s.get_site(nasa)["desde"] = sim.now_hours()
	sim.step(1.0 / 30.0)
	var going := 0
	for q in [a, b]:
		for i in range(q.step, q.plan.size()):
			if String(q.plan[i].get("k", "")) == "nasa": going += 1
	assert_eq(going, 1, "uno solo va a la nasa; el otro hace lo suyo")

func test_la_herramienta_pide_la_orilla_de_un_lago() -> void:
	var t := TerrainData.new(120, 1.0)
	t.sea_level = 0.0
	for i in t.heights.size(): t.heights[i] = 5.0
	var s := Sites.new()
	s.unlock_all = true
	var bt := BuildTool.new()
	bt.sites = s
	bt.terrain = t
	bt.harvest = _lake(Vector3(40, 5, 40))
	bt.tipo = "nasa"
	add_child_autofree(bt)
	assert_eq(bt.check(Vector3(40, 5, 40)), "", "junto al lugar de pesca del lago")
	assert_eq(bt.check(Vector3(60, 5, 60)), "lejos de un lago: la nasa va en la orilla de un lago")
	bt._face_sea(Vector3(40, 5, 40))
	assert_almost_eq(bt.yaw, atan2(2.5, 0.0), 0.01, "de frente al lago (la pila queda en tierra)")
