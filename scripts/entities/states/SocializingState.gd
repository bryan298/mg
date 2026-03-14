class_name SocializingState
extends VillagerState

func get_state_name() -> String: return "SOCIALIZING"
func get_state_enum() -> int: return villager.State.SOCIALIZING

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		villager.needs.happiness = minf(villager.needs.happiness + 8.0, 100.0)
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
