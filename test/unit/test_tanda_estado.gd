extends GutTest
## El cartel de estado sobre cada edificio (SiteStatus) y cuánto produjo cada puesto (SiteOutput), 10-dic.

## Un edificio terminado, con sus pilas.
func _done(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _own(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id and String(st.piles[i].tipo) == kind: return i
	return -1

## Uno solo a la vez, por prioridad: lleno, no llegan, sin gente, sin insumo, parado.
func test_el_estado_va_por_prioridad() -> void:
	var f := {"lista": true, "lleno": true, "no_llegan": true, "puestos": 2, "gente": 0, "sin_insumo": true, "parado": true}
	assert_eq(SiteStatus.pick(f), SiteStatus.FULL, "todo junto: lleno")
	f.lleno = false
	assert_eq(SiteStatus.pick(f), SiteStatus.BLOCKED, "sin lleno: no llegan")
	f.no_llegan = false
	assert_eq(SiteStatus.pick(f), SiteStatus.NO_WORKERS, "sin eso: sin gente")
	f.gente = 1
	assert_eq(SiteStatus.pick(f), SiteStatus.NO_INPUT, "con gente: sin insumo")
	f.sin_insumo = false
	assert_eq(SiteStatus.pick(f), SiteStatus.STOPPED, "con insumo: parado por su meta")
	f.parado = false
	assert_eq(SiteStatus.pick(f), "", "nada: sin cartel")
	assert_eq(SiteStatus.pick({"lista": true, "puestos": 0, "gente": 0}), "", "una casa (sin puestos) no está 'sin gente'")
	assert_eq(SiteStatus.pick({"lista": false, "no_llegan": true}), SiteStatus.BLOCKED, "una obra a la que no llegan, sí")
	assert_eq(SiteStatus.pick({"lista": false, "puestos": 2, "gente": 0}), "", "una obra sin terminar no está 'sin gente'")
	assert_eq(SiteStatus.pick({"lista": true, "demuele": true, "lleno": true}), "", "la que se demuele lleva su propio medallón")
	assert_eq(SiteStatus.ORDER, [SiteStatus.FULL, SiteStatus.BLOCKED, SiteStatus.NO_WORKERS, SiteStatus.NO_INPUT, SiteStatus.STOPPED])
	for st in SiteStatus.ORDER:
		assert_true(SiteStatus.KIND.has(st) and SiteStatus.ICON.has(st) and SiteStatus.TEXT.has(st), "%s: número, ícono y texto" % st)
		assert_true(ResourceLoader.exists(String(SiteStatus.ICON[st])), "el ícono de %s existe" % st)

## Los hechos salen del juego: la pila llena, el puesto vacío, el que no llegan, el taller sin grano, la meta.
func test_los_hechos_de_cada_edificio() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var fish := _done(s, st, "pescador", Vector3(0, 0, 0))
	var nobody: Array = []
	var one: Array = [{"job": fish}]
	assert_eq(SiteStatus.all(s, st, nobody, 0.0).get(fish, ""), SiteStatus.NO_WORKERS, "la choza sin pescador")
	assert_false(SiteStatus.all(s, st, one, 0.0).has(fish), "con su pescador y la pila con lugar, nada")
	st.deposit_at(_own(st, fish, "pescado_fresco"), "pescado_fresco", Crafts.FULL)
	assert_eq(SiteStatus.all(s, st, one, 0.0).get(fish, ""), SiteStatus.FULL, "la pila llena (Decider.full_output)")
	assert_eq(SiteStatus.all(s, st, nobody, 0.0).get(fish, ""), SiteStatus.FULL, "lleno le gana a sin gente")
	var mill := _done(s, st, "molino", Vector3(40, 0, 0))
	var miller: Array = [{"job": mill}]
	assert_eq(SiteStatus.all(s, st, miller, 0.0).get(mill, ""), SiteStatus.NO_INPUT, "el molino sin grano en ninguna pila")
	var far_x := 40.0 + Storage.HAUL_MAX_M + 30.0
	var far := st.add_pile("grano", Transform3D(Basis(), Vector3(far_x, 0, 0)), Vector3(far_x, 0, 0))
	st.deposit_at(far, "grano", 10)
	assert_eq(SiteStatus.all(s, st, miller, 0.0).get(mill, ""), SiteStatus.NO_INPUT, "el grano que queda tan lejos que no lo buscan, también")
	var grain := st.add_pile("grano", Transform3D(Basis(), Vector3(44, 0, 0)), Vector3(44, 0, 0))
	st.deposit_at(grain, "grano", 10)
	assert_false(SiteStatus.all(s, st, miller, 0.0).has(mill), "con grano, trabaja")
	s.get_site(mill)["parado"] = true
	assert_eq(SiteStatus.all(s, st, miller, 0.0).get(mill, ""), SiteStatus.STOPPED, "parado por su meta (Sites.stopped)")
	s.mark_unreachable(mill, 50.0)
	assert_eq(SiteStatus.all(s, st, miller, 10.0).get(mill, ""), SiteStatus.BLOCKED, "no llegan, hasta la hora 50 (Sites.blocked)")
	assert_eq(SiteStatus.all(s, st, miller, 60.0).get(mill, ""), SiteStatus.STOPPED, "pasado el plazo, vuelve a probarse")
	var gran := _done(s, st, "granero", Vector3(80, 0, 0))
	var keepers: Array = [{"job": gran}]
	assert_false(SiteStatus.all(s, st, keepers, 0.0).has(gran), "el granero con lugar")
	var left := Storage.cap_of(s.get_site(gran))
	for i in st.piles.size():
		if left <= 0: break
		if int(st.piles[i].get("obra", -1)) == gran:
			st.deposit_at(i, String(st.piles[i].tipo), mini(left, 20))
			left -= mini(left, 20)
	assert_eq(SiteStatus.all(s, st, keepers, 0.0).get(gran, ""), SiteStatus.FULL, "el granero lleno (Storage)")
	var home := _done(s, st, "choza", Vector3(120, 0, 0))
	assert_false(SiteStatus.all(s, st, nobody, 0.0).has(home), "una casa no lleva cartel")

## Cuenta lo que llega a la pila de un puesto que lo hace; lo que se acarrea al granero o vuelve de una obra, no.
func test_la_produccion_cuenta_lo_que_deja_en_su_pila() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var out := SiteOutput.new()
	var day := [3]
	st.on_stored = func(pile: int, kind: String, n: int) -> void: out.stored(st.piles[pile], s, kind, n, int(day[0]))
	var fish := _done(s, st, "pescador", Vector3(0, 0, 0))
	var gran := _done(s, st, "granero", Vector3(60, 0, 0))
	var pf := _own(st, fish, "pescado_fresco")
	st.deposit_at(pf, "pescado_fresco", 3)
	st.deposit_at(pf, "pescado_fresco", 3)
	assert_eq(int(out.of(fish, 3).ahora.get("pescado_fresco", 0)), 6, "dos pescas de 3")
	st.deposit_at(_own(st, gran, "pescado_fresco"), "pescado_fresco", 6)
	assert_false(out.by_site.has(gran), "lo que el despensero lleva al granero no es producción")
	st.deposit_or_loose("pescado_fresco", 4, Vector3(0, 0, 0))
	assert_eq(int(out.of(fish, 3).ahora.get("pescado_fresco", 0)), 6, "lo que vuelve (deposit_or_loose) no cuenta")
	st.deposit_at(pf, "pescado_fresco", 5, false)
	assert_eq(int(out.of(fish, 3).ahora.get("pescado_fresco", 0)), 6, "lo que mueve la demolición (counts falso) no cuenta")
	assert_eq(SiteOutput.line(out.of(fish, 3)), "Esta estación: 6 pescados frescos · La anterior: nada")
	var next := GameClock.DAYS_PER_SEASON + 1   # la estación siguiente
	assert_eq(out.of(fish, next).ahora, {}, "al cambiar de estación, la de ahora arranca en nada (aunque no haya pescado)")
	assert_eq(int(out.of(fish, next).antes.get("pescado_fresco", 0)), 6, "y lo de antes pasa a la anterior")
	day[0] = next
	st.deposit_at(pf, "pescado_fresco", 2)
	assert_eq(SiteOutput.line(out.of(fish, next)), "Esta estación: 2 pescados frescos · La anterior: 6 pescados frescos")
	assert_eq(out.of(fish, next + GameClock.DAYS_PER_SEASON * 2).antes, {}, "dos estaciones después, la anterior no hizo nada")
	assert_eq(SiteOutput.makes("granero"), [], "el granero guarda, no hace")
	assert_eq(SiteOutput.makes("molino"), ["harina"])
	assert_eq(SiteOutput.makes("cazador"), ["carne", "piel"], "los arcos y las flechas se los traen: no los hace")
	var hunt := _done(s, st, "cazador", Vector3(120, 0, 0))
	st.gear_stash = {"arco": 2, "flechas": 20}
	assert_true(st.deliver_gear(hunt), "los del naufragio llegan a su pila")
	assert_false(out.by_site.has(hunt), "y no cuentan como lo que hizo el cazador")
	out.forget(fish)
	assert_false(out.by_site.has(fish), "la obra sacada se olvida")

## Se guarda y se carga por JSON (las claves enteras vuelven como texto y los números como decimales).
func test_la_produccion_se_guarda() -> void:
	var out := SiteOutput.new()
	out.add(7, "pescado_fresco", 34, 2)
	out.add(7, "pescado_fresco", 51, 2 + GameClock.DAYS_PER_SEASON)
	out.add(9, "harina", 4, 2 + GameClock.DAYS_PER_SEASON)
	var back := SiteOutput.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": out.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	var d := 3 + GameClock.DAYS_PER_SEASON
	assert_eq(back.of(7, d), out.of(7, d), "el pescador, igual")
	assert_eq(back.of(9, d), out.of(9, d), "el molino, igual")
	assert_eq(SiteOutput.line(back.of(7, d)), "Esta estación: 51 pescados frescos · La anterior: 34 pescados frescos")
	assert_eq(int(back.of(7, d).ahora.pescado_fresco), 51)
	assert_true(back.of(7, d).ahora.pescado_fresco is int, "entero, no decimal")
	back.load_state({"obras": "basura"})
	assert_true(back.by_site.is_empty(), "una sección rota no rompe nada")

## El revisor (10-dic): el depósito no tiene tope ni hace falta gente (lo cosechado le llega solo): ni "lleno" ni "sin
## gente". Y "sin insumo" mira la receta elegida: el ahumadero de pescado, sin pescado y con carne, espera.
func test_el_deposito_y_la_receta_elegida() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var dep := _done(s, st, "deposito", Vector3(0, 0, 0))
	assert_eq(SiteStatus.pick(SiteStatus.facts_of(s.get_site(dep), st, s, 0, 10.0)), "", "vacío y sin acopiadores: nada (antes, \"lleno\" por 0 >= 0)")
	var smoke := _done(s, st, "ahumadero", Vector3(40, 0, 0))
	var meat := st.add_pile("carne", Transform3D(Basis(), Vector3(44, 0, 0)), Vector3(44, 0, 1))
	st.deposit_at(meat, "carne", 8)
	var wood := st.add_pile("leña", Transform3D(Basis(), Vector3(44, 0, 4)), Vector3(44, 0, 5))
	st.deposit_at(wood, "leña", 6)   # el fogón
	assert_false(SiteStatus.missing_input(s.get_site(smoke), st, s), "en automático, con carne ahúma carne")
	s.get_site(smoke)["receta"] = "pescado_ahumado"
	assert_true(SiteStatus.missing_input(s.get_site(smoke), st, s), "con el pescado elegido y sin pescado fresco, le falta el insumo")

## El revisor (10-dic): el cartel en palabras (el almacén lleno no espera que se lo lleven) y la granja cuenta el grano y no también la gavilla de la que sale.
func test_las_palabras_el_cupo_y_la_gavilla() -> void:
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var fish := _done(s, st, "pescador", Vector3(0, 0, 0))
	var gran := _done(s, st, "granero", Vector3(60, 0, 0))
	assert_eq(SiteStatus.words(SiteStatus.FULL, s.get_site(fish)), SiteStatus.TEXT[SiteStatus.FULL])
	assert_string_contains(SiteStatus.words(SiteStatus.FULL, s.get_site(gran)), "mejoralo", "el granero lleno: nadie se lo lleva")
	assert_eq(SiteStatus.words("", s.get_site(fish)), "")
	s.get_site(fish)["auto"] = false
	s.get_site(fish).cupo = 0
	assert_eq(SiteStatus.pick(SiteStatus.facts_of(s.get_site(fish), st, s, 0, 10.0)), SiteStatus.NO_WORKERS, "con el cupo en 0 también: como Manor Lords y Farthest Frontier, todo puesto vacío lo muestra (10-dic)")
	assert_false(SiteOutput.makes("granja").has("gavilla"), "la gavilla se vuelve grano: se cuenta una vez")

## El revisor (10-dic): lo que deja en la pila del leñador el que trabaja ahí es producción; lo que deja un peón que
## cosechó lo marcado con H y la tenía más cerca, no.
func test_solo_cuenta_lo_que_deja_su_gente() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 3
	Clock.hour = 10.0
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var st := Stocks.new()
	st.setup([])
	var hut := _done(s, st, "lenador", Vector3(30, 5, 30))
	s.get_site(hut)["auto"] = false   # un leñador, el que está (el reparto conserva al que ya trabaja ahí)
	s.get_site(hut).cupo = 1
	var out := SiteOutput.new()
	st.on_stored = func(pile: int, kind: String, n: int) -> void: out.stored(st.piles[pile], s, kind, n, Clock.day)
	var wood := _own(st, hut, "madera")
	var pp := People.new()
	var mk := func(job: int) -> Person:
		var p := Person.new()
		p.born = Person.born_for(30.0, 10.0)
		p.position = Vector3(33, 5, 30)
		p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
		p = pp.add(p)
		p.job = job
		p.carry = "madera"
		p.carry_n = 2
		p.plan = [Plan.drop(Vector3(33, 5, 30), "deja la madera", wood)]
		return p
	var cutter: Person = mk.call(hut)
	var helper: Person = mk.call(-1)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = st
	add_child_autofree(sim)
	for i in 200:
		sim.step(0.1)
		if cutter.carry == "" and helper.carry == "": break
	assert_eq(cutter.carry, "", "el leñador dejó")
	assert_eq(helper.carry, "", "el peón dejó")
	assert_eq(int(st.piles[wood].n), 4, "las dos cargas están en la pila")
	assert_eq(int(out.of(hut, 3).ahora.get("madera", 0)), 2, "y cuenta solo la del leñador (job %d / %d, hut %d, obra %s)" % [cutter.job, helper.job, hut, str(st.piles[wood].get("obra"))])
	Clock.day = keep[0]
	Clock.hour = keep[1]
