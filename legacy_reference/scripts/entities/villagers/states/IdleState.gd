class_name IdleState
extends VillagerState

func get_state_name() -> String: return "IDLE"
func get_state_enum() -> int: return villager.State.IDLE

func enter() -> void:
	villager.velocity = Vector3.ZERO
	villager.idle_time = 0.0
	if villager.state_timer <= 0.0:
		villager.state_timer = 0.5

func physics_update(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	villager.idle_time += delta

	# Si tiene inventario encima y no tiene trabajo activo → depositar
	if villager._has_inventory() and (villager.job == "idle" or villager.workplace_ref == null or not villager.workplace_ref.active):
		return DepositingState.new(villager)

	if villager.state_timer <= 0.0:
		var old_state = villager.current_state
		villager._decide_action()
		if villager.current_state == old_state:
			villager.state_timer = 1.0
	return null
