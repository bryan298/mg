extends GutTest
## El color de cada triángulo del terreno (TerrainPalette): la regla que da el estilo de
## las referencias de la fase 0.

func _c(h: float, slope: float, forest := 0.0, cliff := 0.0, patch := 0.0, dry := 0.0) -> Color:
	return TerrainPalette.face_color(h, slope, forest, cliff, 1.6, patch, dry, 0.5)

func _near(a: Color, b: Color, tol := 0.06) -> bool:
	return absf(a.r - b.r) < tol and absf(a.g - b.g) < tol and absf(a.b - b.b) < tol

func test_arena_franja_mojada_y_fondo() -> void:
	assert_true(_near(_c(1.0, 5.0), TerrainPalette.SAND), "arena sobre el agua")
	assert_true(_near(_c(0.2, 5.0), TerrainPalette.SAND_WET), "franja mojada en la línea del agua")
	assert_true(_near(_c(-0.5, 5.0), TerrainPalette.SEABED_SHALLOW, 0.1), "fondo arenoso en lo bajo")

func test_roca_en_acantilados_y_paredes_pasto_en_laderas() -> void:
	assert_true(_c(8.0, 35.0, 0.0, 0.8).g < 0.62 and absf(_c(8.0, 35.0, 0.0, 0.8).r - _c(8.0, 35.0, 0.0, 0.8).b) < 0.08, "la cara de un acantilado es roca gris")
	var ladera := _c(8.0, 35.0)
	assert_gt(ladera.g, ladera.b + 0.1, "una ladera fuerte fuera de un acantilado sigue verde")
	var pared := _c(8.0, 60.0)
	assert_lt(absf(pared.r - pared.b), 0.08, "una pared a pique fuera de un acantilado es roca")

func test_manchas_secas_y_bosque() -> void:
	assert_true(_near(_c(6.0, 5.0, 0.0, 0.0, 0.0, 0.6), TerrainPalette.DRY_OCHRE), "mancha ocre donde el ruido seco es alto")
	var bosque := _c(6.0, 5.0, 0.9)
	var prado := _c(6.0, 5.0, 0.0)
	assert_lt(bosque.g, prado.g, "el suelo del bosque es más oscuro")
