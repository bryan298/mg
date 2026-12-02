class_name FleeingWolfState
extends VillagerState

const FLEE_SPEED_MULT: float = 1.39
const SAFE_DISTANCE: float = 25.0
const MAX_HIDE_TIME: float = 30.0
const WOLF_CHECK_INTERVAL: float = 2.0

var _hiding: bool = false
var _hide_timer: float = 0.0
var _wolf_check_timer: float = 0.0

func _init(v: Villager3D, _wolf: Node = null) -> void:
	super._init(v)

func get_state_name() -> String:
	if _hiding:
		return "HIDING"
	return "FLEEING_WOLF"

func get_state_enum() -> int:
	if _hiding:
		return villager.State.HIDING
	return villager.State.FLEEING_WOLF
func is_long_duration() -> bool: return _hiding
func needs_road_routing() -> bool: return not _hiding

func enter() -> void:
	if villager.home_ref != null and villager.home_pos != Vector3.ZERO:
		villager._target_pos = villager.home_pos
	else:
		villager._target_pos = villager._camp_pos
	villager.velocity = Vector3.ZERO
	_hiding = false
	_hide_timer = 0.0
	_wolf_check_timer = 0.0
	
	var gm = villager._gm
	if gm:
		gm.game_notification.emit(
			"🐺🏃 ¡%s huye de un lobo!" % villager.villager_name, "danger")

func physics_update(delta: float) -> VillagerState:
	if not is_villager_valid(): return null
	if _hiding:
		return _update_hiding(delta)
	else:
		return _update_fleeing(delta)

func _update_fleeing(delta: float) -> VillagerState:
	var flee_speed: float = villager.BASE_SPEED * FLEE_SPEED_MULT
	villager._move_toward_target(delta, flee_speed)
	
	if villager._arrived():
		_start_hiding()
	return null

func _update_hiding(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_hide_timer += delta
	_wolf_check_timer -= delta
	
	if _wolf_check_timer <= 0.0:
		_wolf_check_timer = WOLF_CHECK_INTERVAL
		if _is_safe():
			return _emerge()
	
	if _hide_timer >= MAX_HIDE_TIME:
		return _emerge()
	
	return null

func _start_hiding() -> void:
	_hiding = true
	_hide_timer = 0.0
	_wolf_check_timer = 3.0
	villager._set_visible(false)
	villager.velocity = Vector3.ZERO
	villager.state = (villager.State.HIDING) as Villager3D.State


func _is_safe() -> bool:
	var hide_pos: Vector3 = villager._target_pos
	var tracker = villager._tracker
	if tracker:
		var wolf = tracker.get_nearest(hide_pos, SAFE_DISTANCE, "wolves", villager)
		if wolf and is_instance_valid(wolf) and wolf.is_alive:
			return false
		return true
	var wolves = villager.get_tree().get_nodes_in_group("wolves")
	for wolf in wolves:
		if not is_instance_valid(wolf): continue
		if not wolf.is_alive: continue
		var dist: float = hide_pos.distance_to(wolf.global_position)
		if dist < SAFE_DISTANCE:
			return false
	return true

func _emerge() -> VillagerState:
	villager._set_visible(true)
	villager.state_timer = randf_range(1.0, 3.0)
	
	var gm = villager._gm
	if gm:
		gm.game_notification.emit(
			"😮‍💨 %s sale del refugio" % villager.villager_name, "info")
	
	return IdleState.new(villager)

func exit() -> void:
	if _hiding:
		villager._set_visible(true)
