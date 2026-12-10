extends GutTest
## Los pedreros (9-dic, el usuario: "falta poner más piedras juntas"): grupos de 5 a 8 rocas, unos pocos por la isla y
## por lo menos uno a menos de 150 m del campamento. Solo en las partidas nuevas (versión 2 del reparto): una guardada
## antes se rearma con la versión 1, sin ellos, para no correr la numeración de lo cosechado ni pisar sus obras.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)

func _far_from(xf: Transform3D, centers: Array, r: float) -> bool:
	var p := Vector2(xf.origin.x, xf.origin.z)
	return centers.all(func(c): return p.distance_to(c) > r)

func test_los_pedreros_estan_juntos_y_uno_cerca_del_campamento() -> void:
	var v1 := VegetationPlanner.plan(t, 1234, false, [], 1)
	var centers := VegetationPlanner.pedreros(v1, t, 1234)   # v1 + pedreros = v2
	assert_gte(centers.size(), 3, "unos pocos por la isla (%d)" % centers.size())
	var camp := Vector2(t.spawn.x, t.spawn.z)
	var d0: float = (centers[0] as Vector2).distance_to(camp)
	assert_between(d0, VegetationPlanner.CLEAR_CAMP, VegetationPlanner.PEDRERO_NEAR_M, "el primero, fuera del claro y a menos de 150 m (%.0f m)" % d0)
	for c in centers:
		var rocks := 0
		for k in ["roca_a", "roca_b", "roca_c"]:
			for xf in v1.get(k, []):
				if Vector2(xf.origin.x, xf.origin.z).distance_to(c) <= VegetationPlanner.PEDRERO_R: rocks += 1
		assert_between(rocks, VegetationPlanner.PEDRERO_ROCKS.x, VegetationPlanner.PEDRERO_ROCKS.y, "de 5 a 8 rocas juntas (%d)" % rocks)
		for k in v1:
			if Harvest.type_of(String(k)) != "arbol": continue
			for xf in v1[k]:
				assert_gt(Vector2(xf.origin.x, xf.origin.z).distance_to(c), VegetationPlanner.PEDRERO_R + 1.0, "sin árboles adentro del pedrero")

func test_la_version_2_es_la_1_mas_los_pedreros() -> void:
	var v1 := VegetationPlanner.plan(t, 1234, false, [], 1)
	var v2 := VegetationPlanner.plan(t, 1234, false, [], 2)
	var copy := VegetationPlanner.plan(t, 1234, false, [], 1)
	var centers := VegetationPlanner.pedreros(copy, t, 1234)
	var r := VegetationPlanner.PEDRERO_R + 1.5
	for k in v1:
		var a: Array = (v1[k] as Array).filter(func(xf): return _far_from(xf, centers, r))
		var b: Array = (v2.get(k, []) as Array).filter(func(xf): return _far_from(xf, centers, r))
		assert_eq(a.size(), b.size(), "fuera de los pedreros, la isla es la misma (%s)" % k)
		if a.size() == b.size():
			for i in a.size():
				if not (a[i] as Transform3D).is_equal_approx(b[i]):
					fail_test("%s %d se movió" % [k, i])
					return
	var rocks_v1 := 0
	for k in ["roca_a", "roca_b", "roca_c"]:
		for xf in v1.get(k, []):
			if Vector2(xf.origin.x, xf.origin.z).distance_to(centers[0]) <= VegetationPlanner.PEDRERO_R: rocks_v1 += 1
	assert_lt(rocks_v1, VegetationPlanner.PEDRERO_ROCKS.x, "la versión 1 (una partida guardada antes) no tiene el pedrero")

func test_la_partida_guarda_la_version_del_reparto() -> void:
	var plan := VegetationPlanner.plan(t, 1234, false)
	var info := SaveGame.world_info(1234, t, plan)
	assert_eq(int(info.vegetacion), VegetationPlanner.VERSION, "una nueva guarda la versión de ahora")
	assert_eq(SaveGame.whole({"semilla": 1234}, "vegetacion", 1), 1, "una de antes (sin el dato) se rearma con la 1")

func test_en_todas_las_semillas_hay_uno_cerca() -> void:
	for seed in [77, 314, 4242, 751704, 898212]:
		var ti := IslandGenerator.generate(seed, 128, 8.0)
		var v := VegetationPlanner.plan(ti, seed, false, [], 1)
		var centers := VegetationPlanner.pedreros(v, ti, seed)
		var camp := Vector2(ti.spawn.x, ti.spawn.z)
		assert_false(centers.is_empty(), "semilla %d: algún pedrero" % seed)
		if centers.is_empty(): continue
		var d0: float = (centers[0] as Vector2).distance_to(camp)
		assert_lte(d0, VegetationPlanner.PEDRERO_NEAR_M, "semilla %d: el primero a menos de 150 m (%.0f m, %d pedreros)" % [seed, d0, centers.size()])
		gut.p("semilla %d: %d pedreros, el primero a %.0f m" % [seed, centers.size(), d0])

## Con las zonas de los hitos que arma el juego (LandmarkPlanner, `clear`): ningún pedrero adentro y el primero, cerca.
func test_esquiva_los_hitos() -> void:
	for seed in [77, 1234, 751704]:
		var ti := IslandGenerator.generate(seed, 128, 8.0)
		var hitos := LandmarkPlanner.plan(ti, seed)
		var clear: Array = hitos["clear"]
		var v := VegetationPlanner.plan(ti, seed, false, clear, 1)
		var centers := VegetationPlanner.pedreros(v, ti, seed, clear)
		assert_false(centers.is_empty(), "semilla %d: algún pedrero" % seed)
		if centers.is_empty(): continue
		assert_lte((centers[0] as Vector2).distance_to(Vector2(ti.spawn.x, ti.spawn.z)), VegetationPlanner.PEDRERO_NEAR_M, "semilla %d: el primero cerca, con los hitos apartados" % seed)
		for c in centers:
			assert_false(LandmarkPlanner.in_clear(clear, c), "semilla %d: ninguno en la zona de un hito" % seed)
