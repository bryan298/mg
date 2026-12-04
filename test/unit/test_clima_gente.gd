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
