extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: VillagerNeeds3D — Traits de aldeanos
# ═══════════════════════════════════════════════════════════════════════════════

# ── Enum Traits ──────────────────────────────────────────────────────────────

func test_trait_enum_has_all_values():
	assert_eq(VillagerNeeds3D.Trait.NORMAL, 0)
	assert_eq(VillagerNeeds3D.Trait.EARLY_BIRD, 1)
	assert_eq(VillagerNeeds3D.Trait.NIGHT_OWL, 2)
	assert_eq(VillagerNeeds3D.Trait.GLUTTON, 3)
	assert_eq(VillagerNeeds3D.Trait.SOCIABLE, 4)
	assert_eq(VillagerNeeds3D.Trait.HARD_WORKER, 5)

func test_trait_count():
	var traits = VillagerNeeds3D.Trait.values()
	assert_eq(traits.size(), 6, "Debe haber exactamente 6 traits")

func test_all_traits_are_unique():
	var traits = VillagerNeeds3D.Trait.values()
	var unique := {}
	for t in traits:
		unique[t] = true
	assert_eq(unique.size(), traits.size(), "Todos los traits deben ser únicos")

func test_trait_keys():
	var keys: Array = VillagerNeeds3D.Trait.keys()
	assert_has(keys, "NORMAL")
	assert_has(keys, "EARLY_BIRD")
	assert_has(keys, "NIGHT_OWL")
	assert_has(keys, "GLUTTON")
	assert_has(keys, "SOCIABLE")
	assert_has(keys, "HARD_WORKER")
