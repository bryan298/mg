extends GutTest
## Leña para el invierno (HeatingSystem) y su pronóstico (WinterForecast).

func test_solo_se_quema_en_otono_e_invierno() -> void:
	assert_eq(HeatingSystem.wood_per_day("house", 0), 0, "primavera")
	assert_eq(HeatingSystem.wood_per_day("house", 1), 0, "verano")
	assert_eq(HeatingSystem.wood_per_day("house", 2), 1, "otoño")
	assert_eq(HeatingSystem.wood_per_day("house", 3), 3, "invierno")
	assert_eq(HeatingSystem.wood_per_day("hut", 3), 2, "la choza es chica")
	assert_eq(HeatingSystem.wood_per_day("granary", 3), 0, "un granero no se calienta")

func test_quema_lo_que_hay_y_dice_cuanto_falto() -> void:
	var stored := {"wood": 5}
	assert_eq(HeatingSystem.burn(stored, 3), 0, "alcanzó")
	assert_eq(stored.wood, 2)
	assert_eq(HeatingSystem.burn(stored, 3), 1, "faltó 1: casa fría")
	assert_eq(stored.wood, 0)
	assert_eq(HeatingSystem.burn({}, 2), 2, "sin leña, falta todo")

func test_pronostico_de_lena() -> void:
	# 10 personas = 3 casas × 3 por día × 7 días = 63
	assert_eq(WinterForecast.firewood_needed(10, 2, 15), 63)
	assert_string_contains(WinterForecast.firewood_message(20, 10, 2, 15), "~63")
	assert_eq(WinterForecast.firewood_message(100, 10, 2, 15), "")
	assert_eq(WinterForecast.firewood_message(0, 10, 3, 24), "", "en invierno avisa la casa fría, no el pronóstico")
