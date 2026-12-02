extends GutTest
## Pronóstico de invierno y nacimientos en hambruna (WinterForecast).

func test_en_otono_avisa_si_no_alcanza() -> void:
	# 20 personas × 1,3 × 7 días = 182 comidas
	assert_eq(WinterForecast.meals_needed(20, WinterForecast.AUTUMN, 15), 182)
	var msg := WinterForecast.message(100, 20, WinterForecast.AUTUMN, 15)
	assert_string_contains(msg, "faltan ~82")
	assert_string_contains(msg, "Quedan 7 días de otoño")

func test_con_la_despensa_llena_no_molesta() -> void:
	assert_eq(WinterForecast.message(500, 20, WinterForecast.AUTUMN, 15), "")

func test_en_primavera_y_verano_no_avisa() -> void:
	assert_eq(WinterForecast.message(0, 20, 0, 3), "")
	assert_eq(WinterForecast.message(0, 20, 1, 10), "")

func test_en_invierno_cuenta_solo_los_dias_que_quedan() -> void:
	# Día 26 = quinto día del invierno (22–28): quedan 3 días
	assert_eq(WinterForecast.meals_needed(10, WinterForecast.WINTER, 26), 39)

func test_no_hay_hijos_en_hambruna() -> void:
	assert_false(WinterForecast.births_allowed(20, 10), "2 comidas por cabeza: no")
	assert_true(WinterForecast.births_allowed(60, 10), "6 por cabeza = 5 días: sí")
	assert_true(WinterForecast.births_allowed(0, 0), "sin gente no hay nada que frenar")
