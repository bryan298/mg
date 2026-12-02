extends GutTest
## Defensas contra la Crecida (FloodDefense): diques y pilotes.

func test_el_dique_protege_lo_que_tiene_cerca() -> void:
	var diques := [Vector3(100, 0, 100)]
	assert_eq(FloodDefense.dike_bonus(Vector3(110, 0, 100), diques), FloodDefense.DIKE_HEIGHT, "a 10 m")
	assert_eq(FloodDefense.dike_bonus(Vector3(100, 0, 124), diques), FloodDefense.DIKE_HEIGHT, "justo en el borde")
	assert_eq(FloodDefense.dike_bonus(Vector3(100, 0, 130), diques), 0.0, "a 30 m ya no")
	assert_eq(FloodDefense.dike_bonus(Vector3(100, 0, 100), []), 0.0, "sin diques, nada")

func test_dos_diques_no_se_suman() -> void:
	var diques := [Vector3(0, 0, 0), Vector3(5, 0, 0)]
	assert_eq(FloodDefense.dike_bonus(Vector3(2, 0, 0), diques), FloodDefense.DIKE_HEIGHT,
		"el agua pasa por encima del muro más alto, no de la suma")

func test_altura_que_ve_el_mar() -> void:
	assert_eq(FloodDefense.effective_height(0.4, 0.0, 0.0), 0.4)
	assert_almost_eq(FloodDefense.effective_height(0.4, FloodDefense.STILT_HEIGHT, 0.0), 1.6, 0.001)
	assert_almost_eq(FloodDefense.effective_height(0.4, FloodDefense.STILT_HEIGHT, FloodDefense.DIKE_HEIGHT), 3.1, 0.001)

func test_que_se_puede_levantar() -> void:
	assert_true(FloodDefense.can_have_stilts("house", false))
	assert_true(FloodDefense.can_have_stilts("granary", false))
	assert_false(FloodDefense.can_have_stilts("dock", true), "lo costero ya es del agua")
	assert_false(FloodDefense.can_have_stilts("road", false))
	assert_false(FloodDefense.can_have_stilts("dike", true))

func test_el_dique_esta_en_el_catalogo() -> void:
	var d: Dictionary = BuildingData3D.CATALOG.get("dike", {})
	assert_false(d.is_empty())
	assert_true(d.get("is_coastal", false), "va en la orilla")
	assert_eq(int(d.cost.get("stone", 0)), 30)
