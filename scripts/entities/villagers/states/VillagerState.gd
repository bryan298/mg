class_name VillagerState
extends RefCounted

var villager: Villager3D
var _services: Node = null

func _init(v: Villager3D) -> void:
	villager = v

var services: Node:
	get:
		if _services == null:
			_services = Engine.get_singleton("Services") if Engine.has_singleton("Services") else null
			if _services == null and is_instance_valid(villager):
				_services = villager.get_node_or_null("/root/Services")
		return _services

func is_villager_valid() -> bool:
	return is_instance_valid(villager) and villager.is_alive

func is_schedule_protected() -> bool: return true

func is_long_duration() -> bool: return false

func needs_road_routing() -> bool: return false

# ── B3: Timeout configurable por estado para stuck detection ──
func get_stuck_timeout() -> float: return 240.0

var _bm_cache: Node = null
func get_bm() -> Node:
	if _bm_cache != null and not is_instance_valid(_bm_cache):
		_bm_cache = null
	if _bm_cache == null:
		var svc = services
		if svc and svc.building_manager:
			_bm_cache = svc.building_manager
		elif is_instance_valid(villager):
			_bm_cache = villager.get_node_or_null("/root/Main/BuildingManager")
	return _bm_cache

var _alarm_cache: Node = null
func get_alarm() -> Node:
	if _alarm_cache != null and not is_instance_valid(_alarm_cache):
		_alarm_cache = null
	if _alarm_cache == null:
		var svc = services
		if svc and "alarm_system" in svc and svc.alarm_system:
			_alarm_cache = svc.alarm_system
		elif is_instance_valid(villager):
			_alarm_cache = villager.get_node_or_null("/root/Main/AlarmSystem")
	return _alarm_cache

func enter() -> void:
	pass

func physics_update(_delta: float) -> VillagerState:
	return null

func exit() -> void:
	pass

func get_state_name() -> String:
	return "BaseState"

func get_state_enum() -> int:
	return villager.State.IDLE

# ── Helpers disponibles para todos los estados ───────────────────────────

func get_efficiency() -> float:
	"""Eficiencia de trabajo: estado × oficio × herramientas (WorkEfficiency)."""
	return WorkEfficiency.of(villager, _efficiency_skill())

## Oficio con el que se mide la eficiencia de este estado (el del aldeano; la obra usa
## "builder" porque construye cualquiera).
func _efficiency_skill() -> String:
	return villager.job

func notify(msg: String, type: String = "info") -> void:
	"""Envía una notificación al GameManager. Manejo seguro si _gm no existe."""
	var gm = villager._gm
	if gm and gm.has_signal("game_notification"):
		gm.game_notification.emit(msg, type)

func walk_toward(delta: float, timer: float, timeout: float,
		on_arrive: Callable, on_timeout: Callable) -> float:
	"""Mueve al aldeano hacia _target_pos, incrementa el timer y ejecuta callbacks.
	Retorna el nuevo valor del timer (0.0 al llegar o timeout).
	Pausa el timer si el aldeano está descansando por agotamiento.
	Uso:
	  _walk_timer = walk_toward(delta, _walk_timer, WALK_TIMEOUT,
	      func(): phase = Phase.NEXT_A,
	      func(): phase = Phase.NEXT_B)
	"""
	villager._move_toward_target(delta, villager.BASE_SPEED)
	# Pausar timer si el aldeano está descansando en el lugar por agotamiento
	if not villager._is_resting_in_place:
		timer += delta

	if villager._arrived():
		on_arrive.call()
		return 0.0

	if timer > timeout:
		on_timeout.call()
		return 0.0

	return timer
