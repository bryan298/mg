class_name DepositingState
extends VillagerState

func get_state_name() -> String: return "DEPOSITING"
func get_state_enum() -> int: return 19 # State.DEPOSITING

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		villager._deposit_inventory()
		if villager.job == "lumberjack":
			var ls := LumberjackState.new(villager)
			ls.phase = LumberjackState.Phase.SEARCH
			return ls
		else:
			villager.state_timer = randf_range(0.5, 1.5)
			return IdleState.new(villager)
	return null
