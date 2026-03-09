class_name GatheringState
extends VillagerState
## Encapsula GATHERING_WALK, GATHERING_PICKUP, GATHERING_RETURN

enum Phase { WALK, PICKUP, RETURN }
var phase: Phase = Phase.WALK
var _walk_timer: float = 0.0
const WALK_TIMEOUT: float = 30.0  # Máx 30s caminando antes de cancelar

func get_state_name() -> String:
	match phase:
		Phase.WALK: return "GATHERING_WALK"
		Phase.PICKUP: return "GATHERING_PICKUP"
		Phase.RETURN: return "GATHERING_RETURN"
	return "GATHERING"

func physics_update(delta: float) -> VillagerState:
	match phase:
		Phase.WALK:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			if _walk_timer > WALK_TIMEOUT:
				villager.state_timer = 0.5
				return IdleState.new(villager)
			
			if villager._arrived():
				if villager._has_ground_resources_nearby():
					phase = Phase.PICKUP
					villager.state_timer = 1.5
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.PICKUP:
			villager.velocity = Vector3.ZERO
			if villager.state_timer <= 0.0:
				villager._pickup_ground_resources()
				if villager._has_inventory():
					villager._target_pos = villager._camp_pos
					phase = Phase.RETURN
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.RETURN:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			if villager._arrived():
				villager.state_timer = 1.6
				return DepositingState.new(villager)
	
	return null
