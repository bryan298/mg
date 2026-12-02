extends GutTest
## Lo que salió de la partida emulada del 2-dic: cupos, cultivo por defecto.

func test_con_desocupados_se_abren_lugares_primero_en_la_comida() -> void:
	var c := [
		{"type": "lumberjack", "cap": 1, "max": 2},
		{"type": "farm", "cap": 1, "max": 3},
		{"type": "forager", "cap": 1, "max": 2},
	]
	assert_eq(JobFill.plan(c, 10), [1, 2, 0] as Array[int], "granja, recolector, leñador")
	assert_eq(JobFill.plan(c, 3), [1] as Array[int], "quedan dos libres para construir")
	assert_eq(JobFill.plan(c, 2), [] as Array[int])

func test_no_toca_lo_que_fijo_el_jugador_ni_lo_lleno() -> void:
	var c := [
		{"type": "farm", "cap": 0, "max": 3, "by_player": true},
		{"type": "forager", "cap": 2, "max": 2},
		{"type": "lumberjack", "cap": 1, "max": 2},
	]
	assert_eq(JobFill.plan(c, 10), [2] as Array[int])

func test_los_naufragos_llegan_si_hay_comida_guardada() -> void:
	assert_false(SettlementSystem.arrivals_fed(50, 28, 2), "50 de comida para 30 en otoño: siguen de largo")
	assert_true(SettlementSystem.arrivals_fed(60, 8, 0), "en primavera alcanza con unos días")
	assert_false(SettlementSystem.arrivals_fed(60, 8, 3), "en invierno hace falta más")

func test_en_invierno_el_que_se_enfria_vuelve_a_casa() -> void:
	assert_true(WarmingState.should_seek(30.0, 3, true))
	assert_true(WarmingState.should_seek(39.0, 2, true), "también en otoño")
	assert_false(WarmingState.should_seek(30.0, 1, true), "en verano no")
	assert_false(WarmingState.should_seek(60.0, 3, true), "con calor sigue trabajando")
	assert_false(WarmingState.should_seek(10.0, 3, false), "sin casa no tiene adónde ir")

func test_cultivo_por_defecto() -> void:
	var seeds := {"wheat": 12, "carrot": 12, "cabbage": 8, "pumpkin": 4}
	assert_eq(CropDatabase.default_crop(seeds, 0), "carrot", "primero lo que se come directo")
	assert_eq(CropDatabase.default_crop({"wheat": 5, "pumpkin": 2}, 1), "pumpkin")
	assert_eq(CropDatabase.default_crop({"wheat": 5}, 2), "", "el trigo no se siembra en otoño")
	assert_eq(CropDatabase.default_crop({}, 0), "", "sin semillas, nada")
