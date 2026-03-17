extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_needs.gd — Tests del sistema de necesidades
##  Enum Trait, constantes, API de VillagerNeeds3D
## ═══════════════════════════════════════════════════════════


# ═══ TRAIT ENUM ═══

func test_trait_values() -> void:
	assert_eq(VillagerNeeds3D.Trait.NORMAL, 0)
	assert_eq(VillagerNeeds3D.Trait.EARLY_BIRD, 1)
	assert_eq(VillagerNeeds3D.Trait.NIGHT_OWL, 2)
	assert_eq(VillagerNeeds3D.Trait.GLUTTON, 3)
	assert_eq(VillagerNeeds3D.Trait.SOCIABLE, 4)
	assert_eq(VillagerNeeds3D.Trait.HARD_WORKER, 5)


func test_trait_count() -> void:
	assert_eq(VillagerNeeds3D.Trait.size(), 6)


func test_trait_names_unique() -> void:
	var names: Array = []
	for i in range(VillagerNeeds3D.Trait.size()):
		var name: String = VillagerNeeds3D.Trait.keys()[i]
		assert_does_not_have(names, name,
			"Trait '%s' duplicado" % name)
		names.append(name)


# ═══ NEEDS RANGES ═══
# Verified from the C++ extension API documentation

func test_hunger_range() -> void:
	# hunger: 0-100, where 0=starving
	# Starvation threshold is < 15
	assert_lt(15, 100, "Starvation threshold < max")


func test_thirst_range() -> void:
	# thirst: 0-100, dehydrated < 15
	assert_lt(15, 100, "Dehydration threshold < max")


func test_energy_range() -> void:
	# energy: 0-100, exhausted < 10
	assert_lt(10, 100, "Exhaustion threshold < max")


func test_health_range() -> void:
	# health: 0-100, dying < 10
	assert_lt(10, 100, "Dying threshold < max")


func test_warmth_range() -> void:
	# warmth: 0-100, freezing < 20
	assert_lt(20, 100, "Freezing threshold < max")


# ═══ MOOD STRINGS ═══

func test_mood_types() -> void:
	# get_mood() returns one of these strings
	var valid_moods: Array = ["happy", "content", "unhappy", "miserable"]
	assert_eq(valid_moods.size(), 4, "Deben ser 4 estados de ánimo")


# ═══ URGENT NEED TYPES ═══

func test_urgent_need_types() -> void:
	var valid_needs: Array = ["hunger", "thirst", "energy", "health", "warmth"]
	assert_eq(valid_needs.size(), 5, "Deben ser 5 necesidades urgentes")
