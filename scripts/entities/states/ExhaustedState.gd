class_name ExhaustedState
extends VillagerState

func get_state_name() -> String: return "EXHAUSTED"
func get_state_enum() -> int: return villager.State.EXHAUSTED

func physics_update(delta: float) -> VillagerState:
	# aplicar multiplicador de velocidad por necesidades
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5 * villager.needs.get_speed_multiplier())
	if villager._arrived():
		var eat_st = villager._try_eat()
		if eat_st != null:
			return eat_st
		
		# No comió (sin comida), ir directo a descansar/dormir
		# usar is_bed_time() centralizado en vez de duplicar lógica
		if villager.is_bed_time():
			villager.state_timer = 8.0
			return SleepingState.new(villager)
		else:
			villager.state_timer = 6.0
			return RestingSitState.new(villager)
	return null
