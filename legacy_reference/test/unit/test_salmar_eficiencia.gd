extends GutTest
## Eficiencia de trabajo (WorkEfficiency): estado × oficio × herramientas.

func test_descansado_sano_y_sin_experiencia_trabaja_a_ritmo_normal() -> void:
	assert_almost_eq(WorkEfficiency.combine(WorkEfficiency.needs_factor(90, 100, false, 80), 1.0, false), 1.0, 0.001)

func test_las_herramientas_y_el_oficio_suman() -> void:
	# +20 % de oficio y +25 % de herramientas = 1,5
	assert_almost_eq(WorkEfficiency.combine(1.0, 1.2, true), 1.5, 0.001)

func test_cansado_enfermo_y_con_hambre_rinde_menos_pero_no_cero() -> void:
	var f := WorkEfficiency.needs_factor(10, 30, true, 10)
	assert_lt(f, 0.4)
	assert_almost_eq(WorkEfficiency.combine(f, 1.0, false), WorkEfficiency.MIN_EFFICIENCY, 0.001, "piso de 0,4")

func test_quien_usa_herramientas() -> void:
	assert_true(WorkEfficiency.uses_tools("lumberjack"))
	assert_true(WorkEfficiency.uses_tools("builder"))
	assert_false(WorkEfficiency.uses_tools("forager"), "el recolector junta a mano")
	assert_false(WorkEfficiency.uses_tools("idle"))

func test_desgaste_diario() -> void:
	assert_eq(WorkEfficiency.daily_wear(0), 0)
	assert_eq(WorkEfficiency.daily_wear(1), 1)
	assert_eq(WorkEfficiency.daily_wear(12), 1)
	assert_eq(WorkEfficiency.daily_wear(13), 2)
