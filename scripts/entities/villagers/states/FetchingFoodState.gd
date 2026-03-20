class_name FetchingFoodState
extends VillagerState

var _timeout: float = 30.0
var _ate: bool = false

func get_state_name() -> String: return "FETCHING_FOOD"
func get_state_enum() -> int: return villager.State.FETCHING_FOOD
func needs_road_routing() -> bool: return true

func exit() -> void:
	if not _ate and villager._food:  # M-15: null check
		villager._food.unreserve_home_ration()

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_timeout -= delta
	if _timeout <= 0.0:
		villager.state_timer = 5.0
		return IdleState.new(villager)
	if villager._arrived():
		villager.velocity = Vector3.ZERO
		var eat_st = villager._try_eat()
		if eat_st != null:
			_ate = true
			return eat_st
		villager.state_timer = 2.0
		return IdleState.new(villager)
	return null
