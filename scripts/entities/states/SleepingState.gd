class_name SleepingState
extends VillagerState

func get_state_name() -> String: return "SLEEPING"
func get_state_enum() -> int: return villager.State.SLEEPING

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# Depositar inventario ANTES de dormir (no perder recursos)
	if villager._has_inventory():
		villager._deposit_inventory()
	villager._set_visible(false)

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	
	# Hambre crítica: despertarse de urgencia para buscar comida
	if villager.needs.hunger < 20.0:
		villager.state_timer = 0.5
		return IdleState.new(villager)
	
	# Si es vigía y activaron guardia nocturna → despertarse para ir a la torre
	# BUG-A3 fix: requiere energía mínima para evitar bucle despertar→torre→dormir→despertar
	if villager.job == "watchman" and not villager.workplace_ref.is_empty():
		if villager.workplace_ref.get("night_guard", false) and villager.is_bed_time():
			if villager.needs.energy >= 30.0:
				if OS.is_debug_build():
					print("[🗼 %s] ¡Guardia nocturna activada! Despertando... (E:%.0f)" % [villager.villager_name, villager.needs.energy])
				villager.state_timer = 0.5
				return IdleState.new(villager)
	
	# Hora de despertar normal
	if not villager.is_bed_time() and villager.needs.energy >= 50.0:
		villager.state_timer = 1.0
		return IdleState.new(villager)
	
	return null

func exit() -> void:
	villager._set_visible(true)
	# Safety: depositar cualquier cosa que aún tenga al despertar
	if villager._has_inventory():
		villager._deposit_inventory()
