extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_alarm_system.gd — Tests REALES del sistema de alarma
##  Instancia AlarmSystem real, verifica API, serialización
## ═══════════════════════════════════════════════════════════

var _alarm: Node


func before_each() -> void:
	var Script = load("res://scripts/combat/AlarmSystem.gd")
	_alarm = autofree(Node.new())
	_alarm.set_script(Script)
	add_child(_alarm)
	await wait_physics_frames(1)


# ═══ DEFAULTS — REAL ═══

func test_alarm_inactive_by_default() -> void:
	assert_false(_alarm.is_alarm_active)

func test_threats_empty_by_default() -> void:
	assert_eq(_alarm.threats.size(), 0)

func test_timer_zero_by_default() -> void:
	assert_eq(_alarm._alarm_timer, 0.0)


# ═══ REAL CONSTANTS ═══

func test_scan_interval() -> void:
	assert_eq(_alarm.SCAN_INTERVAL, 1.0,
		"Escanea cada 1s")

func test_auto_detect_range() -> void:
	assert_eq(_alarm.AUTO_DETECT_RANGE, 35.0,
		"Detección automática a 35u")

func test_clear_delay() -> void:
	assert_eq(_alarm.CLEAR_DELAY, 8.0,
		"8s de gracia antes de desactivar")

func test_manual_alarm_key() -> void:
	assert_eq(_alarm.MANUAL_ALARM_KEY, KEY_B,
		"Tecla B para alarma manual")


# ═══ THREAT API — REAL ═══

func test_get_threat_count_empty() -> void:
	assert_eq(_alarm.get_threat_count(), 0)

func test_get_militia_count_without_vm() -> void:
	assert_eq(_alarm.get_militia_count(), 0)

func test_get_militia_slots_without_bm() -> void:
	assert_eq(_alarm.get_militia_slots(), 0)


# ═══ SERIALIZATION — REAL ═══

func test_serialize_format() -> void:
	var data: Dictionary = _alarm.serialize()
	assert_has(data, "is_alarm_active")
	assert_has(data, "alarm_timer")

func test_serialize_values() -> void:
	_alarm.is_alarm_active = true
	_alarm._alarm_timer = 5.0
	var data: Dictionary = _alarm.serialize()
	assert_eq(data["is_alarm_active"], true)
	assert_eq(data["alarm_timer"], 5.0)


func test_deserialize_resets_alarm() -> void:
	_alarm.is_alarm_active = true
	_alarm._alarm_timer = 10.0
	_alarm.deserialize({"is_alarm_active": true, "alarm_timer": 10.0})
	# Deserialize SIEMPRE resetea la alarma (para evitar bugs al cargar)
	assert_false(_alarm.is_alarm_active, "Alarma se resetea al deserializar")
	assert_eq(_alarm._alarm_timer, 0.0)
	assert_eq(_alarm.threats.size(), 0)


func test_deserialize_with_empty_dict() -> void:
	_alarm.is_alarm_active = true
	_alarm.deserialize({})
	assert_false(_alarm.is_alarm_active, "Dict vacío → reset")


func test_serialize_roundtrip_always_resets() -> void:
	_alarm.is_alarm_active = true
	_alarm._alarm_timer = 7.0
	var data: Dictionary = _alarm.serialize()
	_alarm.deserialize(data)
	assert_false(_alarm.is_alarm_active, "Roundtrip siempre resetea")
	assert_eq(_alarm._alarm_timer, 0.0)


# ═══ DETECT RANGE VS BUILDING RANGE — REAL ═══

func test_auto_detect_covers_watchtower_range() -> void:
	# Si hay watchtower con detection_range=25, la alarma debe detectar más lejos
	var tower_range: int = BuildingData3D.CATALOG["watchtower"].get("provides", {}).get("detection_range", 0)
	assert_gt(_alarm.AUTO_DETECT_RANGE, float(tower_range),
		"Auto-detect (%d) > watchtower range (%d)" % [
			int(_alarm.AUTO_DETECT_RANGE), tower_range])


# ═══ CLEAR DELAY SANITY — REAL ═══

func test_clear_delay_positive() -> void:
	assert_gt(_alarm.CLEAR_DELAY, 0.0, "Clear delay debe ser positivo")

func test_clear_delay_not_too_long() -> void:
	assert_lte(_alarm.CLEAR_DELAY, 30.0,
		"Clear delay no debería ser > 30s (frustrante)")

func test_scan_interval_positive() -> void:
	assert_gt(_alarm.SCAN_INTERVAL, 0.0, "Scan interval debe ser positivo")

func test_scan_interval_not_too_slow() -> void:
	assert_lte(_alarm.SCAN_INTERVAL, 5.0,
		"Scan interval no debería ser > 5s (peligroso)")
