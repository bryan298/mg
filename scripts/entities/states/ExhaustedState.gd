class_name ExhaustedState
extends VillagerState

func get_state_name() -> String: return "EXHAUSTED"
func get_state_enum() -> int: return 7 # State.EXHAUSTED

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED * 0.5)
	if villager._arrived():
		# Intentar comer — _try_eat puede cambiar internamente a EatingState
		var hunger_before: float = villager.needs.hunger
		villager._try_eat()
		var ate: bool = villager.needs.hunger > hunger_before
		
		if ate:
			# _try_eat ya llamó _change_state(EatingState) internamente.
			# Retornar null para no sobreescribirlo — EatingState tomará control.
			# Al terminar de comer, EatingState → IdleState → decide_action → dormirá.
			return null
		
		# No comió (sin comida), ir directo a descansar/dormir
		var gm = villager._gm
		var night_ex: bool = false
		if gm:
			var h: float = gm.hour
			var bed_h: float = 20.0
			var wake_h: float = 7.0
			if villager.needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: bed_h = 18.0; wake_h = 5.0
			elif villager.needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: bed_h = 22.0; wake_h = 9.0
			night_ex = h >= bed_h or h < wake_h
		if night_ex:
			villager.state_timer = 8.0
			return SleepingState.new(villager)
		else:
			villager.state_timer = 6.0
			return RestingSitState.new(villager)
	return null
