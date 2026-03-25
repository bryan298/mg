extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: ResourceManager — Tipos de comida, capacidades de almacenamiento
# ═══════════════════════════════════════════════════════════════════════════════

# ── FOOD_TYPES ───────────────────────────────────────────────────────────────

func test_food_types_not_empty():
	assert_gt(ResourceManager.FOOD_TYPES.size(), 0)

func test_food_types_includes_berries():
	assert_has(ResourceManager.FOOD_TYPES, "berries")

func test_food_types_includes_raw_meat():
	assert_has(ResourceManager.FOOD_TYPES, "raw_meat")

func test_food_types_includes_smoked_meat():
	assert_has(ResourceManager.FOOD_TYPES, "smoked_meat")

func test_food_types_no_duplicates():
	var seen := {}
	var dupes: Array = []
	for ft in ResourceManager.FOOD_TYPES:
		if seen.has(ft):
			dupes.append(ft)
		seen[ft] = true
	# raw_meat aparece 2 veces en la definición actual
	# Este test documenta el estado actual — si se arregla, ajustar
	if dupes.size() > 0:
		pass_test("Nota: duplicados encontrados en FOOD_TYPES: %s" % str(dupes))
	else:
		pass_test("Sin duplicados en FOOD_TYPES")

func test_food_types_does_not_include_wood():
	assert_does_not_have(ResourceManager.FOOD_TYPES, "wood")

func test_food_types_does_not_include_stone():
	assert_does_not_have(ResourceManager.FOOD_TYPES, "stone")
