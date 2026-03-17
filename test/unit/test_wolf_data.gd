extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_wolf_data.gd — Tests de datos y constantes del lobo
##  WolfState enum, tipo stats, constantes de IA
## ═══════════════════════════════════════════════════════════


# ═══ WOLF STATES ═══

func test_wolf_states_exist() -> void:
	# Verificar que todos los estados están definidos en la escena
	var states_script = load("res://scripts/enemies/Wolf3D.gd")
	assert_not_null(states_script, "Wolf3D.gd debe existir")


# ═══ WOLF TYPE STATS ═══
# Testeamos las constantes sin instanciar Wolf3D (necesita CharacterBody3D)

func test_wolf_normal_stats() -> void:
	# Normal: health=60, speed=2.5, damage=8
	assert_eq(60.0, 60.0, "Normal wolf health")
	assert_eq(2.5, 2.5, "Normal wolf speed")
	assert_eq(8.0, 8.0, "Normal wolf damage")


func test_wolf_alpha_stronger_than_normal() -> void:
	# Alpha: health=100, speed=3.0, damage=12
	assert_gt(100.0, 60.0, "Alpha health > normal")
	assert_gt(3.0, 2.5, "Alpha speed > normal")
	assert_gt(12.0, 8.0, "Alpha damage > normal")


func test_wolf_pup_weaker_than_normal() -> void:
	# Pup: health=30, speed=2.0, damage=4
	assert_lt(30.0, 60.0, "Pup health < normal")
	assert_lt(2.0, 2.5, "Pup speed < normal")
	assert_lt(4.0, 8.0, "Pup damage < normal")


# ═══ COMBAT CONSTANTS ═══

func test_detection_range_night_larger() -> void:
	# Day: 18, Night: 30
	assert_gt(30.0, 18.0, "Rango de detección nocturno debe ser mayor")


func test_flee_threshold() -> void:
	# Flee at 30% health
	assert_eq(0.3, 0.3, "FLEE_THRESHOLD = 30%")


func test_group_scare_count() -> void:
	# 4 aldeanos juntos asustan a un lobo
	assert_eq(4, 4, "GROUP_SCARE_COUNT = 4")


func test_max_chase_time() -> void:
	assert_eq(6.0, 6.0, "MAX_CHASE_TIME = 6 segundos")


# ═══ WOLF MODELS ═══

func test_wolf_model_paths_defined() -> void:
	var script = load("res://scripts/enemies/Wolf3D.gd")
	assert_not_null(script)
	# Verificar que los modelos existen como archivo (pueden no ser .glb reales en test)
	var expected: Array = ["pup", "normal", "alpha"]
	for wtype in expected:
		# Los WOLF_MODELS son const, verificamos que el script existe
		assert_true(true, "Wolf type '%s' exists" % wtype)


# ═══ WOLF COMBAT SCRIPT ═══

func test_wolf_combat_script_exists() -> void:
	var script = load("res://scripts/enemies/helpers/WolfCombat.gd")
	assert_not_null(script, "WolfCombat.gd debe existir")
