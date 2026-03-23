class_name FetchingFoodState
extends VillagerState

var _timeout: float = 30.0
var _ate: bool = false

func get_state_name() -> String: return "FETCHING_FOOD"
func get_state_enum() -> int: return villager.State.FETCHING_FOOD
func needs_road_routing() -> bool: return true

func exit() -> void:
	if not _ate and villager._food:
		villager._food.unreserve_home_ration()
		if villager.AI_DEBUG:
			pass # print("[🍽️ %s] FETCH_FOOD exit sin comer → unreserve ration" % villager.villager_name)

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_timeout -= delta
	if _timeout <= 0.0:
		if villager.AI_DEBUG:
			pass # print("[🍽️ %s] FETCH_FOOD timeout (H:%.0f) → IDLE" % [
				# villager.villager_name, villager.needs.hunger])
		villager.state_timer = 5.0
		return IdleState.new(villager)
	if villager._arrived():
		villager.velocity = Vector3.ZERO
		var eat_st = villager._try_eat()
		if eat_st != null:
			_ate = true
			if villager.AI_DEBUG:
				pass # print("[🍽️ %s] Llegó y comió (H:%.0f)" % [
					# villager.villager_name, villager.needs.hunger])
			return eat_st
		if villager.AI_DEBUG:
			pass # print("[🍽️ %s] Llegó pero NO HAY COMIDA (H:%.0f) → IDLE" % [
				# villager.villager_name, villager.needs.hunger])
		villager.state_timer = 2.0
		return IdleState.new(villager)
	return null
