class_name DepositingState
extends VillagerState

func get_state_name() -> String: return "DEPOSITING"
func get_state_enum() -> int: return villager.State.DEPOSITING

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# Bug #51 fix: forzar un timer máximo razonable para depositar
	if villager.state_timer > 2.0 or villager.state_timer <= 0.0:
		villager.state_timer = 1.5

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		villager._deposit_inventory()
		# BUG-N7 fix: reconectar TODOS los tipos de trabajador, no solo leñador/recolector
		var wp_valid: bool = not villager.workplace_ref.is_empty() and villager.workplace_ref.get("active", false)
		if wp_valid:
			match villager.job:
				"lumberjack":
					return LumberjackState.new(villager)
				"forager":
					return ForagerState.new(villager)
				"miner":
					return MinerState.new(villager)
				"farmer":
					return FarmerState.new(villager)
		villager.state_timer = randf_range(0.5, 1.5)
		return IdleState.new(villager)
	return null
