extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_state.gd — Tests de la state machine base
##  VillagerState.gd, categorías, helpers
## ═══════════════════════════════════════════════════════════


# ═══ BASE STATE DEFAULTS ═══
# No podemos instanciar VillagerState directamente porque necesita un Villager3D,
# así que testeamos las propiedades estáticas y helpers que no dependen de instancia.

func test_state_files_exist() -> void:
	# Verificar que todos los estados esperados existen como clases
	var expected_states: Array = [
		"IdleState", "WanderingState", "SleepingState", "EatingState",
		"WaterState", "GatheringState", "DepositingState", "ConstructionState",
		"LumberjackState", "ForagerState", "FarmerState", "MinerState",
		"WatchmanState", "MilitiaState", "FleeingWolfState", "SocializingState",
		"ExhaustedState", "RestingSitState", "WalkingHomeState",
		"HomelessRestingState", "FetchingFoodState", "FetchingHomeState",
	]
	# Intentar cargar cada script para verificar que compila
	for state_name in expected_states:
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var script = load(path)
		assert_not_null(script, "Estado '%s' debe existir en %s" % [state_name, path])


func test_villager_needs_trait_enum() -> void:
	# Verificar que los traits existen y tienen los valores correctos
	assert_eq(VillagerNeeds3D.Trait.NORMAL, 0)
	assert_eq(VillagerNeeds3D.Trait.EARLY_BIRD, 1)
	assert_eq(VillagerNeeds3D.Trait.NIGHT_OWL, 2)
	assert_eq(VillagerNeeds3D.Trait.GLUTTON, 3)
	assert_eq(VillagerNeeds3D.Trait.SOCIABLE, 4)
	assert_eq(VillagerNeeds3D.Trait.HARD_WORKER, 5)


func test_trait_count() -> void:
	# Si se agrega un nuevo trait, este test falla y recuerda actualizar los tests
	assert_eq(VillagerNeeds3D.Trait.size(), 6,
		"Deberían ser 6 traits. Si agregaste uno nuevo, actualiza los tests.")


# ═══ WATCHMAN POSITION — Regression for floating vigía on save/load ═══

func test_watchman_uses_absolute_y_not_additive() -> void:
	"""Bug: el vigía flotaba cada vez más alto al recargar partida.
	Causa: Y += _tower_top_y sumaba a posición ya elevada.
	Fix: usar Y = base_y + _tower_top_y (absoluto desde terreno)."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/WatchmanState.gd")
	# NO debe tener Y += _tower_top_y (acumulativo)
	assert_false(script_text.contains("position.y += _tower_top_y"),
		"NO debe usar Y += (acumulativo) — debe usar Y = base + tower")
	# Debe tener Y = base_y + _tower_top_y (absoluto)
	assert_true(script_text.contains("base_y + _tower_top_y"),
		"Debe usar Y = base_y + _tower_top_y (absoluto desde terreno)")


func test_watchman_enter_uses_terrain_height() -> void:
	"""enter() debe calcular _original_y desde el terreno, no de la posición actual."""
	var script_text: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/states/WatchmanState.gd")
	assert_true(script_text.contains("get_height"),
		"enter() debe usar get_height para calcular _original_y del terreno")
