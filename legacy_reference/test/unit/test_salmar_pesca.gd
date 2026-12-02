extends GutTest
## Pesca (FisherState): la orilla y la pesca por estación.

## Mar al este de x = 100: tierra a la izquierda, agua a la derecha.
func _agua(x: float, _z: float) -> bool:
	return x > 100.0

func test_encuentra_la_orilla_seca_mas_cercana() -> void:
	var spot := FisherState.find_shore_spot(null, Vector3(94, 0, 50), 26.0, _agua)
	assert_false(spot.is_empty(), "hay agua a 6 m")
	assert_lt(spot.stand.x, 100.0, "se para en tierra")
	assert_gt(spot.stand.x, 96.0, "pegado a la orilla")
	assert_true(spot.water.x > 100.0)

func test_sin_agua_cerca_no_hay_lugar() -> void:
	assert_true(FisherState.find_shore_spot(null, Vector3(20, 0, 50), 26.0, _agua).is_empty())

func test_el_verano_rinde_mas_que_el_invierno() -> void:
	var verano := 0
	var invierno := 0
	for i in 100:
		var roll := float(i) / 100.0
		verano += FisherState.catch_amount(roll, 1)
		invierno += FisherState.catch_amount(roll, 3)
	assert_gt(verano, invierno * 2, "en invierno se pesca menos de la mitad")
	assert_eq(FisherState.catch_amount(0.99, 1), 3, "nunca más de 3")
	assert_eq(FisherState.catch_amount(0.0, 1), 0, "a veces no pica nada")
