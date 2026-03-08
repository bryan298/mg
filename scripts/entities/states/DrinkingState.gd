class_name DrinkingState
extends VillagerState

func get_state_name() -> String: return "DRINKING"

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		villager.needs.drink(50.0)
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
