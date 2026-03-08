class_name FetchingFoodState
extends VillagerState

var _timeout: float = 30.0

func get_state_name() -> String: return "FETCHING_FOOD"

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_timeout -= delta
	if _timeout <= 0.0:
		villager.state_timer = 5.0
		return IdleState.new(villager)
	elif villager._arrived():
		villager._try_eat()
	return null
