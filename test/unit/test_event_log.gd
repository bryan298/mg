extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_event_log.gd — Tests del sistema de log de eventos
## ═══════════════════════════════════════════════════════════

var _log: Node


func before_each() -> void:
	var LogScript = load("res://scripts/autoload/EventLog.gd")
	_log = autofree(Node.new())
	_log.set_script(LogScript)
	add_child(_log)
	await wait_physics_frames(1)


# ═══ REGISTRO DE EVENTOS ═══

func test_log_event_stores_entry() -> void:
	_log.log_event("Un aldeano recolectó berries", "success")
	var events: Array = _log.get_all()
	assert_eq(events.size(), 1, "Debería haber 1 evento")
	assert_eq(events[0]["message"], "Un aldeano recolectó berries")
	assert_eq(events[0]["category"], "success")


func test_log_event_default_category_is_info() -> void:
	_log.log_event("Algo pasó")
	var events: Array = _log.get_all()
	assert_eq(events[0]["category"], "info", "Categoría default debe ser 'info'")


func test_log_event_emits_signal() -> void:
	watch_signals(_log)
	_log.log_event("Test signal", "warning")
	assert_signal_emitted(_log, "event_logged")


# ═══ LÍMITE DE EVENTOS ═══

func test_max_events_limit() -> void:
	# MAX_EVENTS = 200
	for i in range(250):
		_log.log_event("Evento %d" % i)
	var all_events: Array = _log.get_all()
	assert_eq(all_events.size(), 200, "Debe limitar a MAX_EVENTS=200")
	# El primer evento debería ser el #50 (los primeros 50 se descartaron)
	assert_eq(all_events[0]["message"], "Evento 50",
		"Los eventos más viejos deben descartarse primero")


# ═══ FILTRADO ═══

func test_get_recent() -> void:
	for i in range(10):
		_log.log_event("Evento %d" % i)
	var recent: Array = _log.get_recent(3)
	assert_eq(recent.size(), 3, "Debería retornar 3 eventos recientes")
	assert_eq(recent[2]["message"], "Evento 9", "Último evento debería ser Evento 9")


func test_get_by_category() -> void:
	_log.log_event("Info 1", "info")
	_log.log_event("Warning 1", "warning")
	_log.log_event("Info 2", "info")
	_log.log_event("Danger 1", "danger")
	_log.log_event("Warning 2", "warning")

	var warnings: Array = _log.get_by_category("warning")
	assert_eq(warnings.size(), 2, "Debería haber 2 warnings")
	assert_eq(warnings[0]["message"], "Warning 1")
	assert_eq(warnings[1]["message"], "Warning 2")


func test_get_by_category_with_limit() -> void:
	for i in range(10):
		_log.log_event("Success %d" % i, "success")
	var limited: Array = _log.get_by_category("success", 3)
	assert_eq(limited.size(), 3, "Debería limitar a 3 resultados")


# ═══ CLEAR ═══

func test_clear_removes_all() -> void:
	_log.log_event("Evento 1")
	_log.log_event("Evento 2")
	_log.clear()
	assert_eq(_log.get_all().size(), 0, "clear() debe vaciar todo")


# ═══ FORMATO ═══

func test_format_entry() -> void:
	var entry: Dictionary = {"day": 5, "hour": 14, "message": "Un lobo atacó"}
	var formatted: String = _log.format_entry(entry)
	assert_eq(formatted, "[D5 14:00] Un lobo atacó", "Formato: [D5 14:00] mensaje")


func test_format_entry_defaults() -> void:
	var entry: Dictionary = {"message": "Sin datos"}
	var formatted: String = _log.format_entry(entry)
	assert_eq(formatted, "[D1 09:00] Sin datos", "Defaults: día 1, hora 9")


# ═══ COLORES ═══

func test_category_colors() -> void:
	# Verificar que los colores están definidos correctamente
	var success_color: Color = EventLog.category_color("success")
	assert_gt(success_color.g, success_color.r, "Success debería ser más verde que rojo")

	var danger_color: Color = EventLog.category_color("danger")
	assert_gt(danger_color.r, danger_color.g, "Danger debería ser más rojo que verde")

	var warning_color: Color = EventLog.category_color("warning")
	assert_gt(warning_color.r, warning_color.b, "Warning debería ser más rojo/amarillo que azul")


# ═══ SERIALIZACIÓN ═══

func test_serialize_limits_to_50() -> void:
	for i in range(100):
		_log.log_event("Evento %d" % i)
	var serialized: Array = _log.serialize()
	assert_eq(serialized.size(), 50, "Serialización solo debe guardar 50 eventos")


func test_deserialize_restores_events() -> void:
	var saved_data: Array = [
		{"message": "Salvado 1", "category": "info", "day": 1, "hour": 10},
		{"message": "Salvado 2", "category": "danger", "day": 2, "hour": 15},
	]
	_log.deserialize(saved_data)
	var all_events: Array = _log.get_all()
	assert_eq(all_events.size(), 2, "Debería restaurar 2 eventos")
	assert_eq(all_events[0]["message"], "Salvado 1")
	assert_eq(all_events[1]["category"], "danger")


func test_serialize_deserialize_roundtrip() -> void:
	_log.log_event("Roundtrip 1", "success")
	_log.log_event("Roundtrip 2", "warning")
	var saved: Array = _log.serialize()
	_log.clear()
	_log.deserialize(saved)
	var restored: Array = _log.get_all()
	assert_eq(restored.size(), 2, "Roundtrip debería preservar 2 eventos")
	assert_eq(restored[0]["message"], "Roundtrip 1")
	assert_eq(restored[1]["message"], "Roundtrip 2")


# ═══ CATEGORÍAS VÁLIDAS ═══

func test_all_valid_categories_defined() -> void:
	var expected: Array = ["info", "warning", "danger", "success", "death", "build", "season"]
	for cat in expected:
		assert_has(_log.CATEGORIES, cat, "Categoría '%s' debe existir" % cat)
