class_name IdleState
extends VillagerState
## Estado IDLE — el aldeano espera y decide qué hacer

func get_state_name() -> String: return "IDLE"
func get_state_enum() -> int: return villager.State.IDLE

func enter() -> void:
	villager.velocity = Vector3.ZERO
	villager._idle_time = 0.0
	# Cooldown antes de decidir: evita micro-decisiones cada frame
	if villager.state_timer <= 0.0:
		villager.state_timer = 0.5
	# El inventario se PRESERVA — decide_action() reenviará al aldeano
	# a su trabajo donde depositará naturalmente los recursos

func physics_update(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	villager._idle_time += delta
	if villager.state_timer <= 0.0:
		var old_state = villager.current_state
		villager._decide_action()
		# Si _decide_action NO cambió el estado, poner cooldown para no spamear
		if villager.current_state == old_state:
			villager.state_timer = 1.0  # Reintentar en 1s
	return null
