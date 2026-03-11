class_name WalkingHomeState
extends VillagerState

func get_state_name() -> String: return "WALKING_HOME"
func get_state_enum() -> int: return 2 # State.WALKING_HOME

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if villager._arrived():
		var gm = villager._gm
		if gm:
			var h: float = gm.hour
			var wake_h: float = 7.0
			var bed_h: float = 20.0
			if villager.needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: wake_h = 5.0; bed_h = 18.0
			elif villager.needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: wake_h = 9.0; bed_h = 22.0
			var its_night: bool = h >= bed_h or h < wake_h
			
			if its_night:
				villager.state_timer = 8.0
				return SleepingState.new(villager)
			elif villager.needs.energy < 30.0:
				villager.state_timer = 5.0
				return RestingSitState.new(villager)
			elif villager.needs.hunger < 40.0:
				villager._try_eat()
				# Bug #15 fix: si no pudo comer, ir a idle
				if villager.state != villager.State.EATING:
					villager.state_timer = 2.0
					return IdleState.new(villager)
				return null
			else:
				villager.state_timer = 2.0
				return IdleState.new(villager)
		else:
			# gm no disponible → ir a idle temporalmente
			villager.state_timer = 2.0
			return IdleState.new(villager)
	return null
