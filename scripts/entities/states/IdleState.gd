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
	# Safety: depositar cualquier inventario pendiente al entrar en idle
	if villager._has_inventory():
		villager._deposit_inventory()

func physics_update(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	villager._idle_time += delta
	if villager.state_timer <= 0.0:
		villager._decide_action()
		# Si _decide_action cambió el estado, retornar null (el aldeano maneja el cambio)
	return null
