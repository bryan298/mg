extends GutTest
## Regiones de la isla e influencia (SALMAR_GUERRA.md, fase 1).

func test_semillas_separadas_empezando_en_el_campamento() -> void:
	var land := PackedVector2Array()
	for x in range(0, 401, 20):
		for z in range(0, 401, 20):
			land.append(Vector2(x, z))
	var seeds := IslandRegions.pick_seeds(land, Vector2(200, 200), 7, 105.0)
	assert_eq(seeds[0], Vector2(200, 200), "la primera es la del campamento")
	assert_gt(seeds.size(), 3)
	assert_lte(seeds.size(), 7)
	for i in seeds.size():
		for j in range(i + 1, seeds.size()):
			assert_gte(seeds[i].distance_to(seeds[j]), 105.0, "ninguna región demasiado chica")

func test_region_mas_cercana() -> void:
	var seeds := PackedVector2Array([Vector2(0, 0), Vector2(100, 0)])
	assert_eq(IslandRegions.nearest(seeds, Vector2(10, 5)), 0)
	assert_eq(IslandRegions.nearest(seeds, Vector2(80, 0)), 1)
	assert_eq(IslandRegions.nearest(PackedVector2Array(), Vector2.ZERO), -1)

func test_solo_la_tierra_unida_al_campamento() -> void:
	# 5×5: tierra en la columna 0-1 (isla) y una celda suelta en (4,4) (un cayo)
	var n := 5
	var land := PackedByteArray(); land.resize(n * n)
	for z in n:
		land[z * n + 0] = 1
		land[z * n + 1] = 1
	land[4 * n + 4] = 1
	var keep := IslandRegions.flood_connected(land, n, 0, 0)
	assert_eq(keep.size(), 10, "las dos columnas, no el cayo")
	assert_false(keep.has(4 * n + 4))
	var desde_agua := IslandRegions.flood_connected(land, n, 3, 0)
	assert_eq(desde_agua.size(), 10, "si arranca en el agua, va a la tierra más cercana")

func test_que_distingue_a_cada_region() -> void:
	assert_eq(IslandRegions.classify({"coast_share": 0.5, "height_mean": 9.0}, 6.0), "costa")
	assert_eq(IslandRegions.classify({"coast_share": 0.1, "height_mean": 9.0}, 6.0), "piedra")
	assert_eq(IslandRegions.classify({"coast_share": 0.1, "height_mean": 3.0, "forest_mean": 0.2}, 6.0), "bosque")
	assert_eq(IslandRegions.classify({"coast_share": 0.1, "height_mean": 3.0, "forest_mean": 0.0}, 6.0), "fertil")

func test_influencia_y_reclamos() -> void:
	assert_eq(IslandRegions.daily_influence(0, 0, 1), 1.0)
	assert_eq(IslandRegions.daily_influence(2, 3, 3), 1.0 + 2 + 3 + 1.0, "nivel, faros y regiones suman")
	assert_eq(IslandRegions.claim_cost("libre"), 60)
	assert_eq(IslandRegions.claim_cost("rival"), 120, "la de un señor cuesta el doble")
	assert_eq(IslandRegions.claim_problem("libre", 70, true), "")
	assert_string_contains(IslandRegions.claim_problem("libre", 30, true), "Falta influencia")
	assert_string_contains(IslandRegions.claim_problem("libre", 999, false), "tocar")
	assert_string_contains(IslandRegions.claim_problem("player", 999, true), "Ya es")

func test_sin_regiones_se_construye_como_antes() -> void:
	assert_true(IslandRegions.can_build_at("house", Vector3(1, 0, 1)))

func test_reclamar_y_guardar() -> void:
	var reg := IslandRegions.new()
	add_child_autofree(reg)
	reg._seeds = PackedVector2Array([Vector2(0, 0), Vector2(200, 0), Vector2(400, 0)])
	reg.regions = [
		{"id": 0, "name": "A", "kind": "fertil", "seed": Vector2(0, 0), "owner": "player", "area": 1},
		{"id": 1, "name": "B", "kind": "bosque", "seed": Vector2(200, 0), "owner": "libre", "area": 1},
		{"id": 2, "name": "C", "kind": "costa", "seed": Vector2(400, 0), "owner": "libre", "area": 1},
	]
	reg._link(0, 1); reg._link(1, 2)
	reg._ready_done = true
	reg.influence = 70
	assert_string_contains(reg.claim(2), "tocar", "la del fondo no toca a Salmar")
	assert_eq(reg.claim(1), "")
	assert_eq(reg.regions[1].owner, "player")
	assert_eq(reg.influence, 10.0)
	assert_true(reg.adjacent_to_player(2), "ahora la del fondo sí toca")
	assert_false(IslandRegions.can_build_at("house", Vector3(400, 0, 0)), "en tierra ajena no se construye")
	assert_true(IslandRegions.can_build_at("road", Vector3(400, 0, 0)), "los caminos sí")
	var copia := IslandRegions.new()
	add_child_autofree(copia)
	copia.regions = reg.regions.duplicate(true)
	for r in copia.regions: r.owner = "libre"
	copia.deserialize(reg.serialize())
	assert_eq(copia.regions[1].owner, "player")
	assert_eq(copia.influence, 10.0)

func test_nombres_sin_repetir() -> void:
	var used := {}
	var nombres := []
	for i in 5: nombres.append(IslandRegions.region_name("costa", used))
	assert_eq(nombres.slice(0, 3), ["La Caleta", "Playa de los Restos", "Las Salinas Viejas"])
	for i in nombres.size():
		for j in range(i + 1, nombres.size()):
			assert_ne(nombres[i], nombres[j], "dos regiones no se llaman igual")

func test_vecinas_de_cualquier_dueno() -> void:
	var reg := IslandRegions.new()
	add_child_autofree(reg)
	reg.regions = [{"id": 0, "owner": "player"}, {"id": 1, "owner": "libre"}, {"id": 2, "owner": "rival"}]
	reg._link(0, 1); reg._link(1, 2)
	assert_true(reg.adjacent_to(1, "rival"))
	assert_true(reg.adjacent_to(1, "player"))
	assert_false(reg.adjacent_to(0, "rival"))
	assert_eq(reg.owned_by("rival"), [2])
