extends GutTest
## El paso 11a (docs/ALDEANOS.md): la leña. La leñera tala en su zona y parte el tronco en tres
## atados ahí mismo (paso 11, como el leñador de Manor Lords), hasta su meta; cada casa
## guarda hasta ocho y los quema según el frío de afuera; sin leña abriga como paredes solas; los
## que viven ahí van a buscar cuando les queda poca. Y nada se crea ni se pierde: lo partido, lo
## guardado y lo quemado cierran con lo que había.

var _day := 1
var _hour := 12.0

func before_each() -> void:
	_day = Clock.day
	_hour = Clock.hour

func after_each() -> void:
	Clock.day = _day
	Clock.hour = _hour

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## Una pila de cada cosa (comida y cosas, la leña incluida), llenas.
func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	return st

func _pile(st: Stocks, kind: String, owner: int = -1) -> int:
	for i in st.piles.size():
		if st.piles[i].tipo == kind and int(st.piles[i].get("obra", -1)) == owner: return i
	return -1

func _sim(pp: People, st: Stocks, s: Sites, camp: Vector3) -> PeopleSim:
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), camp)
	sim.stocks = st
	sim.sites = s
	add_child_autofree(sim)
	return sim

## Un día de invierno: hace frío de verdad.
func _winter() -> void:
	Clock.day = GameClock.DAYS_PER_SEASON * 3 + 3

# ── Lo puro ─────────────────────────────────────────────────────────────────

func test_quema_segun_el_frio_de_afuera() -> void:
	assert_eq(Climate.burn_rate(Climate.BURN_FROM), 0.0, "templado: el fuego no hace falta")
	assert_eq(Climate.burn_rate(25.0), 0.0)
	assert_true(Climate.burn_rate(-5.0) > Climate.burn_rate(5.0) and Climate.burn_rate(5.0) > 0.0, "más frío, más leña")
	assert_true(Climate.burn_rate(-60.0) <= Climate.BURN_MAX_DAY / 24.0 + 0.0001, "con tope (dos atados por día)")
	assert_almost_eq(Climate.burn_rate(-2.0) * 24.0, 17.0 / 12.0, 0.001, "un día de invierno: ~1,4 atados (la mitad, paso 11)")
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 10))
	s.store_firewood(hut, 8)
	assert_eq(Sites.firewood_days(s.get_site(hut), 20.0), INF, "templado: alcanza siempre")
	var cold_days := Sites.firewood_days(s.get_site(hut), -2.0)
	assert_true(cold_days > 1.0 and cold_days < 8.0, "ocho atados con helada: unos días (%.1f)" % cold_days)
	assert_true(Climate.felt(2.0, "casa", {}, [], false) > Climate.felt(2.0, "casa_fria", {}, [], false) + 8.0,
		"sin leña, la casa abriga mucho menos")
	assert_true(Climate.felt(2.0, "casa_fria", {}, [], false) > Climate.felt(2.0, "carpa", {}, [], false), "pero más que la carpa")

func test_la_casa_guarda_hasta_ocho_y_avisa_cuando_se_termina() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 10))
	var half := s.place("choza", Vector3(30, 0, 10))
	assert_eq(s.store_firewood(half, 2), 0, "a una casa a medio hacer no se le guarda")
	assert_eq(s.store_firewood(hut, 5), 5)
	assert_eq(s.store_firewood(hut, 5), 3, "entran tres más: el resto vuelve a la pila")
	assert_eq(Sites.firewood_of(s.get_site(hut)), PeopleBalance.HOME_FIREWOOD)
	watch_signals(s)
	s.burn(24.0 * 30.0, -10.0)   # un mes de helada
	assert_eq(Sites.firewood_of(s.get_site(hut)), 0.0)
	assert_signal_emitted_with_parameters(s, "out_of_firewood", [hut])
	assert_almost_eq(s.burned, PeopleBalance.HOME_FIREWOOD, 0.001, "lo quemado es lo que tenía")
	s.burn(24.0, -10.0)
	assert_signal_emit_count(s, "out_of_firewood", 1, "avisa una vez, no cada hora")
	# Se guarda y se lee
	s.store_firewood(hut, 3)
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"s": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.s)
	assert_almost_eq(Sites.firewood_of(back.get_site(hut)), 3.0, 0.001)
	assert_almost_eq(back.burned, PeopleBalance.HOME_FIREWOOD, 0.001)

func test_agarrar_varios_y_convertir() -> void:
	var st := _stocks(Vector3.ZERO)
	var wood := _pile(st, "leña")
	st.piles[wood].n = 10   # el campamento arranca sin leña: se la prepara con la leñera
	var full := int(st.piles[wood].n)
	assert_eq(st.take_n(wood, 1, 2), 2, "agarra dos atados")
	assert_eq(int(st.piles[wood].n), full - 2)
	st.piles[wood].n = 1
	assert_eq(st.take_n(wood, 2, 2), 1, "si queda uno, se lleva uno")
	assert_eq(st.take_n(wood, 3, 2), 0, "vacía: nada")
	st.converted("madera", 1, "leña", PeopleBalance.SPLIT_GIVES)
	assert_eq(int(st.used.get("madera", 0)), 1)
	assert_eq(int(st.produced.get("leña", 0)), PeopleBalance.SPLIT_GIVES)

func test_con_poca_leña_va_a_buscar_y_el_leñero_parte() -> void:
	assert_eq(Decider.firewood_score(PeopleBalance.HOME_FIREWOOD, -5.0), 0.0, "llena: nada")
	assert_eq(Decider.firewood_score(PeopleBalance.FIREWOOD_LOW + 1.0, -5.0), 0.0, "con más de la mitad, tampoco")
	assert_true(Decider.firewood_score(0.0, -5.0) > Decider.firewood_score(3.0, -5.0), "vacía, más ganas")
	assert_true(Decider.firewood_score(0.0, -5.0) > Decider.JOB_SCORE, "vacía y con frío le gana a su puesto")
	var camp := Vector3(0, 0, 0)
	var st := _stocks(camp)
	assert_eq(st.amount("leña"), 0, "el campamento arranca sin leña")
	st.piles[_pile(st, "leña")].n = 10
	st.piles[_pile(st, "madera")].n = 4
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(5, 0, 5))
	p.home = hut
	var ctx := {"hour": 10.0, "camp": camp, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": 2.0, "bed": "su choza"}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "abastecer")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "tomar", "ir", "guardar"])
	assert_eq(int(d.plan[1].n), PeopleBalance.FIREWOOD_CARRY, "de a dos atados")
	assert_string_contains(Plan.describe(d.plan[0]), "leña")
	# La leñera (paso 11): su puesto es talar en su zona, partir ahí mismo y llevar la leña a su pila
	var yard := _built(s, "lenera", Vector3(-20, 0, 0))
	for e in Sites.yard_piles(s.get_site(yard)): st.add_pile(e[0], e[1], e[2], yard)
	var h := _trees([Vector3(-28, 0, 4)])
	var q := _adult(pp, Vector3(-15, 0, 0))
	q.job = yard
	var dq := Decider.choose(q, {"hour": 10.0, "camp": camp, "from": q.position, "stocks": st, "sites": s, "day": Clock.day,
		"job": s.get_site(yard), "harvest": h})
	assert_eq(dq.why[0][0], "oficio")
	assert_eq(dq.plan.map(func(x): return x.k), ["ir", "trabajar", "partir", "ir", "dejar"])
	assert_eq(int(dq.reserve), -1, "no toma troncos de ninguna pila: quedan para las obras")
	# Sin árboles en su zona, espera en su puesto (aunque haya troncos en las pilas)
	var idle := Decider.choose(q, {"hour": 10.0, "camp": camp, "from": q.position, "stocks": st, "sites": s, "day": Clock.day,
		"job": s.get_site(yard), "harvest": _trees([Vector3(200, 0, 0)])})
	assert_eq(idle.why[0][0], "puesto")

## Árboles para las pruebas (un Harvest con pinos en esos lugares).
func _trees(at: Array) -> Harvest:
	var h := Harvest.new()
	h.build({"pine_large": at.map(func(v): return Transform3D(Basis(), v))})
	return h

## En el bucle (paso 11): el hachero tala un árbol de su zona, lo parte ahí mismo y lleva los tres
## atados a la pila de la leñera; los troncos de las pilas no se tocan; nada aparece de la nada.
func test_la_leñera_entera_en_el_bucle() -> void:
	var camp := Vector3(0, 0, 0)
	var st := _stocks(camp)
	var s := Sites.new()
	var yard := _built(s, "lenera", Vector3(-20, 0, 0))
	for e in Sites.yard_piles(s.get_site(yard)): st.add_pile(e[0], e[1], e[2], yard)
	s.set_cupo(yard, 1)
	st.piles[_pile(st, "madera")].n = 3
	var own := _pile(st, "leña", yard)
	assert_true(own >= 0, "la leñera tiene su pila de leña")
	var pp := People.new()
	var p := _adult(pp, Vector3(-15, 0, 3))
	var sim := _sim(pp, st, s, camp)
	sim.harvest = _trees([Vector3(-26, 0, 6)])
	Clock.hour = 9.0
	var fire0 := st.amount("leña")
	for f in 6000:
		sim.step(1.0 / 30.0)
		if int(st.piles[own].n) >= PeopleBalance.SPLIT_GIVES: break
	assert_eq(p.job, yard, "el reparto lo puso de hachero")
	assert_eq(int(st.piles[own].n), PeopleBalance.SPLIT_GIVES, "un árbol, tres atados en la pila de la leñera")
	assert_eq(int(sim.stats.get("split", 0)), 1)
	assert_eq(st.amount("madera"), 3, "los troncos de las pilas siguen ahí: son para las obras")
	assert_eq(int(st.produced.get("madera", 0)), int(st.used.get("madera", 0)), "el tronco talado se partió entero")
	assert_eq(st.amount("leña"), fire0 + int(st.produced.get("leña", 0)), "la leña salió del tronco")

## En el bucle: con frío y la choza sin leña, el que vive ahí va a buscar a la pila y la guarda.
func test_lleva_leña_a_su_casa_sin_perder_un_atado() -> void:
	_winter()
	var camp := Vector3(0, 0, 0)
	var st := _stocks(camp)
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(25, 0, 0))
	st.piles[_pile(st, "leña")].n = 10
	var pp := People.new()
	var p := _adult(pp, Vector3(4, 0, 4))
	p.home = hut
	var sim := _sim(pp, st, s, camp)
	Clock.hour = 11.0
	var fire0 := st.amount("leña")
	for f in 4800:
		sim.step(1.0 / 30.0)
		if int(sim.stats.get("stocked", 0)) >= PeopleBalance.FIREWOOD_CARRY: break
	assert_true(sim.air_c < 8.0, "es invierno (%.1f °C)" % sim.air_c)
	assert_eq(int(sim.stats.get("stocked", 0)), PeopleBalance.FIREWOOD_CARRY, "guardó dos atados")
	for f in 90: sim.step(1.0 / 30.0)   # un rato más: la choza ya quema lo suyo
	var hand := p.carry_n if p.carry == "leña" else 0
	assert_almost_eq(st.amount("leña") + hand + Sites.firewood_of(s.get_site(hut)) + s.burned, float(fire0), 0.001,
		"pila + mano + casa + quemado = lo que había")
	assert_true(s.burned > 0.0, "y con el frío ya empezó a quemar")

# ── El arte del 11a (docs/referencias/fase11/lena_11a.jpg) ──────────────────

## La pila de leña se ve en capas enteras que se suman (chica, a medias, llena), no aplastada.
func test_la_pila_de_leña_muestra_capas_enteras() -> void:
	assert_eq(CampView.layers_shown(0, 18, 7), 0, "vacía: solo los travesaños")
	assert_eq(CampView.layers_shown(1, 18, 7), 1, "con un atado ya se ve la primera capa")
	assert_eq(CampView.layers_shown(9, 18, 7), 4, "a medias, la mitad de las capas (para arriba)")
	assert_eq(CampView.layers_shown(18, 18, 7), 7, "llena, todas")
	assert_eq(CampView.layers_shown(40, 18, 7), 7, "más que llena, todas")
	var prev := 0
	for n in range(0, 19):
		var k := CampView.layers_shown(n, 18, 7)
		assert_true(k >= prev, "nunca baja al sumar (%d atados)" % n)
		prev = k

## Lo que dice el panel de la casa de su leña (panel 5 de la referencia).
func test_el_panel_de_la_casa_dice_su_leña() -> void:
	var cold := SiteCard.home_firewood(0.0, -2.0)
	assert_eq(cold.cantidad, "0 / 8")
	assert_eq(cold.alcanza, "sin leña")
	assert_false(cold.fuego)
	assert_true(cold.aviso, "sin leña y con frío: en rojo")
	assert_false(SiteCard.home_firewood(0.0, 18.0).aviso, "sin leña pero templado: no hace falta avisar")
	var full := SiteCard.home_firewood(8.0, -2.0)
	assert_eq(full.cantidad, "8 / 8")
	assert_string_contains(full.alcanza, "alcanza 5 días", "ocho atados con helada (a −2 °C se queman 1,4 por día: paso 11)")
	assert_true(full.fuego)
	assert_eq(SiteCard.home_firewood(0.3, -2.0).cantidad, "1 / 8", "un resto ya es fuego: se redondea para arriba")
	assert_eq(SiteCard.home_firewood(0.3, -2.0).alcanza, "alcanza menos de un día")
	assert_eq(SiteCard.home_firewood(5.0, 20.0).alcanza, "no hace falta: templado")
	assert_eq(SiteCard.home_firewood(2.0, 5.0).alcanza, "alcanza 2 días", "a 5 °C se queman 0,83 por día: dos atados, dos días y algo")

## La escarcha de la casa fría llega y se va de a poco, y solo con frío y sin leña.
func test_la_escarcha_de_la_casa_fria() -> void:
	assert_eq(SnowCover.cold_toward(0.0, true, -3.0, 8.0, 0.5), 0.5, "sin leña y con frío: sube")
	assert_eq(SnowCover.cold_toward(0.5, true, -3.0, 8.0, 0.5), 1.0)
	assert_eq(SnowCover.cold_toward(1.0, false, -3.0, 8.0, 0.5), 0.5, "con fuego: se va")
	assert_eq(SnowCover.cold_toward(1.0, true, 12.0, 8.0, 0.5), 0.5, "templado: no hay escarcha aunque no tenga leña")
	assert_eq(SnowCover.material(), SnowCover.material(), "un solo material para todo lo construido")

## Todo edificio con puestos tiene su fila en la ventana de oficios (la leñera había quedado
## afuera: los hacheros no se veían ni se podían subir con la P).
func test_la_ventana_de_oficios_tiene_a_los_hacheros() -> void:
	var listed: Array = ProfessionsWindow.ROWS.map(func(r): return r[0])
	for tipo in Sites.BUILDINGS:
		if int(Sites.BUILDINGS[tipo].get("puestos", 0)) > 0:
			assert_true(tipo in listed, "%s tiene su fila" % tipo)
	var s := Sites.new()
	var yard := _built(s, "lenera", Vector3(10, 0, 10))
	var pp := People.new()
	var p := _adult(pp, Vector3(12, 0, 10))
	p.job = yard
	var sm := ProfessionsWindow.summary(pp.all(), s, float(Clock.day))
	assert_eq(int(sm.oficios.lenera.trabajan), 1)
	assert_eq(int(sm.oficios.lenera.puestos), 2)
	assert_true(ProfessionsWindow.raise(s, "lenera"), "con la P se sube el cupo de la leñera")

## Lo partido se guarda con la partida (la conservación lo necesita al volver a cargar).
func test_lo_partido_se_guarda() -> void:
	var st := _stocks(Vector3.ZERO)
	st.converted("madera", 2, "leña", 6)
	var back := _stocks(Vector3.ZERO)
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"st": st.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.st)
	assert_eq(int(back.used.get("madera", 0)), 2)
	assert_eq(int(back.produced.get("leña", 0)), 6)

## Cómo se dice lo que lleva y lo que hay en una pila (con uno solo, en singular).
func test_cómo_se_dice_lo_que_lleva() -> void:
	assert_eq(VillagerCard.carry_words("leña", 1), "un atado de leña")
	assert_eq(VillagerCard.carry_words("leña", 2), "2 atados de leña")
	assert_eq(VillagerCard.carry_words("madera", 1), "un tronco")
	assert_eq(VillagerCard.carry_words("piedra", 1), "una piedra")
	assert_eq(VillagerCard.carry_words("galleta", 1), "una galleta", "la comida, contada (11c)")

# ── Lo que encontró el revisor (3-dic) ──────────────────────────────────────

## Con frío y la casa sin leña, calentarse adentro no sirve (abriga como paredes solas): primero
## va a buscar leña si hay en alguna pila. Antes elegía encerrarse en la casa fría, una y otra
## vez, hasta morir de frío con la pila llena.
func test_con_la_casa_fria_va_por_leña_antes_que_a_encerrarse() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp)
	st.piles[_pile(st, "leña")].n = 10
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(5, 0, 5))
	p.home = hut
	for w in [30.0, 15.0, 5.0]:
		Needs.set_value(p, Needs.WARMTH, w)
		var d := Decider.choose(p, {"hour": 9.0, "camp": camp, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
			"home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Vector3(2, 0, 2)})
		assert_eq(d.why[0][0], "abastecer", "con %d de calor y la casa fría, primero la leña" % int(w))
	# Con leña en casa, calentarse adentro sí sirve
	s.store_firewood(hut, 4)
	Needs.set_value(p, Needs.WARMTH, 15.0)
	var dw := Decider.choose(p, {"hour": 9.0, "camp": camp, "from": p.position, "stocks": st, "sites": s, "day": Clock.day,
		"home": s.get_site(hut), "air": -3.0, "bed": "su choza", "tent": Vector3(2, 0, 2)})
	assert_eq(dw.why[0][0], "abrigarse", "con fuego en casa, a calentarse")

## Templado, una casa vacía no le gana al puesto (la documentación decía "vacía y con frío").
func test_en_verano_la_casa_vacía_no_le_gana_al_puesto() -> void:
	assert_true(Decider.firewood_score(0.0, 20.0) < Decider.JOB_SCORE, "vacía pero templado: después del puesto")
	assert_true(Decider.firewood_score(0.0, -2.0) > Decider.JOB_SCORE, "vacía y con frío: antes")

## La leña que ya traen los vecinos cuenta: no salen todos a la vez a buscarla.
func test_la_leña_en_camino_cuenta() -> void:
	var camp := Vector3.ZERO
	var st := _stocks(camp)
	st.piles[_pile(st, "leña")].n = 10
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	s.store_firewood(hut, 3)
	s.store_food(hut, "galleta", PeopleBalance.HOME_FOOD)   # la despensa llena (10a): la prueba es de la leña
	var pp := People.new()
	var a := _adult(pp, Vector3(5, 0, 5))
	var b := _adult(pp, Vector3(6, 0, 5))
	a.home = hut
	b.home = hut
	var ctx := func(p: Person) -> Dictionary: return {"hour": 9.0, "camp": camp, "from": p.position, "stocks": st, "sites": s,
		"day": Clock.day, "home": s.get_site(hut), "air": -3.0, "bed": "su choza"}
	var da := Decider.choose(a, ctx.call(a))
	assert_eq(da.why[0][0], "abastecer")
	assert_eq(da.reserve_firewood, [hut, PeopleBalance.FIREWOOD_CARRY], "anota lo que va a traer")
	s.expect_firewood(hut, PeopleBalance.FIREWOOD_CARRY, a.id)
	assert_eq(s.firewood_coming(hut), 2)
	assert_false(Decider.choose(b, ctx.call(b)).why.any(func(x): return x[0] == "abastecer"), "con 3 en casa y 2 en camino, el otro no va")
	s.release(a.id)
	assert_eq(s.firewood_coming(hut), 0, "si se interrumpe, se borra")

## Una casa donde no vive nadie no quema leña (y no avisa).
func test_la_casa_sin_gente_no_quema() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(10, 0, 10))
	s.store_firewood(hut, 4)
	s.occupied = {}
	s.burn(24.0, -10.0)
	assert_eq(Sites.firewood_of(s.get_site(hut)), 4.0, "vacía: no la prende nadie")
	assert_false(s.lived(hut))
	s.occupied = {hut: true}
	s.burn(24.0, -10.0)
	assert_true(Sites.firewood_of(s.get_site(hut)) < 4.0, "con gente, quema")

## Lo que se devuelve va a la pila de su tipo más cerca de donde está (no a la primera).
func test_lo_que_sobra_vuelve_a_la_pila_más_cerca() -> void:
	var st := _stocks(Vector3.ZERO)
	var far := st.add_pile("leña", Transform3D(Basis(), Vector3(200, 0, 0)), Vector3(198, 0, 0))
	var camp_wood := _pile(st, "leña")
	st.put_back("leña", 2, Vector3(195, 0, 0))
	assert_eq(int(st.piles[far].n), 2, "a la pila de al lado")
	assert_eq(int(st.piles[camp_wood].n), 0, "no a la primera")

## La meta de la leñera (paso 11, como los límites de Farthest Frontier): la sugerida por las casas,
## la que fija el jugador, y que espera al llegar (contando la leña guardada en las casas).
func test_la_leñera_trabaja_hasta_su_meta() -> void:
	assert_eq(Sites.suggested_firewood(0), PeopleBalance.FIREWOOD_RESERVE, "sin casas, la reserva")
	assert_eq(Sites.suggested_firewood(2), 2 * PeopleBalance.FIREWOOD_WINTER_PER_HOME + PeopleBalance.FIREWOOD_RESERVE)
	assert_eq(Decider.firewood_wait(10.0, 19), "")
	assert_string_contains(Decider.firewood_wait(19.0, 19), "hay leña para el invierno (19 de 19)")
	var st := _stocks(Vector3.ZERO)
	var s := Sites.new()
	var yard := _built(s, "lenera", Vector3(-20, 0, 0))
	var hut := _built(s, "choza", Vector3(30, 0, 0))
	s.store_firewood(hut, 5)
	st.piles[_pile(st, "leña")].n = 4
	assert_eq(s.homes_count(), 1)
	assert_almost_eq(s.firewood_total(st), 9.0, 0.001, "la de las pilas y la de las casas")
	assert_eq(Sites.firewood_goal(s.get_site(yard), 1), Sites.suggested_firewood(1), "sin fijar, la sugerida")
	s.set_firewood_goal(yard, 40)
	assert_eq(Sites.firewood_goal(s.get_site(yard), 1), 40, "la que fija el jugador")
	s.set_firewood_goal(yard, -1)
	assert_eq(Sites.firewood_goal(s.get_site(yard), 1), Sites.suggested_firewood(1), "−1 vuelve a la sugerida")
	# Llegada la meta, el hachero espera en su puesto aunque haya árboles
	s.set_firewood_goal(yard, 8)
	var pp := People.new()
	var q := _adult(pp, Vector3(-15, 0, 0))
	q.job = yard
	var d := Decider.choose(q, {"hour": 10.0, "camp": Vector3.ZERO, "from": q.position, "stocks": st, "sites": s, "day": Clock.day,
		"job": s.get_site(yard), "harvest": _trees([Vector3(-26, 0, 6)])})
	assert_eq(d.why[0][0], "puesto")
	# La meta se guarda
	var back := Sites.new()
	back.load_state(s.save_state())
	assert_eq(int(back.get_site(yard).get("meta", -1)), 8)

## El campamento no tiene pila de leña (como antes del 11a: las partidas guardadas cargan igual).
func test_el_campamento_no_tiene_pila_de_leña() -> void:
	var kinds := PeopleBalance.camp_kinds(PeopleBalance.ITEMS)
	assert_false("leña" in kinds)
	assert_eq(kinds, ["madera", "piedra"], "las mismas y en el mismo orden que antes")
	assert_eq(PeopleBalance.camp_kinds(PeopleBalance.FOODS), ["galleta", "pescado", "queso", "manzanas", "bayas"], "las comidas de siempre (el pescado fresco va en su choza)")

## Una casa vacía no tiene fuego: el panel no dice cuánto le alcanza ni avisa.
func test_el_panel_de_una_casa_vacía() -> void:
	var w := SiteCard.home_firewood(5.0, -3.0, false)
	assert_eq(w.alcanza, "nadie vive acá")
	assert_false(w.fuego)
	assert_false(w.aviso)
	assert_false(SiteCard.home_firewood(0.0, -3.0, false).aviso, "vacía y sin leña: tampoco")

## Prepararse para el invierno (paso 11): para cuántos días de invierno alcanza (el barril de Manor
## Lords), el aviso del otoño y lo que dice el panel de la leñera de su meta.
func test_cuanto_alcanza_para_el_invierno_y_el_aviso_del_otoño() -> void:
	var per_day := Climate.burn_rate(float(Climate.SEASON_C[3])) * 24.0
	assert_almost_eq(Sites.winter_days(per_day * 7.0 * 2.0, 2), 7.0, 0.001, "lo justo para dos casas")
	assert_eq(Sites.winter_days(10.0, 0), INF, "sin casas no se quema")
	assert_eq(Sites.winter_firewood_warning(0.0, 2, 1), "", "en verano no se avisa")
	assert_eq(Sites.winter_firewood_warning(100.0, 2, 2), "", "con de sobra, tampoco")
	assert_eq(Sites.winter_firewood_warning(0.0, 0, 2), "", "sin casas, tampoco")
	assert_string_contains(Sites.winter_firewood_warning(0.0, 2, 2), "no hay leña guardada")
	assert_string_contains(Sites.winter_firewood_warning(per_day * 2.0 * 3.0, 2, 2), "alcanza para 3 días de los 7")
	assert_string_contains(Sites.winter_firewood_warning(per_day * 2.0 * 3.0, 2, 2), "leña", "el aviso lleva el ícono de la leña")
	# El consejo dice lo que de verdad frena a la leñera (el revisor)
	assert_string_contains(Sites.winter_firewood_warning(0.0, 2, 2, Sites.firewood_advice({}, 32, false)), "Poné una leñera")
	var le := {"tipo": "lenera", "estado": "obra", "cupo": 0}
	assert_string_contains(Sites.firewood_advice(le, 32, true), "no está terminada")
	le.estado = "lista"
	assert_string_contains(Sites.firewood_advice(le, 32, true), "no tiene hacheros")
	le.cupo = 2
	assert_string_contains(Sites.firewood_advice(le, 32, false), "no le quedan árboles")
	le.meta = 10
	assert_string_contains(Sites.firewood_advice(le, 32, true), "La meta de la leñera (10) es menos de lo que pide el invierno (32)")
	le.meta = 40
	assert_eq(Sites.firewood_advice(le, 32, true), Sites.ADVICE_OK, "anda bien: tala hasta su meta")
	assert_string_contains(SiteCard.firewood_goal_text(10.0, 32, 2, false), "Leña: 10 de 32 (sugerida: lo que piden las 2 casas")
	assert_string_contains(SiteCard.firewood_goal_text(40.0, 32, 2, true), "llegó a la meta (32, la fijaste vos)")

## Calentándose en su casa fría y sin leña, sale a buscarla apenas aparece en una pila (paso 11: la
## leñera tala lejos y la leña llega a media tarde; con el rato entero de 50 s no llegaban).
func test_deja_de_calentarse_en_la_casa_fria_si_aparece_leña() -> void:
	_winter()
	var camp := Vector3.ZERO
	var st := _stocks(camp)
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(20, 0, 2))
	p.home = hut
	var sim := _sim(pp, st, s, camp)
	sim.air_c = -3.0
	Clock.hour = 11.0
	p.plan = [Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en su choza")]
	p.step = 0
	Needs.set_value(p, Needs.WARMTH, 10.0)
	for f in 150: sim.step(1.0 / 30.0)   # 5 s sin leña en ninguna pila: sigue adentro
	assert_eq(String(p.current_step().get("k", "")), "abrigarse", "sin leña en ninguna pila, se queda")
	st.piles[_pile(st, "leña")].n = 6
	sim.step(1.0 / 30.0)
	sim.step(1.0 / 30.0)
	var kinds: Array = p.plan.map(func(x): return String(x.k))
	assert_true("tomar" in kinds and "guardar" in kinds, "apareció leña: sale a buscarla y la guarda en su casa: %s" % str(kinds))

## El niño (y todos de noche) no sale a buscar leña: se queda calentándose el rato entero en vez de
## salir y volver a entrar cada 3 s (el revisor).
func test_el_niño_se_queda_calentándose_aunque_haya_leña_afuera() -> void:
	_winter()
	var camp := Vector3.ZERO
	var st := _stocks(camp)
	var s := Sites.new()
	var hut := _built(s, "choza", Vector3(20, 0, 0))
	var pp := People.new()
	var kid := _adult(pp, Vector3(20, 0, 2))
	kid.born = Person.born_for(7.0, Clock.day)
	kid.home = hut
	var night := _adult(pp, Vector3(20, 0, 3))
	night.home = hut
	var sim := _sim(pp, st, s, camp)
	sim.air_c = -3.0
	st.piles[_pile(st, "leña")].n = 6
	for who in [kid, night]:
		who.plan = [Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en su choza")]
		who.step = 0
		Needs.set_value(who, Needs.WARMTH, 10.0)
	Clock.hour = 11.0
	night.plan = []   # el adulto, solo de noche
	for f in 150: sim.step(1.0 / 30.0)
	assert_eq(String(kid.current_step().get("k", "")), "abrigarse", "el niño de 7 años no sale a buscar leña: sigue adentro")
	kid.plan = []
	night.plan = [Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en su choza")]
	night.step = 0
	Needs.set_value(night, Needs.WARMTH, 10.0)
	Clock.hour = 22.0
	for f in 150: sim.step(1.0 / 30.0)
	assert_eq(String(night.current_step().get("k", "")), "abrigarse", "de noche tampoco sale el adulto")

## Las casas que cuentan para la leña del invierno (paso 11): las que tienen gente y, mientras haya
## quien duerma sin casa, las que se levantan para ellos; una de más no (el revisor y el año emulado).
func test_las_casas_que_cuentan_para_el_invierno() -> void:
	var s := Sites.new()
	var lived_hut := _built(s, "choza", Vector3(10, 0, 0))
	var empty_hut := _built(s, "choza", Vector3(20, 0, 0))
	var in_works := s.place("choza", Vector3(30, 0, 0))
	s.occupied = {lived_hut: true}
	s.homeless = 0
	assert_eq(s.homes_count(), 1, "todos tienen casa: la vacía y la obra no queman")
	s.homeless = 3
	assert_eq(s.homes_count(), 2, "3 sin casa caben en la vacía (4 camas): la obra no hace falta")
	s.homeless = 6
	assert_eq(s.homes_count(), 3, "6 sin casa: la vacía y la que se levanta")
	s.occupied = {}
	s.homeless = 8
	assert_eq(s.homes_count(), 2, "las dos chozas en obra del año emulado ya piden leña (no la reserva sola)")
	assert_eq(Sites.firewood_goal(s.get_site(_built(s, "lenera", Vector3(0, 0, 40))), s.homes_count()), Sites.suggested_firewood(2))
	assert_true(empty_hut > 0 and in_works > 0)

## La zona agotada (paso 11): un árbol talado no vuelve; avisa con su texto y su ícono.
func test_el_aviso_de_la_zona_agotada() -> void:
	var h := _trees([Vector3(5, 0, 0)])
	assert_false(h.exhausted(Vector3.ZERO, 24.0, "arbol"), "queda un árbol")
	assert_true(h.exhausted(Vector3(100, 0, 0), 24.0, "arbol"), "lejos no hay nada")
	h.gone[0] = true
	assert_true(h.exhausted(Vector3.ZERO, 24.0, "arbol"), "talado: se agotó")
	var w := Sites.zone_empty_warning("lenador")
	assert_eq(w, "La cabaña del leñador no tiene más árboles en su zona: llevá la zona a otro lado (Mover zona).")
	assert_eq(Notices.icon_for(w, "warning").get_file(), "icon_axe_resource.png")
	assert_eq(Notices.icon_for(Sites.zone_empty_warning("recolectora"), "warning").get_file(), "icon_basket_resource.png")
	assert_eq(Notices.icon_for(Sites.zone_empty_warning("pescador"), "warning").get_file(), "icon_fish_resource.png")
	assert_eq(Sites.zone_empty_warning("granja"), "", "la granja no trabaja en una zona")
