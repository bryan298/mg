class_name WanderingState
extends VillagerState

func get_state_name() -> String: return "WANDERING"
func get_state_enum() -> int: return villager.State.WANDERING
func is_schedule_protected() -> bool: return false
func needs_road_routing() -> bool: return true

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if villager._arrived() or villager.state_timer <= 0.0:
		villager.state_timer = randf_range(2.0, 5.0)
		villager._idle_time = 0.0
		return IdleState.new(villager)
	return null
