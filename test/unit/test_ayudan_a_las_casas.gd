extends GutTest
## El del puesto parado ayuda a levantar las casas (las casas primero, 5-dic): el año emulado de la semilla 1234 dejaba las dos
## chozas del invierno al 0 % porque los ocho tenían puesto (la leñera llegaba a su meta y esperaba, la
## granja esperaba el invierno) y nadie les llevaba madera; el invierno los agarraba en la carpa. Ahora el
## que espera en su puesto lleva material y construye una CASA mientras alguien duerma sin cama; por
## cualquier otra obra no deja su puesto.

func _person(at: Vector3) -> Person:
	var p := Person.new()
	p.born = Person.born_for(30.0, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-10.0, 0.0, -12.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	st.deposit("madera", 10)
	return st

## Una recolectora parada por su meta, con su recolectora; y una obra `tipo` a 15 m. Lo que hace ella.
func _what_she_does(tipo: String, obra_at := Vector3(40, 5, 55), hour := 9.0, peon := false, day := 10) -> Dictionary:
	var keep := [Clock.day, Clock.hour]
	Clock.day = day
	Clock.hour = hour
	var flat := TerrainData.new(110, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var job_id := s.place("recolectora", Vector3(40, 5, 40))
	var job := s.get_site(job_id)
	job.estado = "lista"
	job.auto = false
	job.cupo = 0 if peon else 1
	job["parado"] = true   # llegó a su meta: espera en su puesto
	var obra := s.place(tipo, obra_at)
	var pp := People.new()
	var she := pp.add(_person(Vector3(40, 5, 44)))
	she.job = -1 if peon else job_id
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	sim.tents = [Vector3(50, 5, 30)]
	add_child_autofree(sim)
	var seen := {}
	for i in 900:
		sim.step(0.1)
		if not she.why.is_empty(): seen[String(she.why[0][0])] = true
		if int(s.get_site(obra).get("llego", {}).get("madera", 0)) > 0: break
	var out := {"seen": seen, "llego": int(s.get_site(obra).get("llego", {}).get("madera", 0)), "sin_cama": s.homeless}
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return out

func test_con_su_puesto_parado_lleva_madera_a_una_choza() -> void:
	var r := _what_she_does("choza")
	assert_gt(int(r.sin_cama), 0, "duerme sin cama (en la carpa)")
	assert_true(r.seen.has("acarrear"), "ayuda con la casa: %s" % str(r.seen.keys()))
	assert_gt(int(r.llego), 0, "la madera llegó a la choza")

func test_por_otra_obra_no_deja_su_puesto() -> void:
	var r := _what_she_does("deposito")
	assert_false(r.seen.has("acarrear") or r.seen.has("construir"), "un depósito es de los peones: %s" % str(r.seen.keys()))
	assert_eq(int(r.llego), 0)

## En invierno, el del puesto parado ayuda como peón, también con las obras que no son casas (decisión del usuario,
## 7-dic; en Manor Lords el jugador pasa a otra cosa a las familias de los campos parados).
func test_en_invierno_el_del_puesto_parado_ayuda_como_peon() -> void:
	var winter := GameClock.DAYS_PER_SEASON * 3 + 1   # el primer día del invierno
	var r := _what_she_does("deposito", Vector3(40, 5, 55), 9.0, false, winter)
	assert_true(r.seen.has("acarrear"), "en invierno lleva madera al depósito: %s" % str(r.seen.keys()))
	assert_gt(int(r.llego), 0)
	var farm := {"tipo": "granja", "estado": "lista"}
	assert_true(Decider.winter_helper(farm, 3), "la granja con la tierra helada, sí")
	assert_false(Decider.winter_helper(farm, 1), "en verano, no")
	assert_false(Decider.winter_helper({}, 3), "sin puesto ya es peón")
	for tipo in ["curandera", "puesto", "granero", "almacen", "corral"]:
		assert_false(Decider.winter_helper({"tipo": tipo, "estado": "lista"}, 3), "%s: los servicios se quedan" % tipo)

## Solo las casas cerca de su puesto (la auditoría del 7-dic: el tejero, con su horno a 133 m del campamento, iba a
## levantar la choza del campamento y volvía a la suya caminando toda la noche, sin comer ni dormir).
func test_una_casa_lejos_de_su_puesto_no_la_va_a_levantar() -> void:
	assert_lt(PeopleBalance.IDLE_HELP_M, 100.0)
	var r := _what_she_does("choza", Vector3(40, 5, 144))   # a 100 m de ella
	assert_gt(int(r.sin_cama), 0, "duerme sin cama (en la carpa)")
	assert_false(r.seen.has("acarrear") or r.seen.has("construir"), "a 100 m, no: %s" % str(r.seen.keys()))
	assert_eq(int(r.llego), 0)

## Un peón no sale a llevar material si no llega a la obra antes de la noche (la auditoría del 7-dic: salía a las 17 h con
## tablones para una casa lejos, descargaba a las 21 h y volvía caminando de noche; llegaba al amanecer sin comer ni dormir).
func test_el_peon_acarrea_a_cualquier_hora() -> void:
	var lejos := Vector3(40, 5, 144)   # de ella a la pila, a la obra y de vuelta a su carpa: unos 250 m, 8 h de camino
	var temprano := _what_she_does("choza", lejos, 9.0, true)
	assert_true(temprano.seen.has("acarrear"), "a las 9 h: sí (%s)" % str(temprano.seen.keys()))
	var tarde := _what_she_does("choza", lejos, 14.0, true)
	assert_true(tarde.seen.has("acarrear"), "a las 14 h también: ya no hay hora de acostarse (7-dic) (%s)" % str(tarde.seen.keys()))

## Una obra nueva despierta al que se fue a esperar al campamento (la auditoría del 7-dic: el boyero se quedaba una hora
## esperando con la choza nueva puesta, y los peones se llevaban a mano lo que iba a arrastrar el buey).
func test_una_obra_nueva_despierta_al_que_espera() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var pp := People.new()
	var peon := pp.add(_person(Vector3(30, 5, 30)))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(Vector3(30, 5, 30))
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	sim.tents = [Vector3(32, 5, 30)]
	add_child_autofree(sim)
	peon.plan = [Plan.wait(600.0, "espera en el campamento")]   # recién se fue a esperar: diez minutos de juego
	peon.step = 0
	sim.step(0.1)
	s.place("choza", Vector3(40, 5, 45))
	sim.jobs_dirty = true   # (en el juego lo pone sites.changed)
	var seen := {}
	for i in 50:
		sim.step(0.1)
		if not peon.why.is_empty(): seen[String(peon.why[0][0])] = true
	assert_true(seen.has("acarrear"), "deja de esperar y lleva madera: %s" % str(seen.keys()))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

