extends Node
## ═══════════════════════════════════════════════════════════
##  EventLog.gd — Singleton autoload: registro centralizado de eventos
##  Almacena historial con timestamp, categoría y mensaje.
##  Emite señal para que el HUD muestre notificaciones en tiempo real.
## ═══════════════════════════════════════════════════════════

signal event_logged(entry: Dictionary)

const MAX_EVENTS: int = 200
const CATEGORIES: Array[String] = ["info", "warning", "danger", "success", "death", "build", "season"]

var _events: Array[Dictionary] = []
var _gm: Node = null


func _ready() -> void:
	await get_tree().process_frame
	# PERF-A2 fix: was triple get_node_or_null in one line
	var svc = get_node_or_null("/root/Services")
	_gm = svc.game_manager if svc and svc.game_manager else get_node_or_null("/root/GameManager3D")


func log_event(message: String, category: String = "info") -> void:
	"""Registrar un evento en el historial y notificar al HUD."""
	var entry: Dictionary = {
		"message": message,
		"category": category,
		"day": _get_day(),
		"hour": _get_hour(),
		"timestamp": Time.get_ticks_msec(),
	}
	_events.append(entry)
	
	# Limitar tamaño
	if _events.size() > MAX_EVENTS:
		_events = _events.slice(_events.size() - MAX_EVENTS)
	
	# Notificar al HUD (compatibilidad con sistema actual de notificaciones)
	event_logged.emit(entry)
	
	# También emitir la señal legacy del GameManager para compatibilidad
	var gm = _gm
	if gm:
		gm.game_notification.emit(message, category)


func get_recent(count: int = 50) -> Array[Dictionary]:
	"""Obtener los últimos N eventos."""
	var start: int = maxi(0, _events.size() - count)
	return _events.slice(start)


func get_all() -> Array[Dictionary]:
	return _events


func get_by_category(category: String, count: int = 20) -> Array[Dictionary]:
	"""Filtrar eventos por categoría."""
	var filtered: Array[Dictionary] = []
	for i in range(_events.size() - 1, -1, -1):
		if _events[i]["category"] == category:
			filtered.append(_events[i])
			if filtered.size() >= count:
				break
	filtered.reverse()
	return filtered


func clear() -> void:
	_events.clear()


# ═══ Serialización (para Save/Load) ═══

func serialize() -> Array:
	"""Exportar últimos 50 eventos para guardar partida."""
	var recent: Array[Dictionary] = get_recent(50)
	var result: Array = []
	for e in recent:
		result.append({
			"message": e["message"],
			"category": e["category"],
			"day": e["day"],
			"hour": e["hour"],
		})
	return result


func deserialize(data: Array) -> void:
	"""Restaurar eventos desde partida cargada."""
	_events.clear()
	for e in data:
		_events.append({
			"message": e.get("message", ""),
			"category": e.get("category", "info"),
			"day": e.get("day", 1),
			"hour": e.get("hour", 9),
			"timestamp": Time.get_ticks_msec(),
		})


# ═══ Helpers ═══

func _get_day() -> int:
	return _gm.day if _gm else 1

func _get_hour() -> int:
	return int(_gm.hour) if _gm else 9


# ═══ Formato para mostrar en UI ═══

func format_entry(entry: Dictionary) -> String:
	"""Formatear un evento para display: [D1 09:00] Mensaje"""
	return "[D%d %02d:00] %s" % [entry.get("day", 1), entry.get("hour", 9), entry.get("message", "")]


static func category_color(category: String) -> Color:
	"""Color del texto según categoría."""
	match category:
		"success": return Color(0.4, 0.9, 0.4)
		"danger", "death": return Color(0.95, 0.3, 0.3)
		"warning": return Color(0.95, 0.75, 0.2)
		"build": return Color(0.5, 0.8, 1.0)
		"season": return Color(0.7, 0.9, 0.5)
		_: return Color(0.85, 0.85, 0.78)
