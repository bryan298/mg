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
func _what_she_does(tipo: String) -> Dictionary:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var job_id := s.place("recolectora", Vector3(40, 5, 40))
	var job := s.get_site(job_id)
	job.estado = "lista"
	job.auto = false
	job.cupo = 1
	job["parado"] = true   # llegó a su meta: espera en su puesto
	var obra := s.place(tipo, Vector3(40, 5, 55))
	var pp := People.new()
	var she := pp.add(_person(Vector3(40, 5, 44)))
	she.job = job_id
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
