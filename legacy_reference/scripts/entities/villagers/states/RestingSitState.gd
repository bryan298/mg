class_name RestingSitState
extends VillagerState

func get_state_name() -> String: return "RESTING_SIT"
func get_state_enum() -> int: return villager.State.RESTING_SIT
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.needs.energy >= 40.0:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
