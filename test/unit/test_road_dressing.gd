extends GutTest
## Lo que viste un camino (RoadDressing, 10-dic): los módulos de Gemini por nivel, sus props, las matas de la
## orilla (pedido del usuario), siempre lo mismo para el mismo camino, y uno solo en el cruce.

func _road(nivel: int, largo := 30.0, id := 5, piedra := 0) -> Dictionary:
	return {"id": id, "puntos": Roads.curve([Vector3(0, 0, 0), Vector3(largo, 0, 0)]),
		"tramos": [{"a": 0.0, "b": largo, "nivel": nivel, "meta": nivel, "trabajo": 0.0, "piedra": piedra, "mejora": piedra > 0}]}

func _of(list: Array, prefix: String) -> Array:
	return list.filter(func(it): return String(it.m).begins_with(prefix))

func test_planeado_no_lleva_nada() -> void:
	assert_eq(RoadDressing.items(_road(-1), 0), [])

func test_cada_nivel_su_superficie_y_sus_bordes() -> void:
	var dirt := RoadDressing.items(_road(0), 0)
	assert_gt(_of(dirt, "tierra_").size(), 0, "tierra: rodadas (y a veces lajas o tablones)")
	assert_eq(_of(dirt, "cordon").size() + _of(dirt, "grava_borde").size(), 0, "sin bordes")
	var gravel := RoadDressing.items(_road(1), 0)
	assert_gt(_of(gravel, "grava_lecho_3d").size(), 0)
	assert_eq(_of(gravel, "grava_borde_piedras").size() % 2, 0, "las piedras, de los dos lados")
	var paved := RoadDressing.items(_road(2), 0)
	assert_gt(_of(paved, "empedrado_parche").size(), 0)
	assert_gt(_of(paved, "cordon_adoquin_3d").size(), 0)
	var lamps := _of(paved, "farol_camino").size()
	assert_true(lamps >= 1 and lamps <= 2, "30 m de empedrado: uno o dos faroles (cada 20 m, según el azar del tramo)")

func test_la_superficie_cubre_el_tramo_sin_huecos() -> void:
	for lvl in 3:
		var surf := RoadDressing.items(_road(lvl, 31.0), 0).filter(func(it): return RoadDressing.is_surface(String(it.m)) and String(it.m) != "alcantarilla_camino")
		var ss: Array = surf.map(func(it): return float(it.s))
		ss.sort()
		for i in range(1, ss.size()): assert_lte(float(ss[i]) - float(ss[i - 1]), float(RoadDressing.STEP_SURFACE[lvl]) + 0.001, "nivel %d: pieza cada %.1f m como mucho" % [lvl, RoadDressing.STEP_SURFACE[lvl]])
		assert_lte(float(ss[0]), float(RoadDressing.STEP_SURFACE[lvl]), "empieza en la punta")
		for it in surf: assert_lt(float(it.y), 0.0, "hundida en el terreno: la gente no se hunde en ella")

func test_las_matas_van_en_la_orilla_y_no_son_de_bayas() -> void:
	var plants := RoadDressing.items(_road(0, 50.0), 0).filter(func(it): return bool(it.get("planta", false)))
	assert_gt(plants.size(), 20, "50 m de tierra: unas 40 matas entre los dos lados")
	for it in plants:
		assert_gte(absf(float(it.lado)), Roads.HALF + 0.3, "afuera del camino")
		assert_lte(absf(float(it.lado)), Roads.HALF + 0.35 + RoadDressing.BUSH_SPREAD + 0.001)
		assert_false(String(it.m).contains("bayas"), "ninguna mata de bayas: no se juntan")
	var paved := RoadDressing.items(_road(2, 50.0), 0).filter(func(it): return bool(it.get("planta", false)))
	assert_lt(paved.size(), plants.size(), "el empedrado, de pueblo: menos")

func test_siempre_lo_mismo_para_el_mismo_camino() -> void:
	assert_eq(RoadDressing.items(_road(1, 40.0, 9), 0), RoadDressing.items(_road(1, 40.0, 9), 0))
	assert_ne(RoadDressing.items(_road(1, 40.0, 9), 0), RoadDressing.items(_road(1, 40.0, 10), 0), "otro camino, otro azar")

func test_en_el_cruce_una_sola_superficie() -> void:
	assert_true(RoadDressing.surface_wins(2, 7, 0, 3), "el empedrado pasa por encima de la tierra")
	assert_false(RoadDressing.surface_wins(0, 3, 2, 7))
	assert_true(RoadDressing.surface_wins(1, 3, 1, 7), "entre iguales, el de id menor")
	assert_false(RoadDressing.surface_wins(1, 7, 1, 3))
	assert_true(RoadDressing.surface_wins(0, 7, -1, 3), "el otro, planeado: no cuenta")

func test_la_mejora_espera_con_su_material() -> void:
	assert_eq(RoadDressing.heap_items(_road(0), 0), [], "sin piedra traída, nada")
	var to_gravel := RoadDressing.heap_items(_road(0, 30.0, 5, 2), 0)
	assert_eq(to_gravel.map(func(it): return it.m), ["saco_grava", "cubo_grava"], "a grava: los sacos y el cubo")
	var to_paved := RoadDressing.heap_items(_road(1, 30.0, 5, 3), 0)
	assert_eq(to_paved.map(func(it): return it.m), ["pila_adoquines"], "a empedrado: la pila de adoquines")

func test_los_modelos_existen() -> void:
	var names := {}
	for lvl in 3:
		for it in RoadDressing.items(_road(lvl, 120.0, 3 + lvl), 0): names[String(it.m)] = true
	for it in RoadDressing.heap_items(_road(0, 30.0, 5, 2), 0) + RoadDressing.heap_items(_road(1, 30.0, 5, 3), 0): names[String(it.m)] = true
	for m in ["poste_cruce", "bolardo_piedra", "estaca_camino"]: names[m] = true
	for m in names:
		if String(m).begins_with("veg:"):
			assert_true(ResourceLoader.exists("res://assets/ground/salmar/%s.glb" % String(m).trim_prefix("veg:")), String(m))
		else:
			assert_true(ResourceLoader.exists(RoadDressing.DIR % m), String(m))
