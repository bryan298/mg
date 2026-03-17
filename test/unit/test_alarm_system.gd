extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_alarm_system.gd — Tests del sistema de alarma
##  Activación, configuración, serialización
## ═══════════════════════════════════════════════════════════

var _alarm: Node


func before_each() -> void:
	var Script = load("res://scripts/combat/AlarmSystem.gd")
	_alarm = autofree(Node.new())
	_alarm.set_script(Script)
	add_child(_alarm)
	await wait_physics_frames(1)


# ═══ DEFAULTS ═══

func test_alarm_inactive_by_default() -> void:
	assert_false(_alarm.is_alarm_active)


func test_threats_empty_by_default() -> void:
	assert_eq(_alarm.threats.size(), 0)


# ═══ CONSTANTS ═══

func test_scan_interval() -> void:
	assert_eq(_alarm.SCAN_INTERVAL, 1.0)


func test_auto_detect_range() -> void:
	assert_eq(_alarm.AUTO_DETECT_RANGE, 35.0)


func test_clear_delay() -> void:
	assert_eq(_alarm.CLEAR_DELAY, 8.0)


func test_manual_alarm_key_is_b() -> void:
	assert_eq(_alarm.MANUAL_ALARM_KEY, KEY_B)


# ═══ SERIALIZATION ═══

func test_serialize() -> void:
	_alarm.is_alarm_active = true
	_alarm._alarm_timer = 5.0
	var data: Dictionary = _alarm.serialize()
	assert_eq(data["is_alarm_active"], true)
	assert_eq(data["alarm_timer"], 5.0)


func test_deserialize_always_resets() -> void:
	_alarm.is_alarm_active = true
	_alarm._alarm_timer = 10.0
	_alarm.threats.append(null)  # Simular

	_alarm.deserialize({"is_alarm_active": true, "alarm_timer": 10.0})

	# Al deserializar, la alarma se RESETEA (se re-evalúa con scan)
	assert_false(_alarm.is_alarm_active, "Alarma debe resetearse al cargar")
	assert_eq(_alarm._alarm_timer, 0.0)
	assert_eq(_alarm.threats.size(), 0)


# ═══ API ═══

func test_get_threat_count_empty() -> void:
	assert_eq(_alarm.get_threat_count(), 0)


func test_get_militia_count_without_vm() -> void:
	assert_eq(_alarm.get_militia_count(), 0)


func test_get_militia_slots_without_bm() -> void:
	assert_eq(_alarm.get_militia_slots(), 0)
