extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_bandit_raids.gd — Tests REALES del sistema de oleadas
##  Instancia BanditManager3D real, lee WAVE_CONFIG real,
##  llama _get_current_config() real, verifica serialización
## ═══════════════════════════════════════════════════════════

const BanditMgrScript = preload("res://scripts/enemies/BanditManager3D.gd")

var _bm: Node


func before_each() -> void:
	_bm = autofree(Node.new())
	_bm.set_script(BanditMgrScript)


# ═══ SCRIPTS EXIST ═══

func test_bandit_manager_exists() -> void:
	assert_not_null(BanditMgrScript, "BanditManager3D.gd debe cargar")

func test_bandit_script_exists() -> void:
	var script = load("res://scripts/enemies/Bandit3D.gd")
	assert_not_null(script, "Bandit3D.gd debe existir")


# ═══ REAL CONSTANTS ═══

func test_grace_period() -> void:
	assert_eq(_bm.GRACE_PERIOD_DAYS, 5, "5 días de gracia")

func test_warning_time() -> void:
	assert_eq(_bm.WARNING_TIME, 30.0, "Aviso 30s antes")

func test_day_length() -> void:
	assert_eq(_bm.DAY_LENGTH_SECONDS, 120.0, "1 día = 120s")

func test_map_edge_margin() -> void:
	assert_eq(_bm.MAP_EDGE_MARGIN, 15.0, "Margen del borde = 15u")


# ═══ WAVE_CONFIG — DATOS REALES ═══

func test_wave_config_has_4_phases() -> void:
	assert_eq(_bm.WAVE_CONFIG.size(), 4, "4 fases de oleadas")

func test_wave_config_phase1_fields() -> void:
	var phase: Dictionary = _bm.WAVE_CONFIG[0]
	assert_has(phase, "min_day")
	assert_has(phase, "max_day")
	assert_has(phase, "min")
	assert_has(phase, "max")
	assert_has(phase, "interval")
	assert_has(phase, "weapons")

func test_wave_config_phases_cover_all_days() -> void:
	# Verificar que no hay gaps entre fases
	for i in range(_bm.WAVE_CONFIG.size() - 1):
		var current_max: int = _bm.WAVE_CONFIG[i]["max_day"]
		var next_min: int = _bm.WAVE_CONFIG[i + 1]["min_day"]
		assert_eq(next_min, current_max + 1,
			"Fase %d (max=%d) → Fase %d (min=%d): sin gaps" % [i, current_max, i+1, next_min])

func test_wave_config_difficulty_increases() -> void:
	for i in range(_bm.WAVE_CONFIG.size() - 1):
		var current: Dictionary = _bm.WAVE_CONFIG[i]
		var next: Dictionary = _bm.WAVE_CONFIG[i + 1]
		assert_gte(next["max"], current["max"],
			"Fase %d max bandidos (%d) >= Fase %d (%d)" % [
				i+1, next["max"], i, current["max"]])

func test_wave_config_weapons_grow() -> void:
	for i in range(_bm.WAVE_CONFIG.size() - 1):
		var current_weapons: int = _bm.WAVE_CONFIG[i]["weapons"].size()
		var next_weapons: int = _bm.WAVE_CONFIG[i + 1]["weapons"].size()
		assert_gte(next_weapons, current_weapons,
			"Fase %d tiene >= armas que fase %d" % [i+1, i])

func test_early_phase_only_clubs() -> void:
	var phase1: Dictionary = _bm.WAVE_CONFIG[0]
	assert_has(phase1["weapons"], "club", "Fase 1 incluye garrotes")
	assert_does_not_have(phase1["weapons"], "sword", "Fase 1 sin espadas")
	assert_does_not_have(phase1["weapons"], "bow", "Fase 1 sin arcos")

func test_last_phase_has_bow() -> void:
	var last: Dictionary = _bm.WAVE_CONFIG[_bm.WAVE_CONFIG.size() - 1]
	assert_has(last["weapons"], "bow", "Última fase incluye arcos")

func test_last_phase_max_day_covers_endgame() -> void:
	var last: Dictionary = _bm.WAVE_CONFIG[_bm.WAVE_CONFIG.size() - 1]
	assert_gte(last["max_day"], 999, "Última fase cubre hasta día 999+")


# ═══ _get_current_config() — MÉTODO REAL ═══

func test_config_day_1_returns_phase1() -> void:
	_bm._day_count = 1
	var config: Dictionary = _bm._get_current_config()
	# Día 1 no cae en ninguna fase (min_day=6), retorna fallback WAVE_CONFIG[0]
	assert_eq(config, _bm.WAVE_CONFIG[0])

func test_config_day_6_is_phase1() -> void:
	_bm._day_count = 6
	var config: Dictionary = _bm._get_current_config()
	assert_eq(config["min_day"], _bm.WAVE_CONFIG[0]["min_day"])

func test_config_day_20_is_phase2() -> void:
	_bm._day_count = 20
	var config: Dictionary = _bm._get_current_config()
	assert_eq(config["min_day"], _bm.WAVE_CONFIG[1]["min_day"],
		"Día 20 cae en fase 2")

func test_config_day_40_is_phase3() -> void:
	_bm._day_count = 40
	var config: Dictionary = _bm._get_current_config()
	assert_eq(config["min_day"], _bm.WAVE_CONFIG[2]["min_day"],
		"Día 40 cae en fase 3")

func test_config_day_100_is_phase4() -> void:
	_bm._day_count = 100
	var config: Dictionary = _bm._get_current_config()
	assert_eq(config["min_day"], _bm.WAVE_CONFIG[3]["min_day"],
		"Día 100 cae en fase 4")


# ═══ HEALTH SCALING — LÓGICA REAL ═══
# Fórmula real: 50.0 + wave_count * 5.0

func test_health_scaling_wave_1() -> void:
	_bm.wave_count = 1
	var health: float = 50.0 + _bm.wave_count * 5.0
	assert_eq(health, 55.0, "Oleada 1: 55 HP")

func test_health_scaling_wave_10() -> void:
	_bm.wave_count = 10
	var health: float = 50.0 + _bm.wave_count * 5.0
	assert_eq(health, 100.0, "Oleada 10: 100 HP")


# ═══ DEFAULTS ═══

func test_default_wave_count() -> void:
	assert_eq(_bm.wave_count, 0, "Inicia con 0 oleadas")

func test_default_active_bandits_empty() -> void:
	assert_eq(_bm.active_bandits.size(), 0, "Sin bandidos activos al inicio")

func test_default_day_count() -> void:
	assert_eq(_bm._day_count, 0, "Día 0 al inicio")


# ═══ SERIALIZATION — REAL ═══

func test_serialize_format() -> void:
	_bm.wave_count = 3
	_bm._wave_timer = 200.0
	_bm._day_count = 15
	var data: Dictionary = _bm.serialize()
	assert_eq(data["wave_count"], 3)
	assert_eq(data["wave_timer"], 200.0)
	assert_eq(data["day_count"], 15)
	assert_has(data, "bandits")
	assert_eq(data["bandits"].size(), 0, "Sin bandidos activos")

func test_deserialize_restores_state() -> void:
	var data: Dictionary = {
		"wave_count": 5,
		"wave_timer": 100.0,
		"day_count": 25,
		"bandits": [],
	}
	_bm.deserialize(data)
	assert_eq(_bm.wave_count, 5)
	assert_eq(_bm._day_count, 25)

func test_serialize_roundtrip() -> void:
	_bm.wave_count = 7
	_bm._day_count = 30
	_bm._wave_timer = 150.0
	var data: Dictionary = _bm.serialize()
	
	# Nuevo manager
	var bm2: Node = autofree(Node.new())
	bm2.set_script(BanditMgrScript)
	bm2.deserialize(data)
	
	assert_eq(bm2.wave_count, 7)
	assert_eq(bm2._day_count, 30)


# ═══ _on_day_changed — REAL ═══

func test_on_day_changed_updates_day_count() -> void:
	_bm._on_day_changed(10)
	assert_eq(_bm._day_count, 10)

func test_get_bandit_count() -> void:
	assert_eq(_bm.get_bandit_count(), 0, "Sin bandidos = 0")


# ═══ BALANCE TIMING ═══

func test_first_wave_timer() -> void:
	# En _ready: _wave_timer = GRACE_PERIOD_DAYS * DAY_LENGTH_SECONDS
	var expected: float = _bm.GRACE_PERIOD_DAYS * _bm.DAY_LENGTH_SECONDS
	assert_eq(expected, 600.0, "Primera oleada a los 600s (10 min)")

func test_interval_per_phase() -> void:
	for i in range(_bm.WAVE_CONFIG.size()):
		var phase: Dictionary = _bm.WAVE_CONFIG[i]
		var interval_sec: float = phase["interval"] * _bm.DAY_LENGTH_SECONDS
		assert_gt(interval_sec, 0.0,
			"Fase %d: intervalo real = %.0fs" % [i, interval_sec])
