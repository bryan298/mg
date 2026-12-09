extends GutTest
## El paso 8.2 (docs/ALDEANOS.md): el clima de verdad en la gente. La temperatura del aire por
## estación, hora y clima; lo que siente cada uno según dónde está; el calor que baja con frío y
## sube al reparo; el daño por frío; y que con frío vaya a calentarse a su casa y entre en calor.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func test_el_aire_sigue_la_estacion_la_hora_y_el_clima() -> void:
	var spring := Climate.air(3, 15.0)
	var winter := Climate.air(GameClock.DAYS_PER_SEASON * 3 + 3, 15.0)
	assert_true(spring > winter + 8.0, "el invierno es mucho más frío (%.1f contra %.1f)" % [spring, winter])
	assert_true(Climate.air(3, 15.0) > Climate.air(3, 4.0) + 8.0, "la madrugada, más fría que la media tarde")
	assert_true(Climate.air(3, 12.0, {"rain": 1.0}) < Climate.air(3, 12.0) - 2.5, "la lluvia enfría")
	assert_true(Climate.air(3, 12.0, {"frost": 1.0}) < Climate.air(3, 12.0) - 4.5, "la helada, más")
	# Sin saltos de un día a otro, tampoco al cambiar de estación
	for d in range(1, GameClock.DAYS_PER_SEASON * 4 + 1):
		assert_true(absf(Climate.season_mean(d + 1) - Climate.season_mean(d)) < 6.0, "día %d → %d sin salto grande" % [d, d + 1])

func test_lo_que_siente_segun_donde_esta() -> void:
	var air := 2.0
	var outside := Climate.felt(air, "afuera", {"gale": 1.0, "rain": 1.0}, [], false)
	var tent := Climate.felt(air, "carpa", {"gale": 1.0, "rain": 1.0}, [], false)
	var hut := Climate.felt(air, "casa", {"gale": 1.0, "rain": 1.0}, [], false)
	assert_true(outside < air, "afuera, el viento y la lluvia enfrían más")
	assert_true(tent > outside and hut > tent, "la carpa abriga algo y la choza con su fuego mucho")
	assert_true(Climate.felt(air, "afuera", {}, ["friolento"], false) < Climate.felt(air, "afuera", {}, ["robusto"], false))
	assert_true(Climate.felt(air, "afuera", {}, [], true) > Climate.felt(air, "afuera", {}, [], false), "moverse abriga")
	assert_true(Climate.warmth_rate(0.0) < 0.0 and Climate.warmth_rate(25.0) > 0.0)
	assert_eq(Climate.words(-5.0), "helado")
	assert_eq(Climate.words(15.0), "templado")

func test_el_frio_baja_el_calor_lastima_y_hace_tiritar() -> void:
	var pp := People.new()
	var p := _adult(pp, Vector3.ZERO)
	Needs.warm(p, 5.0, Climate.warmth_rate(-4.0))
	assert_true(Needs.value(p, Needs.WARMTH) < 40.0, "cinco horas a -4: helado")
	Needs.set_value(p, Needs.WARMTH, 20.0)
	assert_true(Needs.speed_factor(p) < 1.0, "con frío camina más lento")
	assert_eq(Needs.heal_per_hour(p, false), 0.0, "helado no se cura")
	Needs.set_value(p, Needs.WARMTH, 0.0)
	assert_true(Needs.harm(p, 1.0).has("frío"), "en cero, pierde vida")
	assert_eq(Needs.describe(Needs.WARMTH, 0.0), "congelándose")
	var cold_mood := Needs.mood(p)
	Needs.set_value(p, Needs.WARMTH, 100.0)
	assert_true(Needs.mood(p) > cold_mood, "pasar frío baja el ánimo")

func test_con_frio_va_a_calentarse_y_le_gana_al_puesto() -> void:
	var pp := People.new()
	var p := _adult(pp, Vector3(10, 0, 10))
	var ctx := {"hour": 11.0, "camp": Vector3.ZERO, "from": p.position, "tent": Vector3(3, 0, 3), "bed": "su choza"}
	assert_eq(Decider.choose(p, ctx).why[0][0], "campamento", "abrigado: nada")
	Needs.set_value(p, Needs.WARMTH, 25.0)
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "abrigarse")
	assert_eq(d.plan[1].k, "abrigarse")
	assert_string_contains(Plan.describe(d.plan[0]), "tiene frío")
	assert_true(Decider.warm_score(p) > Decider.JOB_SCORE, "le gana al puesto")
	var saved := Plan.sanitize(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": {"plan": d.plan}}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p.plan)
	assert_eq(saved[1].k, "abrigarse", "el paso se guarda")

## El invierno del año emulado (4-dic): con −9° a −11° afuera se morían de frío al lado del fuego, y con
## todo apretando salían al pozo helados y morían en el camino con comida en las pilas.
func test_con_helada_la_choza_con_fuego_calienta_y_primero_abrigarse() -> void:
	for air in [-11.0, -15.0, -25.0]:
		var felt := Climate.felt(air, "casa", {}, [], false)
		assert_eq(felt, Climate.HEARTH_C, "con leña, adentro no baja de %.0f° (afuera %.0f°)" % [Climate.HEARTH_C, air])
		assert_true(Climate.warmth_rate(felt) > 0.0, "y adentro se entra en calor")
		assert_true(Climate.warmth_rate(Climate.felt(air, "casa", {}, ["friolento"], false)) > 0.0, "también el friolento")
	assert_eq(Climate.felt(5.0, "casa", {}, [], false), 25.0, "con templado, lo de siempre")
	assert_true(Climate.felt(-11.0, "casa_fria", {}, [], false) < Climate.COMFORT_LOW, "sin leña, las paredes solas no alcanzan")
	var pp := People.new()
	var p := _adult(pp, Vector3.ZERO)
	Needs.set_value(p, Needs.SATIETY, 0.0)
	Needs.set_value(p, Needs.THIRST, 0.0)
	Needs.set_value(p, Needs.WARMTH, 0.0)
	var hungry := Decider.eat_score(p, 8.0)    # con la hora de comer
	var thirsty := Decider.drink_score(p, 19.0)   # con la hora de acostarse
	assert_true(Decider.warm_score(p) > hungry and Decider.warm_score(p) > thirsty, "helado, abrigarse le gana a comer y a tomar: %.2f contra %.2f y %.2f" % [Decider.warm_score(p), hungry, thirsty])
	Needs.set_value(p, Needs.WARMTH, PeopleBalance.FREEZING - 0.1)
	assert_true(Decider.warm_score(p) > hungry and Decider.warm_score(p) > thirsty, "apenas helado, también (si no, se cortaba y volvía a elegir comer)")
	Needs.set_value(p, Needs.WARMTH, PeopleBalance.FREEZING + 1.0)
	assert_true(Decider.warm_score(p) < thirsty, "con frío pero no helado, la sed sigue primero")

## Helado, deja lo que esté haciendo (no solo la espera): el que llevaba troncos con el calor en cero
## seguía hasta morir (el año emulado del 4-dic). Lo que ya calienta no se corta.
func test_helado_deja_el_trabajo_y_va_a_calentarse() -> void:
	var s := Sites.new()
	var hut := s.place("choza", Vector3(40, 0, 40))
	s.get_site(hut).estado = "lista"
	s.store_firewood(hut, 8)
	var pp := People.new()
	var p := _adult(pp, Vector3(30, 0, 30))
	p.home = hut
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3(20, 0, 20))
	sim.sites = s
	sim.tents = [Vector3(21, 0, 21)]
	add_child_autofree(sim)
	Clock.hour = 11.0
	p.plan = [Plan.go_to(Vector3(80, 0, 80), "lleva troncos"), Plan.hand_over(hut, Vector3(80, 0, 80), "deja troncos")]
	p.step = 0
	assert_false(sim._urgent(p), "con calor, sigue")
	Needs.set_value(p, Needs.WARMTH, 5.0)
	assert_true(sim._urgent(p), "helado, deja de llevar troncos")
	p.plan = [Plan.go_to(Vector3(40, 0, 40), "tiene frío: va a su choza"), Plan.warm_up(30.0, "se calienta")]
	assert_false(sim._urgent(p), "yendo a calentarse, no se corta")
	var d := Decider.choose(p, {"hour": 11.0, "camp": Vector3(20, 0, 20), "from": p.position, "tent": Sites.door_of(s.get_site(hut)), "bed": "su choza", "home": s.get_site(hut), "sites": s})
	assert_eq(d.why[0][0], "abrigarse", "y al decidir, gana calentarse")

## En la carpa con helada (o en su casa sin leña) abrigarse no sube el calor: no es emergencia, comer y
## tomar le ganan y no se corta el trabajo; si no, se quedaba abrigándose hasta morir de hambre (el revisor).
func test_donde_no_se_calienta_no_hay_emergencia() -> void:
	assert_false(Decider.warms_there(-5.0, {}, {}, []), "la carpa con −5° no calienta")
	assert_true(Decider.warms_there(10.0, {}, {}, []), "con 10°, sí")
	var s := Sites.new()
	var hut := s.place("choza", Vector3(40, 0, 40))
	s.get_site(hut).estado = "lista"
	assert_false(Decider.warms_there(-5.0, s.get_site(hut), {}, []), "la choza sin leña con −5°, tampoco")
	s.store_firewood(hut, 4)
	assert_true(Decider.warms_there(-25.0, s.get_site(hut), {}, ["friolento"]), "con leña, sí, aun con −25° y friolento")
	var pp := People.new()
	var p := _adult(pp, Vector3(30, 0, 30))
	Needs.set_value(p, Needs.WARMTH, 0.0)
	Needs.set_value(p, Needs.SATIETY, 0.0)
	Needs.set_value(p, Needs.THIRST, 0.0)
	var d := Decider.choose(p, {"hour": 12.0, "camp": Vector3(20, 0, 20), "from": p.position, "tent": Vector3(21, 0, 21), "bed": "su carpa", "air": -5.0,
		"stocks": null, "water": [{"uso": Vector3(25, 0, 25), "mira": Vector3(26, 0, 26), "nombre": "del pozo"}]})
	assert_ne(d.why[0][0], "abrigarse", "en la carpa con helada, primero tomar: %s" % str(d.why.slice(0, 3)))
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.setup(pp, null, RID(), Vector3(20, 0, 20))
	sim.tents = [Vector3(21, 0, 21)]
	sim.air_c = -5.0
	add_child_autofree(sim)
	p.plan = [Plan.go_to(Vector3(80, 0, 80), "lleva troncos"), Plan.hand_over(hut, Vector3(80, 0, 80), "deja troncos")]
	assert_false(sim._urgent(p), "y no le corta el trabajo: en la carpa no se calentaría")

## En el bucle: con frío y una choza terminada, va, entra (no se lo ve), entra en calor y sale.
func test_entra_en_calor_en_su_choza() -> void:
	var s := Sites.new()
	var hut := s.place("choza", Vector3(40, 0, 40))
	s.get_site(hut).estado = "lista"
	s.store_firewood(hut, 8)   # con el fuego prendido (11a): sin leña abriga como paredes solas
	var pp := People.new()
	var p := _adult(pp, Vector3(30, 0, 30))
	p.home = hut
	Needs.set_value(p, Needs.WARMTH, 22.0)
	var sim := PeopleSim.new()
	sim.query = func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(b.x, a.y, b.z)])
	sim.sync_paths = true
	sim.setup(pp, null, RID(), Vector3(20, 0, 20))
	sim.sites = s
	sim.tents = [Vector3(21, 0, 21)]
	add_child_autofree(sim)
	Clock.hour = 11.0
	var was_inside := false
	for f in 2400:
		sim.step(1.0 / 30.0)
		if p.hidden(): was_inside = true
		if was_inside and not p.hidden(): break
	assert_true(was_inside, "entró a su choza (no a la carpa: tiene casa)")
	assert_true(Needs.value(p, Needs.WARMTH) > 60.0, "salió con calor (%.0f)" % Needs.value(p, Needs.WARMTH))
	assert_true(sim.stats.get("warmed", 0) >= 1)

## Los ajustes gráficos (3-dic): cada calidad tiene sus números, la alta es la de siempre y se
## guardan y se leen.
func test_los_ajustes_graficos() -> void:
	assert_eq(GraphicsSettings.PRESETS.alta.sombras, 8192, "la alta es la de siempre")
	assert_true(GraphicsSettings.PRESETS.baja.sombras < GraphicsSettings.PRESETS.media.sombras)
	assert_false(GraphicsSettings.PRESETS.baja.ssao, "la baja sin SSAO")
	assert_true(60 in GraphicsSettings.FPS_CAPS and 0 in GraphicsSettings.FPS_CAPS)
	assert_eq(GraphicsSettings.cap_text(0), "Sin límite")
	var g := GraphicsSettings.new()
	assert_eq(g.fps_cap, 60, "arranca con tope de 60")
	g.free()

## La plaza (8.2, "atardecer: plaza" del día típico): al atardecer el que terminó se junta en
## ronda en el medio del campamento, mirando al medio; el sociable, más; el trabajador sigue con lo
## suyo; a la mañana nadie va a la plaza.
func test_al_atardecer_se_juntan_en_la_plaza() -> void:
	var pp := People.new()
	var p := _adult(pp, Vector3(10, 0, 10))
	var camp := Vector3.ZERO
	var ctx := {"hour": 18.0, "camp": camp, "from": p.position}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "plaza")
	var spot := Plan.target(d.plan[0])
	assert_almost_eq(Vector2(spot.x, spot.y).length(), PeopleBalance.PLAZA_RING, 0.05, "en la ronda")
	assert_eq(Plan.facing(d.plan[1]), Vector2.ZERO, "mirando al medio")
	ctx.hour = 10.0
	assert_false(Decider.choose(p, ctx).why.any(func(x): return x[0] == "plaza"), "a la mañana no hay plaza")
	# El sociable la quiere más; el trabajador con puesto sigue trabajando
	var s := _adult(pp, Vector3(12, 0, 10))
	s.traits = ["sociable"]
	ctx.hour = 18.0
	var ds := Decider.choose(s, ctx)
	var score_of := func(why: Array, k: String) -> float:
		for e in why:
			if e[0] == k: return float(e[1])
		return 0.0
	assert_true(score_of.call(ds.why, "plaza") > score_of.call(d.why, "plaza"))
	# Dos que deciden juntos no quedan en el mismo lugar de la ronda
	var other := Decider.choose(s, {"hour": 18.0, "camp": camp, "from": s.position, "taken": [Vector3(spot.x, 0, spot.y)]})
	var spot2 := Plan.target(other.plan[0])
	assert_true(spot.distance_to(spot2) > 1.0)

## La ronda de adentro de la plaza entra a diez, lleguen de donde lleguen, y recién el undécimo va a la de
## afuera (decider.gd, "con más de diez"). Cada uno giraba la ronda hacia su lado: los lugares no coincidían
## y el octavo ya no encontraba lugar adentro (sonda_plaza, 8-dic: llegaban del pozo, casi del mismo lado).
func test_la_ronda_de_la_plaza_entra_a_diez() -> void:
	var pp := People.new()
	var camp := Vector3.ZERO
	var taken: Array = []
	for deg in [0.0, -7.0, 7.0, 6.0, 0.0, -6.0, 9.0, -9.0, 3.0, -3.0, 1.0]:
		var a := deg_to_rad(deg)
		var p := _adult(pp, Vector3(cos(a) * 12.0, 0.0, sin(a) * 12.0))
		var d := Decider.choose(p, {"hour": 18.0, "camp": camp, "from": p.position, "taken": taken.duplicate()})
		assert_eq(d.why[0][0], "plaza")
		var spot := Plan.target(d.plan[0])
		var want := PeopleBalance.PLAZA_RING if taken.size() < 10 else PeopleBalance.PLAZA_RING_OUT
		assert_almost_eq(spot.length(), want, 0.05, "el %d.º, en la ronda de %s" % [taken.size() + 1, "adentro" if taken.size() < 10 else "afuera"])
		for o in taken: assert_true(spot.distance_to(Vector2(o.x, o.z)) >= PeopleBalance.PERSONAL_SPACE, "sin encimarse")
		taken.append(Vector3(spot.x, 0.0, spot.y))

## La leña primero no le gana a la sed ni al hambre fuertes (el año emulado del 6-dic: con la casa sin
## leña y helado, llevar leña valía 1,45 y salían a la pila con la sed en cero; se morían llevándola, con
## el pozo a mano). Le sigue ganando a calentarse adentro, que en la casa sin leña no calienta.
func test_la_lena_primero_no_le_gana_a_la_sed_fuerte() -> void:
	var pp := People.new()
	var p := _adult(pp, Vector3.ZERO)
	Needs.set_value(p, Needs.WARMTH, 0.0)
	Needs.set_value(p, Needs.THIRST, 5.0)
	Needs.set_value(p, Needs.SATIETY, 5.0)
	var warm_cold_house := Decider.warm_score(p, false)   # su casa sin leña, con helada: no calienta
	var wood := Decider.wood_first_score(0.6, warm_cold_house)
	assert_true(wood > warm_cold_house, "llevar leña le gana a encerrarse en la casa fría: %.2f contra %.2f" % [wood, warm_cold_house])
	assert_true(Decider.drink_score(p, 12.0) > wood, "con la sed en 5, primero el trago: %.2f contra %.2f" % [Decider.drink_score(p, 12.0), wood])
	assert_true(Decider.eat_score(p, 12.0) > wood, "con el hambre en 5, primero comer: %.2f contra %.2f" % [Decider.eat_score(p, 12.0), wood])
	Needs.set_value(p, Needs.THIRST, 60.0)
	Needs.set_value(p, Needs.SATIETY, 60.0)
	assert_true(wood > Decider.drink_score(p, 12.0) and wood > Decider.eat_score(p, 12.0), "sin sed ni hambre fuertes, la leña sigue primero")
