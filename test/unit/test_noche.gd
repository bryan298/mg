extends GutTest
## La noche de la fase 0 (NightGrade y la luz por hora de Atmosphere): azul de luna con
## las luces cálidas intactas, y estrellas.

func test_de_dia_no_toca_nada() -> void:
	var c := Color(0.42, 0.61, 0.25)
	assert_eq(NightGrade.grade(c, 0.0), c, "a las 12 la imagen queda como está")

func test_el_pasto_de_noche_es_azul() -> void:
	var pasto := NightGrade.grade(Color(0.13, 0.20, 0.13), 1.0)
	assert_gt(pasto.b, pasto.g, "el pasto verde, de noche, tira a azul")
	assert_gt(pasto.b, pasto.r)
	var arena := NightGrade.grade(Color(0.45, 0.42, 0.36), 1.0)
	assert_gt(arena.b, arena.r, "la arena también: todo bajo la luna")

func test_la_noche_no_es_negra() -> void:
	var negro := NightGrade.grade(Color.BLACK, 1.0)
	assert_gt(negro.b, 0.1, "la sombra más honda es azul marino, se sigue leyendo")
	assert_lt(negro.r, negro.b)

func test_se_distingue_el_bosque_del_pasto() -> void:
	var pasto := NightGrade.grade(Color(0.30, 0.42, 0.18), 1.0)
	var bosque := NightGrade.grade(Color(0.12, 0.18, 0.09), 1.0)
	assert_gt(pasto.b - bosque.b, 0.08, "lo claro sigue más claro que lo oscuro")

func test_las_luces_calidas_siguen_calidas() -> void:
	var ventana := Color(1.0, 0.72, 0.32)
	var noche := NightGrade.grade(ventana, 1.0)
	assert_gt(noche.r - noche.b, 0.5, "una ventana encendida no se vuelve azul")
	var arena_con_luna := NightGrade.grade(Color(0.56, 0.47, 0.36), 1.0)
	assert_gt(arena_con_luna.b, arena_con_luna.r, "la arena clara bajo la luna sí se vuelve azul: no es una luz")

func test_lut_guarda_el_centro_de_cada_texel() -> void:
	var size := 5
	var capas := NightGrade.lut_layers(1.0, size)
	assert_eq(capas.size(), size)
	var c: Color = capas[2].get_pixel(1, 3)        # r = 1, g = 3, b = 2
	var esperado := NightGrade.grade(Color(1.5 / size, 3.5 / size, 2.5 / size), 1.0)
	assert_almost_eq(c.r, esperado.r, 0.01)
	assert_almost_eq(c.b, esperado.b, 0.01)

func test_pasos_entre_dia_y_noche() -> void:
	assert_eq(NightGrade.step_of(0.0), 0)
	assert_eq(NightGrade.step_of(1.0), NightGrade.STEPS)
	assert_eq(NightGrade.step_of(1.7), NightGrade.STEPS, "no se pasa del último")

func test_estrellas_solo_arriba_y_apagadas_en_el_horizonte() -> void:
	var img := NightGrade.star_image(3, 512, 256, 1500)
	var arriba := 0
	var abajo := 0
	var brillo_horizonte := [0.0, 0]   # suma, cuántas (por debajo de ~2°)
	var brillo_alto := [0.0, 0]        # por encima de ~20°
	for y in 256:
		for x in 512:
			var v := img.get_pixel(x, y).v
			if v <= 0.02: continue
			if y < 128: arriba += 1
			else: abajo += 1
			if y >= 125 and y < 128: brillo_horizonte[0] += v; brillo_horizonte[1] += 1
			elif y < 100: brillo_alto[0] += v; brillo_alto[1] += 1
	assert_gt(arriba, 800, "un cielo lleno")
	assert_eq(abajo, 0, "no hay estrellas debajo del horizonte")
	var medio_h: float = brillo_horizonte[0] / maxf(brillo_horizonte[1], 1.0)
	var medio_a: float = brillo_alto[0] / maxf(brillo_alto[1], 1.0)
	assert_lt(medio_h, medio_a * 0.7, "en la bruma del horizonte las estrellas son más tenues")

func test_la_hora_enciende_la_noche_y_las_estrellas() -> void:
	var mediodia := Atmosphere.light_at(13.0)
	var madrugada := Atmosphere.light_at(1.0)
	assert_almost_eq(mediodia.night, 0.0, 0.01)
	assert_almost_eq(mediodia.stars, 0.0, 0.01)
	assert_almost_eq(madrugada.night, 1.0, 0.01)
	assert_gt(madrugada.stars, 0.95)

func test_de_cerca_se_ve_el_cielo_y_de_lejos_no() -> void:
	assert_gt(RtsCamera.sky_above_horizon(RtsCamera.MIN_ZOOM), 6.0, "acercándose aparece el horizonte con su cielo")
	assert_gt(RtsCamera.sky_above_horizon(26.0), 3.0)
	assert_lt(RtsCamera.sky_above_horizon(60.0), -5.0, "con el zoom de juego se ve solo la isla")
	assert_lt(RtsCamera.sky_above_horizon(RtsCamera.MAX_ZOOM), -30.0)

func test_el_atardecer_es_dorado_y_sin_azul_encima() -> void:
	var tarde := Atmosphere.light_at(19.0)
	assert_gt(tarde.golden, 0.5, "a las 19 ya es hora dorada")
	assert_gt(tarde.sun_color.r - tarde.sun_color.b, 0.5, "el sol, naranja")
	assert_lt(tarde.night, 0.02, "con el sol arriba no entra la noche azul")
	assert_gt(Atmosphere.light_at(18.3).golden, 0.2, "empieza antes de las 19")
	assert_lt(Atmosphere.light_at(15.0).golden, 0.05, "a media tarde todavía no")
	assert_gt(Atmosphere.light_at(20.6).night, 0.8, "pasada la puesta, la hora azul")
	var sombra: Color = tarde.ambient_color
	assert_gt(sombra.b, sombra.r + 0.2, "al atardecer las sombras son frías (lila), el complemento del sol")

func test_el_viento_sopla_en_rafagas() -> void:
	var minimo := 1.0
	var maximo := 0.0
	for i in 600:
		var w := WeatherState.wind_at(i * 1.7)
		minimo = minf(minimo, w.strength)
		maximo = maxf(maximo, w.strength)
		var d: Vector3 = w.dir
		assert_almost_eq(d.y, 0.0, 0.001, "sopla horizontal")
		assert_gt(d.normalized().dot(WeatherState.WIND_DIR.normalized()), cos(deg_to_rad(26.0)), "del oeste, girando poco")
	assert_gt(maximo - minimo, 0.12, "hay ráfagas y calmas")
	assert_between(minimo, 0.03, 0.15)
	assert_lt(maximo, 0.35)

func test_la_tormenta() -> void:
	var dia := Atmosphere.light_at(13.0)
	var lluvia := Atmosphere.storm_mix(dia, 1.0)
	assert_eq(Atmosphere.storm_mix(dia, 0.0), dia, "sin lluvia, la luz de siempre")
	assert_lt(lluvia.sun_energy, dia.sun_energy * 0.25, "sin sol directo: las sombras casi no se ven")
	var cielo: Color = lluvia.sky_top
	assert_lt(absf(cielo.r - cielo.b), 0.1, "cielo gris")
	assert_gt(lluvia.fog_density, dia.fog_density * 4.0, "niebla espesa (lejos)")
	assert_lt(lluvia.saturation, dia.saturation, "colores apagados")
	assert_lt(lluvia.glint, dia.glint * 0.2, "sin destellos en el agua")
	var noche := Atmosphere.storm_mix(Atmosphere.light_at(1.0), 1.0)
	assert_lt((noche.sky_top as Color).get_luminance(), 0.15, "de noche, aunque llueva, sigue oscuro")

func test_el_relampago() -> void:
	assert_eq(WeatherState.lightning_flash(-1.0), 0.0)
	assert_gt(WeatherState.lightning_flash(0.0), 0.95, "el golpe")
	assert_lt(WeatherState.lightning_flash(0.1), 0.2, "un apagón corto")
	assert_gt(WeatherState.lightning_flash(0.2), 0.5, "y el segundo parpadeo")
	assert_eq(WeatherState.lightning_flash(0.6), 0.0, "dura menos de medio segundo")
	assert_lt(WeatherState.BOLT_MIN, WeatherState.BOLT_MAX)

func test_el_sol_sube_mas_en_verano() -> void:
	var verano := Atmosphere.sun_max_alt(11, 12.0)
	var invierno := Atmosphere.sun_max_alt(25, 12.0)
	assert_gt(verano, 46.0, "a mitad del verano, alto")
	assert_lt(invierno, 34.0, "a mitad del invierno, bajo: sombras largas")
	assert_almost_eq(Atmosphere.sun_max_alt(4, 12.0), Atmosphere.sun_max_alt(18, 12.0), 1.0, "primavera y otoño, iguales")
	assert_gt(Atmosphere.light_at(13.0, verano).sun_alt, Atmosphere.light_at(13.0, invierno).sun_alt)

func test_las_fases_de_la_luna() -> void:
	assert_almost_eq(Atmosphere.moon_phase(1, 0.0), 0.5, 0.01, "el juego empieza con luna llena")
	assert_almost_eq(Atmosphere.moon_light(1, 0.0), 1.0, 0.01)
	assert_almost_eq(Atmosphere.moon_light(5, 0.0), 0.6, 0.01, "cuatro días después, luna nueva")
	assert_almost_eq(Atmosphere.moon_light(9, 0.0), 1.0, 0.01, "y a los ocho, llena otra vez")
	for d in range(1, 30):
		assert_between(Atmosphere.moon_light(d, 3.0), 0.6, 1.0)

## La corrección del día (12-dic): apaga el lima, la paja limón y el rosa; no toca lo apagado ni los otros tonos.
func test_el_dia_apaga_el_lima_y_la_paja_y_nada_mas() -> void:
	var lime := Color8(0x7F, 0xBF, 0x6A)
	var straw := Color(0.90, 0.72, 0.30)
	var pink := Color(0.95, 0.62, 0.78)
	for c in [lime, straw, pink]:
		assert_lt(DayGrade.grade(c).s, c.s, "%s pierde saturación" % c)
	assert_lt(DayGrade.grade(lime).h, lime.h, "el lima se corre hacia el oliva")
	for c in [Color(0.55, 0.40, 0.28), Color(0.57, 0.55, 0.59), Color(0.90, 0.83, 0.66), Color(0.35, 0.55, 0.85), Color(0.2, 0.6, 0.65)]:
		var g := DayGrade.grade(c)   # madera, piedra, arena, cielo, agua
		assert_almost_eq(g.r, c.r, 0.002)
		assert_almost_eq(g.g, c.g, 0.002)
		assert_almost_eq(g.b, c.b, 0.002)

func test_el_paso_cero_de_la_noche_es_el_dia() -> void:
	var straw := Color(0.90, 0.72, 0.30)
	assert_eq(NightGrade.grade(DayGrade.grade(straw), 0.0), DayGrade.grade(straw), "de día solo la corrección del día")
	var layers := NightGrade.lut_layers(0.0, 5)
	assert_eq(layers.size(), 5)
