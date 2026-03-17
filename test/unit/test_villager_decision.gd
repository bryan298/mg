extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_decision.gd — Tests de lógica de decisión
##  VillagerDecision helpers, prioridades
## ═══════════════════════════════════════════════════════════


# ═══ DECISION SCRIPTS EXIST ═══

func test_decision_helper_exists() -> void:
	var script = load("res://scripts/entities/helpers/VillagerDecision.gd")
	assert_not_null(script, "VillagerDecision.gd debe existir")


func test_food_helper_exists() -> void:
	var script = load("res://scripts/entities/helpers/VillagerFood.gd")
	assert_not_null(script, "VillagerFood.gd debe existir")


func test_movement_helper_exists() -> void:
	var script = load("res://scripts/entities/helpers/VillagerMovement.gd")
	assert_not_null(script, "VillagerMovement.gd debe existir")


func test_combat_helper_exists() -> void:
	var script = load("res://scripts/entities/helpers/VillagerCombat.gd")
	assert_not_null(script, "VillagerCombat.gd debe existir")


func test_work_helper_exists() -> void:
	var script = load("res://scripts/entities/helpers/VillagerWork.gd")
	assert_not_null(script, "VillagerWork.gd debe existir")


# ═══ ALL HELPER SCRIPTS COMPILE ═══

func test_all_helpers_load_without_error() -> void:
	var helpers: Array = [
		"res://scripts/entities/helpers/VillagerDecision.gd",
		"res://scripts/entities/helpers/VillagerFood.gd",
		"res://scripts/entities/helpers/VillagerMovement.gd",
		"res://scripts/entities/helpers/VillagerCombat.gd",
		"res://scripts/entities/helpers/VillagerWork.gd",
	]
	for path in helpers:
		var script = load(path)
		assert_not_null(script, "Helper '%s' debe cargar sin error" % path)
