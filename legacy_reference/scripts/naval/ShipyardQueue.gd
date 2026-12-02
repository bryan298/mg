class_name ShipyardQueue
extends RefCounted
## Cola de construcción de barcos para un muelle.
## Gestiona hasta MAX_QUEUE barcos en cola simultáneamente.
## Los aldeanos entregan materiales al dock.stored y esta clase avanza el progreso.

const MAX_QUEUE: int = 3

## Referencia al BuildingInstance del muelle dueño de esta cola.
var dock: BuildingInstance = null
## Referencia al GameManager para notificaciones.
var _gm: Node = null

## Cada entrada: {
##   "boat_type": String,
##   "progress": float (0.0–1.0),
##   "status": "delivering" | "building" | "done",
##   "resources_needed": Dictionary,
##   "resources_delivered": Dictionary,
## }
var _queue: Array[Dictionary] = []

## Generador de IDs únicos (compartido con BoatManager).
## Se asigna desde fuera para evitar colisiones.
var _id_counter_ref: Array[int] = [0]

signal boat_built(boat_type: String, dock_building: BuildingInstance)
signal queue_changed()

func _init(dock_building: BuildingInstance, gm: Node) -> void:
	dock = dock_building
	_gm = gm

# ── API pública ──────────────────────────────────────────────────────────────

## Encola un nuevo barco. Retorna true si se añadió, false si la cola está llena
## o el tipo no es válido.
func enqueue(boat_type: String) -> bool:
	if _queue.size() >= MAX_QUEUE:
		_notify("⛔ El muelle ya tiene %d barcos en cola (máximo %d)" % [_queue.size(), MAX_QUEUE], "warning")
		return false

	if not BoatCatalog.is_valid(boat_type):
		push_error("[ShipyardQueue] Tipo de barco inválido: '%s'" % boat_type)
		return false

	var cost: Dictionary = BoatCatalog.get_boat(boat_type).get("cost", {}).duplicate()
	var entry: Dictionary = {
		"boat_type": boat_type,
		"progress": 0.0,
		"status": "delivering",
		"resources_needed": cost,
		"resources_delivered": {},
	}
	# Inicializar delivered en 0 para cada recurso requerido
	for res in cost:
		entry["resources_delivered"][res] = 0

	_queue.append(entry)
	queue_changed.emit()

	var bdata: Dictionary = BoatCatalog.get_boat(boat_type)
	_notify("🪚 %s encolado en el astillero (%d/%d)" % [
		bdata.get("name", boat_type), _queue.size(), MAX_QUEUE], "info")
	return true

## Cancela la entrada en la posición `index` de la cola.
## Devuelve los materiales ya entregados al muelle.
func cancel(index: int) -> void:
	if index < 0 or index >= _queue.size():
		return
	var entry: Dictionary = _queue[index]
	_refund_resources(entry)
	_queue.remove_at(index)
	queue_changed.emit()
	_notify("🚫 Construcción de barco cancelada", "warning")

## Avanza la cola. Llamar cada frame desde BoatManager.
## `delta` en segundos reales (sin time_scale).
func tick(delta: float) -> void:
	if _queue.is_empty():
		return

	var first: Dictionary = _queue[0]

	match first["status"]:
		"delivering":
			_tick_delivering(first)
		"building":
			_tick_building(first, delta)

# ── Helpers internos ─────────────────────────────────────────────────────────

## Revisa si todos los recursos han sido entregados al dock.stored.
## Cuando están listos, pasa el estado a "building".
func _tick_delivering(entry: Dictionary) -> void:
	var needed: Dictionary = entry["resources_needed"]
	var delivered: Dictionary = entry["resources_delivered"]
	var all_ready: bool = true

	for res in needed:
		var required: int = needed[res]
		# Tomar del dock.stored lo que haga falta para completar la entrega
		var already: int = delivered.get(res, 0)
		var remaining: int = required - already
		if remaining <= 0:
			continue

		var available_in_dock: int = dock.stored.get(res, 0)
		if available_in_dock <= 0:
			all_ready = false
			continue

		var to_take: int = mini(remaining, available_in_dock)
		dock.stored[res] = dock.stored.get(res, 0) - to_take
		delivered[res] = already + to_take

		if delivered[res] < required:
			all_ready = false

	entry["resources_delivered"] = delivered

	if all_ready:
		entry["status"] = "building"
		queue_changed.emit()
		var bname: String = BoatCatalog.get_boat(entry["boat_type"]).get("name", "Barco")
		_notify("🔨 %s — materiales completos, construcción iniciada" % bname, "success")

## Avanza el progreso de construcción y emite boat_built al terminar.
func _tick_building(entry: Dictionary, delta: float) -> void:
	var build_time: float = BoatCatalog.get_boat(entry["boat_type"]).get("build_time", 120.0)
	if build_time <= 0.0:
		build_time = 120.0
	build_time *= Saberes.shipyard_time_mult()     # Gradas de los Fareros

	entry["progress"] = minf(entry["progress"] + delta / build_time, 1.0)

	if entry["progress"] >= 1.0:
		entry["status"] = "done"
		var boat_type: String = entry["boat_type"]
		_queue.pop_front()
		queue_changed.emit()
		boat_built.emit(boat_type, dock)
		_notify("✅ %s terminado" % BoatCatalog.get_boat(boat_type).get("name", "Barco"), "success")

## Devuelve los materiales entregados al dock.stored (al cancelar).
func _refund_resources(entry: Dictionary) -> void:
	var delivered: Dictionary = entry.get("resources_delivered", {})
	for res in delivered:
		var amount: int = delivered.get(res, 0)
		if amount > 0 and dock:
			dock.stored[res] = dock.stored.get(res, 0) + amount

func _notify(msg: String, type: String) -> void:
	if _gm and _gm.has_signal("game_notification"):
		_gm.game_notification.emit(msg, type)

# ── Consultas ────────────────────────────────────────────────────────────────

func queue_size() -> int:
	return _queue.size()

func is_full() -> bool:
	return _queue.size() >= MAX_QUEUE

func is_empty() -> bool:
	return _queue.is_empty()

## Información para el HUD: copia segura de la cola actual.
func get_queue_info() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in _queue:
		result.append(entry.duplicate(true))
	return result

## Progreso del primer elemento (0.0–1.0). -1.0 si la cola está vacía.
func first_progress() -> float:
	if _queue.is_empty():
		return -1.0
	var first: Dictionary = _queue[0]
	if first["status"] == "building":
		return first["progress"]
	return 0.0

# ── Serialización ────────────────────────────────────────────────────────────

func serialize() -> Array:
	return _queue.duplicate(true)

func deserialize(data: Array) -> void:
	_queue.clear()
	for entry in data:
		_queue.append(entry.duplicate(true))
	queue_changed.emit()
