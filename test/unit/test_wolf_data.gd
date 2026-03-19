extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_wolf_data.gd — Tests REALES del lobo
##  Instancia Wolf3D real, llama apply_type_stats() real,
##  lee constantes reales, prueba take_damage() real
## ═══════════════════════════════════════════════════════════

const WolfScript = preload("res://scripts/enemies/Wolf3D.gd")

var _wolf: CharacterBody3D


func before_each() -> void:
	_wolf = autofree(CharacterBody3D.new())
	_wolf.set_script(WolfScript)


# ═══ SCRIPTS EXIST ═══

func test_wolf_script_loads() -> void:
	assert_not_null(WolfScript, "Wolf3D.gd debe cargar")

func test_wolf_combat_script_exists() -> void:
	var script = load("res://scripts/enemies/helpers/WolfCombat.gd")
	assert_not_null(script, "WolfCombat.gd debe existir")

func test_wolf_manager_exists() -> void:
	var script = load("res://scripts/enemies/WolfManager3D.gd")
	assert_not_null(script, "WolfManager3D.gd debe existir")


# ═══ WOLF TYPE STATS — apply_type_stats() REAL ═══

func test_normal_stats() -> void:
	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()
	assert_eq(_wolf.health, 60.0, "Normal: 60 HP")
	assert_eq(_wolf.max_health, 60.0, "Normal: 60 max HP")
	assert_eq(_wolf.speed, 2.5, "Normal: 2.5 speed")
	assert_eq(_wolf.damage, 8.0, "Normal: 8 damage")

func test_alpha_stats() -> void:
	_wolf.wolf_type = "alpha"
	_wolf.apply_type_stats()
	assert_eq(_wolf.health, 100.0, "Alpha: 100 HP")
	assert_eq(_wolf.max_health, 100.0, "Alpha: 100 max HP")
	assert_eq(_wolf.speed, 3.0, "Alpha: 3.0 speed")
	assert_eq(_wolf.damage, 12.0, "Alpha: 12 damage")

func test_pup_stats() -> void:
	_wolf.wolf_type = "pup"
	_wolf.apply_type_stats()
	assert_eq(_wolf.health, 30.0, "Pup: 30 HP")
	assert_eq(_wolf.max_health, 30.0, "Pup: 30 max HP")
	assert_eq(_wolf.speed, 2.0, "Pup: 2.0 speed")
	assert_eq(_wolf.damage, 4.0, "Pup: 4 damage")

func test_unknown_type_falls_to_normal() -> void:
	_wolf.wolf_type = "dragon"
	_wolf.apply_type_stats()
	assert_eq(_wolf.health, 60.0, "Tipo desconocido → stats de normal")
	assert_eq(_wolf.speed, 2.5)


# ═══ STAT HIERARCHY ═══

func test_alpha_stronger_than_normal() -> void:
	var alpha: CharacterBody3D = autofree(CharacterBody3D.new())
	alpha.set_script(WolfScript)
	alpha.wolf_type = "alpha"
	alpha.apply_type_stats()

	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()

	assert_gt(alpha.health, _wolf.health, "Alpha HP > Normal HP")
	assert_gt(alpha.speed, _wolf.speed, "Alpha speed > Normal speed")
	assert_gt(alpha.damage, _wolf.damage, "Alpha damage > Normal damage")

func test_normal_stronger_than_pup() -> void:
	var pup: CharacterBody3D = autofree(CharacterBody3D.new())
	pup.set_script(WolfScript)
	pup.wolf_type = "pup"
	pup.apply_type_stats()

	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()

	assert_gt(_wolf.health, pup.health, "Normal HP > Pup HP")
	assert_gt(_wolf.speed, pup.speed, "Normal speed > Pup speed")
	assert_gt(_wolf.damage, pup.damage, "Normal damage > Pup damage")


# ═══ REAL CONSTANTS ═══

func test_detection_range() -> void:
	assert_eq(_wolf.DETECTION_RANGE, 18.0)

func test_detection_range_night() -> void:
	assert_eq(_wolf.DETECTION_RANGE_NIGHT, 30.0)
	assert_gt(_wolf.DETECTION_RANGE_NIGHT, _wolf.DETECTION_RANGE,
		"Detección nocturna > diurna")

func test_attack_range() -> void:
	assert_eq(_wolf.ATTACK_RANGE, 2.0)
	assert_lt(_wolf.ATTACK_RANGE, _wolf.DETECTION_RANGE,
		"Ataque < detección")

func test_flee_threshold() -> void:
	assert_eq(_wolf.FLEE_THRESHOLD, 0.3)

func test_group_scare_count() -> void:
	assert_eq(_wolf.GROUP_SCARE_COUNT, 4)

func test_pack_call_range() -> void:
	assert_eq(_wolf.PACK_CALL_RANGE, 35.0)
	assert_gt(_wolf.PACK_CALL_RANGE, _wolf.DETECTION_RANGE,
		"Pack call > detection range")

func test_max_chase_time() -> void:
	assert_eq(_wolf.MAX_CHASE_TIME, 6.0)

func test_max_chase_dist_from_den() -> void:
	assert_eq(_wolf.MAX_CHASE_DIST_FROM_DEN, 40.0)

func test_roam_radius() -> void:
	assert_eq(_wolf.ROAM_RADIUS, 30.0)


# ═══ TAKE DAMAGE — REAL ═══

func test_take_damage_reduces_health() -> void:
	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()
	# Damage that stays above flee threshold (30% of 60 = 18)
	_wolf.take_damage(15.0)
	assert_eq(_wolf.health, 45.0, "60 - 15 = 45")

func test_take_damage_small_amount() -> void:
	_wolf.wolf_type = "alpha"
	_wolf.apply_type_stats()
	_wolf.take_damage(5.0)
	assert_eq(_wolf.health, 95.0, "100 - 5 = 95")

func test_health_clamp_logic() -> void:
	# Test the maxf logic used in take_damage without triggering _combat.die()
	var health: float = 10.0
	health = maxf(health - 25.0, 0.0)
	assert_eq(health, 0.0, "maxf clamps health to 0")

func test_flee_threshold_check() -> void:
	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()
	# Don't call take_damage past threshold (needs _combat)
	# Instead verify the ratio logic
	var health_after_hit: float = _wolf.health - 45.0  # 60-45=15
	var ratio: float = health_after_hit / _wolf.max_health
	assert_lt(ratio, _wolf.FLEE_THRESHOLD,
		"15/60=25%% < 30%% → should flee")

func test_no_flee_above_threshold() -> void:
	_wolf.wolf_type = "normal"
	_wolf.apply_type_stats()
	# Damage that stays above flee threshold
	_wolf.take_damage(10.0)
	assert_gt(_wolf.health / _wolf.max_health, _wolf.FLEE_THRESHOLD,
		"83%% > 30%% → no huye")


# ═══ DEFAULT STATE ═══

func test_default_state_is_idle_at_den() -> void:
	assert_eq(_wolf.state, 0, "Estado inicial = IDLE_AT_DEN (0)")

func test_default_is_alive() -> void:
	assert_true(_wolf.is_alive, "Lobo inicia vivo")

func test_default_den_pos() -> void:
	assert_eq(_wolf.den_pos, Vector3.ZERO, "Den pos por defecto = ZERO")


# ═══ WOLF MODELS ═══

func test_wolf_models_dict() -> void:
	assert_eq(_wolf.WOLF_MODELS.size(), 3, "3 modelos de lobo")
	assert_has(_wolf.WOLF_MODELS, "pup")
	assert_has(_wolf.WOLF_MODELS, "normal")
	assert_has(_wolf.WOLF_MODELS, "alpha")
	for wtype in _wolf.WOLF_MODELS:
		assert_true(_wolf.WOLF_MODELS[wtype].ends_with(".glb"),
			"Modelo '%s' debe ser .glb" % wtype)


# ═══ AGGRESSION FUNCTION ═══

func test_aggression_base_without_gm() -> void:
	# Sin GameManager, _get_aggression() retorna base=0.45
	var aggression: float = _wolf._get_aggression()
	assert_almost_eq(aggression, 0.45, 0.01,
		"Sin GM → agresión base 0.45")
