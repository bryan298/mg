extends GutTest
## Las estaciones (Seasons) y el clima de cada día (WeatherPlanner).

func test_el_juego_arranca_verde() -> void:
	var L := Seasons.look(1, 8.0)
	assert_almost_eq(float(L.winter), 0.0, 0.01, "el día 1 de primavera no es invierno")
	assert_gt(float(L.fresh), 0.1, "y el pasto ya está fresco")

func test_cada_estacion_con_lo_suyo() -> void:
	assert_gt(float(Seasons.look(4, 12.0).bloom), 0.9, "primavera: árboles en flor")
	assert_gt(float(Seasons.look(13, 12.0).dry), 0.5, "fin de verano: el pasto se seca")
	assert_gt(float(Seasons.look(18, 12.0).autumn), 0.9, "otoño: hojas doradas")
	assert_gt(float(Seasons.look(25, 12.0).winter), 0.9, "invierno")
	assert_lt(float(Seasons.look(11, 12.0).autumn), 0.05, "en verano no hay otoño")

func test_sin_saltos_de_un_dia_al_otro() -> void:
	# Cada rasgo cambia de a poco: entre dos horas seguidas, poquito
	for d in range(1, 29):
		for h in range(0, 24, 3):
			var a := Seasons.look(d, float(h))
			var b := Seasons.look(d, float(h) + 1.0)
			for k in a:
				assert_lt(absf(float(a[k]) - float(b[k])), 0.15, "%s cambia de a poco (día %d, %d h)" % [k, d, h])

func test_el_deshielo_antes_de_la_primavera() -> void:
	assert_gt(float(Seasons.look(26, 12.0).winter), 0.9)
	assert_lt(float(Seasons.look(28, 23.0).winter), 0.1, "el último día del invierno se deshiela")
	assert_true(Seasons.snows(24, 12.0))
	assert_false(Seasons.snows(10, 12.0))

func test_el_clima_es_determinista_y_va_y_viene() -> void:
	assert_eq(WeatherPlanner.front(77, 5), WeatherPlanner.front(77, 5))
	var con := 0
	for d in range(1, 113):
		var f := WeatherPlanner.front(77, d)
		if not f.is_empty():
			con += 1
			if f.kind == "vendaval": continue   # sin lluvia (test_el_vendaval_no_moja…)
			var mitad: float = fposmod(float(f.start) + float(f.length) * 0.5, 24.0)
			var dia := d if float(f.start) + float(f.length) * 0.5 < 24.0 else d + 1
			assert_gt(WeatherPlanner.precip_at(77, dia, mitad), 0.5, "en el medio del frente llueve fuerte")
			assert_lt(WeatherPlanner.precip_at(77, d, float(f.start) + 0.1), 0.2, "y arranca de a poco")
	assert_between(con, 25, 60, "un frente cada dos o tres días")

func test_mas_frentes_en_invierno_que_en_verano() -> void:
	var verano := 0
	var invierno := 0
	for y in 20:
		for k in 7:
			if not WeatherPlanner.front(3, y * 28 + 8 + k).is_empty(): verano += 1
			if not WeatherPlanner.front(3, y * 28 + 22 + k).is_empty(): invierno += 1
	assert_gt(invierno, verano)

func test_el_primer_dia_despejado_y_el_invierno_entra_nevando() -> void:
	assert_true(WeatherPlanner.front(77, 1).is_empty(), "al llegar a la isla no llueve")
	for y in 3:
		var d := y * 28 + 22
		assert_true(WeatherPlanner.first_winter_day(d))
		var f := WeatherPlanner.front(77, d)
		assert_false(f.is_empty(), "el primer día del invierno nieva (año %d)" % (y + 1))
		assert_between(float(f.start), 7.9, 11.1, "de día, para que se vea")
		assert_true(Seasons.snows(d, float(f.start) + 1.0), "y cae nieve, no lluvia")

func test_la_nieve_se_junta_nevando_y_no_aparece_de_golpe() -> void:
	var f := WeatherPlanner.front(77, 22)
	var antes := WeatherPlanner.snow_at(77, 22, float(f.start) - 0.5)
	var al_rato := WeatherPlanner.snow_at(77, 22, float(f.start) + 1.5)
	var al_final := WeatherPlanner.snow_at(77, 22, float(f.start) + float(f.length))
	assert_almost_eq(antes, 0.0, 0.01, "antes de la primera nevada el suelo está pelado")
	assert_between(al_rato, 0.05, 0.6, "a la hora y media, algo de nieve")
	assert_gt(al_final, al_rato + 0.2, "al final de la tormenta, mucha más")

func test_la_nieve_se_derrite_con_la_primavera() -> void:
	var hondo := WeatherPlanner.snow_at(77, 27, 12.0)
	assert_gt(hondo, 0.3, "en lo hondo del invierno hay nieve")
	assert_almost_eq(WeatherPlanner.snow_at(77, 29, 12.0), 0.0, 0.01, "el día 1 de primavera, nada")
	assert_almost_eq(WeatherPlanner.snow_at(77, 15, 12.0), 0.0, 0.01, "en otoño tampoco")

func test_paso_de_la_nieve() -> void:
	assert_almost_eq(WeatherPlanner.snow_step(0.0, 1.0, true, WeatherPlanner.SNOW_BUILD_H), 1.0, 0.001, "nevada fuerte: se cubre en SNOW_BUILD_H horas")
	assert_eq(WeatherPlanner.snow_step(0.5, 0.0, true, 3.0), 0.5, "en invierno sin nevar, se queda")
	assert_lt(WeatherPlanner.snow_step(0.5, 1.0, false, 1.0), WeatherPlanner.snow_step(0.5, 0.0, false, 1.0), "la lluvia la derrite más rápido")

func test_lo_que_se_vuela_de_los_arboles() -> void:
	assert_eq(LeafView.mode_for(Seasons.look(4, 12.0), 0.2).mode, "petalos", "primavera: pétalos")
	assert_eq(LeafView.mode_for(Seasons.look(18, 12.0), 0.2).mode, "hojas", "otoño: hojas")
	assert_eq(LeafView.mode_for(Seasons.look(10, 12.0), 0.2).mode, "", "verano: nada")
	assert_eq(LeafView.mode_for(Seasons.look(26, 12.0), 0.2).mode, "", "invierno: nada")
	var calma: float = LeafView.mode_for(Seasons.look(18, 12.0), 0.05).amount
	var rafaga: float = LeafView.mode_for(Seasons.look(18, 12.0), 0.3).amount
	assert_gt(rafaga, calma, "con ráfagas se vuelan más")

func test_salen_de_las_copas_cercanas_y_los_petalos_de_los_que_florecen() -> void:
	var copas: Array = []
	for i in 200:
		var p := Vector3(i * 3.0, 4.0, 0.0)
		copas.append([p, VegetationView.plant_hash(p)])
	var hojas := LeafView.emitters(copas, Vector3.ZERO, "hojas")
	assert_lte(hojas.size(), LeafView.MAX_TREES * LeafView.PER_CROWN)
	for p in hojas: assert_lte(p.x, LeafView.NEAR + LeafView.CROWN_R, "solo las cercanas")
	var petalos := LeafView.emitters(copas, Vector3.ZERO, "petalos")
	assert_gt(petalos.size(), 0)
	assert_lt(petalos.size(), hojas.size(), "pétalos solo de los árboles en flor")
	for k in range(0, petalos.size(), LeafView.PER_CROWN):
		var c := Vector3(roundf(petalos[k].x / 3.0) * 3.0, 4.0, 0.0)   # la copa de donde sale
		assert_lt(VegetationView.plant_hash(c).x, VegetationView.BLOSSOM_SHARE)
	assert_eq(VegetationView.plant_hash(Vector3(10, 0, 20)), VegetationView.plant_hash(Vector3(10, 5, 20)), "el azar depende solo del lugar")

func test_tipos_de_frente_por_estacion() -> void:
	var cuenta := {}
	for y in 30:
		for d in 28:
			var day := y * 28 + d + 2
			var f := WeatherPlanner.front(5, day)
			if f.is_empty(): continue
			var k := "%d_%s" % [GameClock.season_of(day), f.kind]
			cuenta[k] = cuenta.get(k, 0) + 1
	assert_gt(cuenta.get("1_tormenta", 0), cuenta.get("1_vendaval", 0), "en verano, tormentas eléctricas")
	assert_gt(cuenta.get("2_vendaval", 0), cuenta.get("2_tormenta", 0), "en otoño, vendavales")
	assert_eq(cuenta.get("3_tormenta", 0), 0, "en invierno no hay rayos: nieva")

func test_el_vendaval_no_moja_y_la_tormenta_trae_rayos() -> void:
	for d in range(2, 400):
		var f := WeatherPlanner.front(9, d)
		if f.is_empty() or float(f.start) + float(f.length) > 23.0: continue
		var mitad: float = float(f.start) + float(f.length) * 0.5
		var w := WeatherPlanner.weather_at(9, d, mitad)
		if f.kind == "vendaval":
			assert_eq(w.precip, 0.0, "el vendaval no trae lluvia")
			assert_gt(w.gale, 0.4)
		else:
			assert_gt(w.precip, 0.4)
			assert_eq(w.electric, f.kind == "tormenta")

func test_niebla_matinal() -> void:
	assert_gt(WeatherPlanner.mist_at(9, 1, 6.5), 0.6, "el primer día, la isla aparece entre la neblina")
	assert_between(WeatherPlanner.mist_at(9, 1, 8.0), 0.2, 0.7, "a las 8 se está levantando")
	assert_eq(WeatherPlanner.mist_at(9, 1, 10.0), 0.0, "a media mañana no queda")
	assert_eq(WeatherPlanner.mist_at(9, 1, 14.0), 0.0)
	var otono := 0
	var verano := 0
	for y in 20:
		for k in 7:
			if WeatherPlanner.mist_at(9, y * 28 + 15 + k, 6.5) > 0.0: otono += 1
			if WeatherPlanner.mist_at(9, y * 28 + 8 + k, 6.5) > 0.0: verano += 1
	assert_gt(otono, verano, "más mañanas con niebla en otoño")

func test_helada_de_las_mananas_frias() -> void:
	assert_eq(WeatherPlanner.frost_at(9, 10, 6.0), 0.0, "en verano no hiela")
	assert_eq(WeatherPlanner.frost_at(9, 4, 6.0), 0.0, "en primavera tampoco")
	var con := 0
	for d in range(19, 28):
		var v := WeatherPlanner.frost_at(9, d, 6.5)
		if v > 0.3:
			con += 1
			assert_lt(WeatherPlanner.frost_at(9, d, 10.6), 0.01, "a media mañana se deshiela")
			assert_lt(WeatherPlanner.frost_at(9, d, 14.0), 0.01)
	assert_gt(con, 2, "fin de otoño e invierno tienen mañanas heladas")

func test_la_forma_del_rayo() -> void:
	var top := Vector3(100, 95, 200)
	var bottom := Vector3(110, 3, 190)
	var camino := LightningView.bolt_path(42, top, bottom)
	assert_between(camino.size(), 3, 5, "el tronco y de dos a cuatro ramas")
	var tronco: PackedVector3Array = camino[0]
	assert_eq(tronco.size(), LightningView.SEGMENTS + 1)
	assert_eq(tronco[0], top, "nace en la nube")
	assert_eq(tronco[tronco.size() - 1], bottom, "y toca el suelo donde cae")
	var quebrado := false
	for i in range(1, tronco.size() - 1):
		var recta := top.lerp(bottom, float(i) / LightningView.SEGMENTS)
		if tronco[i].distance_to(recta) > 1.0: quebrado = true
	assert_true(quebrado, "en zigzag, no recto")
	for n in range(1, camino.size()):
		var rama: PackedVector3Array = camino[n]
		assert_lt(rama[rama.size() - 1].y, rama[0].y, "las ramas bajan")
		assert_gt(rama[rama.size() - 1].y, bottom.y, "y se cortan en el aire")
	assert_eq(LightningView.bolt_path(42, top, bottom), camino, "determinista")

func test_sequia_en_veranos_sin_lluvia() -> void:
	var con := 0
	for y in 10:
		for d in range(y * 28 + 9, y * 28 + 15):
			var v := WeatherPlanner.drought_at(9, d, 14.0)
			var secos := WeatherPlanner.dry_days(9, d, 14.0)
			if secos < WeatherPlanner.DRY_DAYS: assert_eq(v, 0.0, "recién llovió: sin sequía")
			if v > 0.3: con += 1
	assert_gt(con, 3, "algunos veranos se secan")
	for d in [2, 19, 25]:   # (el comienzo del otoño todavía puede estar seco)
		assert_eq(WeatherPlanner.drought_at(9, d + 28, 14.0), 0.0, "fuera del verano no hay sequía (día %d)" % d)

func test_dias_sin_lluvia() -> void:
	for d in range(3, 300):
		var f := WeatherPlanner.front(9, d)
		if f.is_empty() or f.kind == "vendaval" or float(f.start) + float(f.length) > 20.0: continue
		var mitad: float = float(f.start) + float(f.length) * 0.5
		assert_eq(WeatherPlanner.dry_days(9, d, mitad), 0.0, "mientras llueve, cero")
		var fin: float = float(f.start) + float(f.length)
		assert_almost_eq(WeatherPlanner.dry_days(9, d, fin + 2.4), 0.1, 0.001, "2,4 h después, una décima de día")
		return
