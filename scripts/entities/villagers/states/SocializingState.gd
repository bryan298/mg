class_name SocializingState
extends VillagerState

func get_state_name() -> String: return "SOCIALIZING"
func get_state_enum() -> int: return villager.State.SOCIALIZING
func is_schedule_protected() -> bool: return false

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		# boost proporcional al tiempo socializado (base 3s aprox)
		var base_boost: float = 8.0
		if villager.needs.villager_trait == VillagerNeeds3D.Trait.SOCIABLE:
			base_boost = 12.0
		villager.needs.happiness = minf(villager.needs.happiness + base_boost, 100.0)
		villager.state_timer = randf_range(0.5, 2.0)  # L-03: aleatorio para evitar sincronización
		return IdleState.new(villager)
	return null
