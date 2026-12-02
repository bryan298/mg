extends GutTest
## Reglas de colocación de parcelas (PlacementRules).

func _sq(x: float, z: float, s: float) -> Array:
	return [Vector3(x, 0, z), Vector3(x + s, 0, z), Vector3(x + s, 0, z + s), Vector3(x, 0, z + s)]

func test_area_de_un_cuadrado() -> void:
	assert_almost_eq(PlacementRules.polygon_area(_sq(0, 0, 6)), 36.0, 0.001)

func test_mono_se_detecta() -> void:
	var bow := [Vector3(0, 0, 0), Vector3(6, 0, 6), Vector3(6, 0, 0), Vector3(0, 0, 6)]
	assert_true(PlacementRules.is_self_intersecting(bow))
	assert_false(PlacementRules.is_self_intersecting(_sq(0, 0, 6)))

func test_parcela_chica_se_rechaza() -> void:
	var motivo := PlacementRules.validate_plot(null, null, null, _sq(0, 0, 3), Vector3(1, 0, 1))
	assert_string_contains(motivo, "chica")

func test_parcela_valida_sin_mundo() -> void:
	assert_eq(PlacementRules.validate_plot(null, null, null, _sq(0, 0, 8), Vector3(4, 0, 1)), "")

func test_punto_dentro_del_poligono() -> void:
	assert_true(PlacementRules.point_in_polygon(Vector3(3, 0, 3), _sq(0, 0, 6)))
	assert_false(PlacementRules.point_in_polygon(Vector3(9, 0, 3), _sq(0, 0, 6)))
