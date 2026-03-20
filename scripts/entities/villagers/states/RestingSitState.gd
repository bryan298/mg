class_name RestingSitState
extends VillagerState

func get_state_name() -> String: return "RESTING_SIT"
func get_state_enum() -> int: return villager.State.RESTING_SIT
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	# L-08: La recuperación de energía se procesa en VillagerNeedsCpp._process()
	# Este estado solo espera hasta que la energía suba o el timer expire
	if villager.state_timer <= 0.0 or villager.needs.energy >= 60.0:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
