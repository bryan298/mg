extends GutTest
## El reparto de la vegetación (VegetationPlanner) sobre una isla chica (128 × 8 m).

var t: TerrainData
var plan: Dictionary

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)
	plan = VegetationPlanner.plan(t, 1234, false)

func _all_of(prefixes: Array) -> Array:
	var out: Array = []
	for k in plan:
		for pre in prefixes:
			if String(k).begins_with(pre):
				out.append_array(plan[k])
	return out

func test_hay_bosque_matas_rocas_y_flores() -> void:
	assert_gt(VegetationPlanner.count(plan, "pine") + VegetationPlanner.count(plan, "oak") + VegetationPlanner.count(plan, "birch"), 500, "un bosque")
	assert_gt(VegetationPlanner.count(plan, "mata"), 20)
	assert_gt(VegetationPlanner.count(plan, "roca"), 5)
	assert_gt(VegetationPlanner.count(plan, "flores"), 20)

func test_el_claro_del_campamento_queda_libre() -> void:
	var camp := Vector2(t.spawn.x, t.spawn.z)
	for xf in _all_of(["pine", "oak", "birch", "roca", "piedra_grande", "helecho"]):
		var d := Vector2(xf.origin.x, xf.origin.z).distance_to(camp)
		assert_gt(d, VegetationPlanner.CLEAR_CAMP - 3.0, "nada alto a menos de %d m del campamento" % int(VegetationPlanner.CLEAR_CAMP))
	for xf in _all_of(["mata"]):
		assert_gt(Vector2(xf.origin.x, xf.origin.z).distance_to(camp), 18.0, "alguna mata suelta en el claro, pero no encima del fogón")

func test_los_arboles_no_van_al_agua_ni_a_la_playa_ni_a_las_pendientes() -> void:
	for xf in _all_of(["pine", "oak", "birch"]):
		var h := t.get_height(xf.origin.x, xf.origin.z)
		assert_gt(h, VegetationPlanner.BEACH_H - 0.01, "un árbol en la playa o el agua")
		assert_lt(t.slope_deg(xf.origin.x, xf.origin.z), VegetationPlanner.MAX_SLOPE_TREE + 0.5)

func test_misma_semilla_mismo_bosque() -> void:
	var p2 := VegetationPlanner.plan(t, 1234, false)
	assert_eq(VegetationPlanner.count(p2, "pine"), VegetationPlanner.count(plan, "pine"))
	assert_eq(p2.keys().size(), plan.keys().size())

func test_el_pasto_no_va_a_la_playa() -> void:
	var g := VegetationPlanner.grass_plan(t, 1234)
	assert_gt(g.size(), 1000)
	for i in range(0, g.size(), 37):
		assert_gt(t.get_height(g[i].origin.x, g[i].origin.z), VegetationPlanner.BEACH_H)
