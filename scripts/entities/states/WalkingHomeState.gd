class_name WalkingHomeState
extends VillagerState

func get_state_name() -> String: return "WALKING_HOME"
func get_state_enum() -> int: return villager.State.WALKING_HOME
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return true

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	if villager._arrived():
		var gm = villager._gm
		if gm:
			# usar is_bed_time() centralizado en vez de duplicar lógica de horarios
			var its_night: bool = villager.is_bed_time()
			
			if its_night:
				villager.state_timer = 8.0
				if villager.home_ref == null or not villager.home_ref.get("active", true):  # M-14: acceso seguro
					# Sin hogar o casa destruida → sentarse junto a fogata (visible)
					return HomelessRestingState.new(villager)
				return SleepingState.new(villager)
			elif villager.needs.energy < 30.0:
				villager.state_timer = 5.0
				return RestingSitState.new(villager)
			elif villager.needs.hunger < 40.0:
				var eat_st = villager._try_eat()
				if eat_st != null:
					return eat_st
				villager.state_timer = 2.0
				return IdleState.new(villager)
			else:
				villager.state_timer = 2.0
				return IdleState.new(villager)
		else:
			# gm no disponible → asumir noche y dormir en vez de idle-loop
			villager.state_timer = 8.0
			return SleepingState.new(villager)
	return null
