class_name GatheringState
extends VillagerState
## Encapsula GATHERING_WALK, GATHERING_PICKUP, GATHERING_RETURN

enum Phase {WALK, PICKUP, RETURN}
var phase: Phase = Phase.WALK
var _walk_timer: float = 0.0
const WALK_TIMEOUT: float = 30.0 # Máx 30s caminando antes de cancelar

func get_state_name() -> String:
	match phase:
		Phase.WALK: return "GATHERING_WALK"
		Phase.PICKUP: return "GATHERING_PICKUP"
		Phase.RETURN: return "GATHERING_RETURN"
	return "GATHERING"

func get_state_enum() -> int:
	match phase:
		Phase.WALK: return villager.State.GATHERING_WALK
		Phase.PICKUP: return villager.State.GATHERING_PICKUP
		Phase.RETURN: return villager.State.GATHERING_RETURN
	return villager.State.GATHERING_WALK


func exit() -> void:
	# Liberar reserva de pila al salir del estado
	if villager._work:
		villager._work.unreserve_pile()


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
					villager.state = villager.State.GATHERING_PICKUP
					villager.state_timer = 1.5
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.PICKUP:
			villager.velocity = Vector3.ZERO
			if villager.state_timer <= 0.0:
				# Liberar reserva antes de recoger (la pila dejará de existir)
				if villager._work:
					villager._work.unreserve_pile()
				villager._pickup_ground_resources()
				if villager._has_inventory():
					villager._target_pos = villager._camp_pos
					_walk_timer = 0.0 # Resetear timer para RETURN
					phase = Phase.RETURN
					villager.state = villager.State.GATHERING_RETURN
				else:
					villager.state_timer = 0.5
					return IdleState.new(villager)
		
		Phase.RETURN:
			villager._move_toward_target(delta, villager.BASE_SPEED)
			_walk_timer += delta
			if _walk_timer > WALK_TIMEOUT:
				# Forzar depósito si lleva mucho tiempo caminando
				villager.state_timer = 0.5
				return DepositingState.new(villager)
			if villager._arrived():
				villager.state_timer = 1.6
				return DepositingState.new(villager)
	
	return null
