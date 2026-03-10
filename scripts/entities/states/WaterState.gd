class_name WaterState
extends VillagerState
## Encapsula FETCHING_WATER y CARRYING_WATER

enum Phase {FETCHING, CARRYING}
var phase: Phase = Phase.FETCHING
var _timeout: float = 30.0

func get_state_name() -> String:
	match phase:
		Phase.FETCHING: return "FETCHING_WATER"
		Phase.CARRYING: return "CARRYING_WATER"
	return "WATER"

func get_state_enum() -> int:
	match phase:
		Phase.FETCHING: return 15 # State.FETCHING_WATER
		Phase.CARRYING: return 16 # State.CARRYING_WATER
	return 15

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.FETCHING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_timeout -= delta
			if _timeout <= 0.0:
				villager.state_timer = 2.0
				return IdleState.new(villager)
			elif villager._arrived():
				villager.needs.drink(50.0)
				if not villager.home_ref.is_empty() and villager.home_ref.has("pantry"):
					villager.home_ref["pantry"]["water"] = 10
				villager.state_timer = 1.0
				return IdleState.new(villager)
		
		Phase.CARRYING:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				villager.state_timer = 1.0
				return IdleState.new(villager)
	
	return null
