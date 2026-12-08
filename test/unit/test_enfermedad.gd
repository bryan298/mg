extends GutTest
## La enfermedad (paso 12f; docs/ALDEANOS.md 5.21; docs/referencias/fase12/salud_4_curandero.jpg, panel SICK):
## la disentería por tomar agua del lago (directo o la que se trajo a la casa) y el resfrío por pasar horas
## con frío; el enfermo no trabaja, hace cama y se levanta a comer y tomar; la curandera lo atiende y se le
## pasa antes; la carta dice qué tiene, por qué y cuánto le falta; todo se guarda.

func test_las_reglas() -> void:
	var r := Sickness.roll(1234, 5, "trago", 600)
	assert_true(r >= 0.0 and r < 1.0)
	assert_eq(Sickness.roll(1234, 5, "trago", 600), r, "el mismo momento, la misma tirada")
	assert_ne(Sickness.roll(1234, 5, "trago", 601), r, "otro momento, otra")
	assert_true(Sickness.catches_from_drink(true, 0.0))
	assert_false(Sickness.catches_from_drink(false, 0.0), "del pozo, nunca")
	assert_false(Sickness.catches_from_drink(true, Sickness.DYSENTERY_P), "con la tirada arriba de la chance, no")
	assert_almost_eq(Sickness.exposure(0.0, 2.0, true), 2.0, 0.001, "junta las horas con frío")
	assert_almost_eq(Sickness.exposure(2.0, 2.0, false), 2.0 - 2.0 * Sickness.COLD_DECAY, 0.001, "al calor las suelta")
	assert_almost_eq(Sickness.exposure(Sickness.COLD_CAP_H, 3.0, true), Sickness.COLD_CAP_H, 0.001, "hasta un tope")
	assert_false(Sickness.catches_cold(Sickness.COLD_CATCH_H - 0.1, 1.0, true, 0.0), "con pocas horas de frío, no")
	assert_false(Sickness.catches_cold(Sickness.COLD_CAP_H, 1.0, false, 0.0), "si ya está al calor, no")
	assert_false(Sickness.catches_cold(Sickness.COLD_CAP_H, 1.0, true, 0.0, 2), "los días del naufragio, no")
	assert_true(Sickness.catches_cold(Sickness.COLD_CATCH_H, 1.0, true, Sickness.COLD_P_PER_H - 0.01))
	assert_false(Sickness.catches_cold(Sickness.COLD_CATCH_H, 1.0, true, Sickness.COLD_P_PER_H + 0.01))
	assert_true(Sickness.exposed(true, "afuera"), "afuera, el frío cuenta")
	assert_true(Sickness.exposed(true, "carpa"), "en la carpa, también")
	assert_true(Sickness.exposed(true, "casa_fria"), "en la casa sin leña, también")
	assert_false(Sickness.exposed(true, "casa"), "en la casa con fuego, no (7-dic, como Farthest Frontier)")
	assert_false(Sickness.exposed(false, "afuera"), "sin frío, nada")
	assert_almost_eq(Sickness.exposure(Sickness.COLD_CAP_H, 1.0, false, Sickness.decay_at("casa")), Sickness.COLD_CAP_H - Sickness.COLD_DECAY_HEARTH, 0.001, "al lado del fuego se le va rápido")
	assert_eq(Sickness.decay_at("carpa"), Sickness.COLD_DECAY, "en la carpa, despacio")
	assert_lt(Sickness.COLD_CAP_H / Sickness.COLD_DECAY_HEARTH, PeopleBalance.WARM_UP_MAX_S / GameClock.SECONDS_PER_DAY_HOUR, "todo el frío juntado se va en menos que el rato de calentarse")
	assert_almost_eq(Sickness.treated(12.0, 10.0, true), 11.0, 0.001, "con hierbas, la mitad de lo que le quedaba")
	assert_almost_eq(Sickness.treated(12.0, 10.0, false), 11.5, 0.001, "sin hierbas, tres cuartos")
	assert_eq(Sickness.words(Sickness.DYSENTERY, "tomó agua del lago", 12.0, 10.0), "con disentería (tomó agua del lago): le faltan 2 días")
	assert_eq(Sickness.words(Sickness.COLD, "", 10.3, 10.0), "con resfrío (pasó frío): se le pasa hoy")
	assert_eq(Sickness.words(Sickness.COLD, "", 9.0, 10.0), "", "ya se le pasó")
	assert_eq(Sickness.alert("Bran", Sickness.DYSENTERY, "tomó agua del lago"), "Bran se enfermó de disentería: tomó agua del lago. Un pozo cerca de las casas lo evita.")
	assert_eq(Notices.icon_for(Sickness.alert("Bran", Sickness.DYSENTERY, "tomó agua del lago"), "warning").get_file(), "icon_water_resource.png", "el aviso de la disentería, con el agua")
	assert_eq(Notices.icon_for(Sickness.alert("Bran", Sickness.COLD, "pasó frío en la carpa"), "warning").get_file(), "icon_cold_resource.png", "el del resfrío, con el frío (no la leña)")
	var p := Person.new()
	p.sick = Sickness.COLD
	p.sick_until = 13.5
	p.sick_cause = "pasó frío en la carpa"
	p.cold_h = 2.5
	p.water_lake = true
	var b := Person.new()
	b.load_state(JSON.parse_string(JSON.stringify(p.save_state())))
	assert_eq([b.sick, b.sick_until, b.sick_cause, b.cold_h, b.water_lake], [Sickness.COLD, 13.5, "pasó frío en la carpa", 2.5, true], "se guarda")
	var plan := Plan.sanitize(JSON.parse_string(JSON.stringify([Plan.drink(Vector3.ZERO, "toma", -1, true), Plan.fill(Vector3.ZERO, "llena", true), Plan.drink(Vector3.ZERO, "toma")])))
	assert_eq(plan.map(func(st): return st.get("lago", false)), [true, true, false], "el plan recuerda que el agua es del lago")

func test_el_agua_de_la_casa_recuerda_de_donde_vino() -> void:
	var s := Sites.new()
	var h := s.get_site(s.place("choza", Vector3(10, 0, 10)))
	h.estado = "lista"
	s.store_water(int(h.id), 3, true)
	s.store_water(int(h.id), 2)
	assert_eq(Sites.lake_water_of(h), 3)
	var r := Sites.new()
	r.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Sites.lake_water_of(r.get_site(int(h.id))), 3, "se guarda")
	var got: Array = []
	for i in 6: got.append(s.take_water_from(int(h.id), 1))
	assert_eq(got, [1, 1, 1, 0, 0, -1], "mientras quede del lago, el trago es de esa; después la del pozo; después nada")

func _person(at: Vector3, years := 30.0) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(-12.0, 0.0, -10.0 + k * 1.5)
		piles.append({"tipo": kind, "uso": c + Vector3(1.0, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	return st

func _sim(pp: People, lake: bool) -> PeopleSim:
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = Sites.new()
	sim.stocks = _stocks(Vector3(30, 5, 30))
	var w := {"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del lago" if lake else "del pozo"}
	if lake: w["lago"] = true
	sim.water = [w]
	sim.tents = [Vector3(40, 5, 40)]
	add_child_autofree(sim)
	return sim

## Trescientos tragos (los que no corta otra decisión), cada uno en otro minuto: del lago se enferman
## algunos (3 %: unos 5 a 9); del pozo, nadie.
func _drinks(lake: bool) -> int:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	var pp := People.new()
	var a := pp.add(_person(Vector3(36, 5, 36)))
	var sim := _sim(pp, lake)
	var caught := 0
	for i in 300:
		Clock.hour = 6.0 + i * 0.03
		a.sick = ""
		a.plan = [Plan.drink(Vector3(37, 5, 36), "toma agua", -1, lake)]
		a.step = 0
		a.step_t = 0.0
		for k in 120:   # el trago entero: subir el balde y tomar (7,8 s)
			sim.step(0.1)
			if a.step > 0 or a.current_step().get("k") != "beber": break
		if a.sick == Sickness.DYSENTERY: caught += 1
	assert_gt(int(sim.stats.get("tragos_lago" if lake else "tragos_pozo", 0)), 150, "tomó la mayoría (alguno lo corta otra decisión)")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
	return caught

func test_la_disenteria_sale_del_agua_del_lago() -> void:
	var from_lake := _drinks(true)
	assert_between(from_lake, 3, 20, "del lago, algunos de 300 (%d)" % from_lake)
	assert_eq(_drinks(false), 0, "del pozo, ninguno")

func test_el_resfrio_sale_de_pasar_frio() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	var pp := People.new()
	var a := pp.add(_person(Vector3(30, 5, 30)))
	var sim := _sim(pp, false)
	a.plan = [Plan.wait(9999.0, "espera")]
	# Veinte al frío, con los pasos del juego (cada NEED_STEP: unas 0,025 horas de día), hasta dos días: con
	# el 15 % por hora pasadas tres se resfrían casi todos, y ninguno antes de juntar las tres horas (el
	# revisor: con una tirada por hora y la chance de cada paso quedaba en 0,4 % por hora y casi nadie)
	var cold_ones: Array = [a]
	for k in 19: cold_ones.append(pp.add(_person(Vector3(31 + k, 5, 30))))
	var first := INF
	var step_h := 0.025
	for i in int(48.0 / step_h):
		var h := 8.0 + i * step_h
		Clock.day = 10 + int(h / 24.0)
		Clock.hour = fmod(h, 24.0)
		for q in cold_ones:
			if q.sick != "": continue
			q.needs.calor = 10.0
			sim._sickness_tick(q, step_h, false)
			if q.sick != "": first = minf(first, i * step_h)
	var n_sick := cold_ones.filter(func(q): return q.sick == Sickness.COLD).size()
	assert_gte(n_sick, 15, "se resfrían casi todos (%d de 20)" % n_sick)
	assert_gte(first, Sickness.COLD_CATCH_H - 0.01, "ninguno antes de juntar las horas de frío (el primero a las %.1f)" % first)
	assert_eq(a.sick_cause, "pasó frío afuera, sin abrigo")
	Clock.day = 10
	# Con abrigo y al calor no junta: otro, las mismas horas pero abrigado adentro
	var b := pp.add(_person(Vector3(31, 5, 30)))
	for i in 48:
		Clock.hour = fmod(8.0 + i, 24.0)
		sim._sickness_tick(b, 1.0, false)
	assert_eq(b.sick, "", "al calor no se resfría")
	assert_almost_eq(b.cold_h, 0.0, 0.001)
	# Se le pasa, y las horas de frío arrancan de cero (si no, al seguir al frío recaía en el mismo paso)
	a.cold_h = Sickness.COLD_CAP_H
	Clock.day = int(ceil(a.sick_until)) + 1
	a.needs.calor = 100.0
	sim._sickness_tick(a, 0.1, true)
	assert_eq(a.sick, "", "se le pasó")
	assert_almost_eq(a.cold_h, 0.0, 0.001, "repuesto, sin las horas de frío de antes")
	assert_eq(int(sim.stats.get("sanados", 0)), 1)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Adentro de su casa con fuego no se resfría (7-dic; docs/investigacion/invierno.md): entra con el frío juntado
## afuera y se le va calentándose. Antes la mitad de los resfríos del invierno eran así (la emulación de 84 días,
## semilla 77: 61 de 116). En la casa sin leña sí se resfría, y el aviso lo dice.
func test_en_la_casa_con_fuego_no_se_resfria() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	var pp := People.new()
	var sim := _sim(pp, false)
	var hut := sim.sites.place("choza", Vector3(20, 5, 0))
	sim.sites.get_site(hut).estado = "lista"
	assert_gt(sim.sites.store_firewood(hut, 6), 0, "la choza guarda leña")
	var door := Sites.door_of(sim.sites.get_site(hut))
	var a := pp.add(_person(door))
	a.home = hut
	a.plan = [Plan.warm_up(9999.0, "se calienta en su choza")]
	a.step = 0
	assert_eq(String(sim.shelter_of(a).lugar), "casa", "adentro de su choza con leña")
	a.cold_h = Sickness.COLD_CAP_H   # entra con todo el frío juntado
	var step_h := 0.025
	for i in int(2.5 / step_h):   # el rato de calentarse (WARM_UP_MAX_S)
		Clock.hour = fmod(8.0 + i * step_h, 24.0)
		a.needs.calor = 10.0   # todavía helado: se está calentando
		sim._sickness_tick(a, step_h, true)
	assert_eq(a.sick, "", "con el fuego prendido, no se resfría aunque llegue helado")
	assert_almost_eq(a.cold_h, 0.0, 0.001, "el frío juntado se le fue en el rato de calentarse")
	# La misma choza sin leña: ahí sí
	sim.sites.get_site(hut)["lena"] = 0.0
	assert_eq(String(sim.shelter_of(a).lugar), "casa_fria")
	for i in int(48.0 / step_h):
		var h := 8.0 + i * step_h
		Clock.day = 10 + int(h / 24.0)
		Clock.hour = fmod(h, 24.0)
		a.needs.calor = 10.0
		sim._sickness_tick(a, step_h, true)
		if a.sick != "": break
	assert_eq(a.sick, Sickness.COLD, "en la casa sin leña se resfría")
	assert_eq(a.sick_cause, "pasó frío en su casa sin leña")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_el_enfermo_no_trabaja_y_hace_cama() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(30, 5, 30)))
	var sim := _sim(pp, false)
	var s: Sites = sim.sites
	s.place("deposito", Vector3(20, 5, 20))   # una obra que pide madera, y madera en la pila: hay trabajo
	sim.stocks.deposit("madera", 8)
	var healthy := pp.add(_person(Vector3(31, 5, 30)))   # el sano, de control: va a acarrear
	sim.fall_sick(a, Sickness.DYSENTERY, "tomó agua del lago")
	a.plan = []
	var seen := {}
	var seen_h := {}
	for i in 600:
		sim.step(0.1)
		seen[String(a.current_step().get("k", ""))] = true
		if not healthy.why.is_empty(): seen_h[String(healthy.why[0][0])] = true
		if String(a.current_step().get("k", "")) == "reposar" and seen_h.has("acarrear"): break
	assert_true(seen_h.has("acarrear"), "el sano sí va a acarrear: %s" % str(seen_h.keys()))
	assert_false(a.why.any(func(e): return e[0] in ["acarrear", "construir", "cosechar", "oficio", "puesto"]), "el enfermo ni lo considera: %s" % str(a.why))
	assert_eq(String(a.current_step().get("k")), "reposar", "hace cama: %s" % str(a.current_step()))
	assert_false(a.hidden(), "sin casa hace cama al raso, a la vista")
	assert_string_contains(String(a.current_step().get("que", "")), "disentería")
	assert_string_contains(VillagerCard.health_words(a, float(Clock.day) + Clock.hour / 24.0), "con disentería (tomó agua del lago)")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## En cama (tres horas de juego), con la sed fuerte se levanta a tomar (el año emulado: uno se resfrió la
## primera noche con la sed del naufragio y se secó en la carpa).
func test_en_cama_con_sed_se_levanta_a_tomar() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 10.0
	var pp := People.new()
	var a := pp.add(_person(Vector3(40, 5, 40)))
	var sim := _sim(pp, false)
	sim.fall_sick(a, Sickness.COLD, "pasó frío")
	a.plan = [Plan.rest(Decider.SICK_REST_S, "hace cama en su manta: tiene resfrío")]
	a.step = 0
	a.needs.hidratacion = PeopleBalance.URGENT + 2.0
	var got_up := false
	for i in 400:
		sim.step(0.1)
		if a.why.size() > 0 and String(a.why[0][0]) == "beber": got_up = true
		if got_up: break
	assert_true(got_up, "se levantó a tomar: %s · agua %.0f" % [str(a.current_step()), Needs.value(a, Needs.THIRST)])
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_la_curandera_lo_atiende_y_se_le_pasa_antes() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var pp := People.new()
	var flat := TerrainData.new(60, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var hut_id := s.place("curandera", Vector3(20, 5, 20))
	var hut := s.get_site(hut_id)
	hut.estado = "lista"
	hut.auto = false
	hut.cupo = 1
	var healer := pp.add(_person(Vector3(20, 5, 24)))
	healer.job = hut_id
	var a := pp.add(_person(Vector3(30, 5, 30)))
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	sim.stocks = _stocks(hut.pos)
	sim.water = [{"uso": Vector3(36, 5, 36), "mira": Vector3(37, 5, 36), "nombre": "del pozo"}]
	sim.tents = [Vector3(80, 5, 80), Vector3(84, 5, 80)]
	sim.stocks.deposit_at(sim.stocks.drop_pile("hierbas", hut.pos), "hierbas", 2)
	add_child_autofree(sim)
	sim.fall_sick(a, Sickness.COLD, "pasó frío en la carpa")
	var until0 := a.sick_until
	var now0 := float(Clock.day) + Clock.hour / 24.0
	a.plan = []
	var seen := {}
	for i in 1500:
		sim.step(0.1)
		seen[String(a.current_step().get("k", ""))] = true
		if a.treated_until > now0: break
	assert_true(seen.has("curarse"), "fue a la mesa de la curandera: %s" % str(seen.keys()))
	assert_gt(a.treated_until, now0, "lo atendió")
	assert_true(a.treated_herbs, "con hierbas")
	assert_lt(a.sick_until, until0 - 1.0, "se le pasa antes (la mitad de lo que le quedaba)")
	assert_eq(int(sim.stats.get("atendidos", 0)), 1)
	# La curandera enferma no atiende: su choza no cuenta (el revisor: los enfermos iban y venían a su mesa)
	assert_eq(sim._healer_huts().size(), 1)
	healer.sick = Sickness.COLD
	healer.sick_until = float(Clock.day) + 2.0
	assert_true(sim._healer_huts().is_empty(), "enferma, no atiende")
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Enfermo en su choza sin leña, en invierno: va a buscarla igual (el año emulado: cuatro se helaron en
## una choza vacía con 30 atados en las pilas). Con leña en la casa, no: hace cama.
func test_enfermo_en_la_casa_fria_va_a_buscar_leña() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = GameClock.DAYS_PER_SEASON * 3 + 3
	Clock.hour = 11.0
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("nabo", 30)
	st.deposit("leña", 10)
	var s := Sites.new()
	var hut := s.place("choza", Vector3(20, 0, 0))
	s.get_site(hut).estado = "lista"
	var pp := People.new()
	var a := pp.add(_person(Vector3(20, 0, 2)))
	a.home = hut
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.stocks = st
	sim.sites = s
	sim.water = [{"uso": Vector3(-6, 0, 4), "mira": Vector3(-7, 0, 4), "nombre": "del pozo"}]
	add_child_autofree(sim)
	sim.fall_sick(a, Sickness.COLD, "pasó frío en la carpa")
	a.plan = []
	var went := false
	for i in 120:
		sim.step(0.1)
		if a.plan.any(func(x): return x.get("k") == "guardar"): went = true
		if went: break
	assert_lt(sim.air_c, PeopleBalance.HOME_COLD_C, "hace frío (%.0f°)" % sim.air_c)
	assert_true(went, "enfermo y con la casa sin leña, va a buscarla: %s" % str(a.why))
	# Con leña en la casa, no: hace cama
	s.store_firewood(hut, 4)
	sim.interrupt(a)
	a.plan = []
	for i in 30: sim.step(0.1)
	assert_false(a.why.is_empty() or String(a.why[0][0]) == "abastecer", "con leña en la casa, no sale: %s" % str(a.why.slice(0, 3)))
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])
