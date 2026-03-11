class_name SleepingState
extends VillagerState

func get_state_name() -> String: return "SLEEPING"
func get_state_enum() -> int: return 3 # State.SLEEPING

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
	
	var gm = villager._gm
	if gm:
		var h: float = gm.hour
		var wake_h: float = 7.0
		var bed_h: float = 20.0
		if villager.needs.villager_trait == VillagerNeeds3D.Trait.EARLY_BIRD: wake_h = 5.0; bed_h = 18.0
		elif villager.needs.villager_trait == VillagerNeeds3D.Trait.NIGHT_OWL: wake_h = 9.0; bed_h = 22.0
		var is_wake_time: bool = h >= wake_h and h < bed_h
		if is_wake_time and villager.needs.energy >= 50.0:
			villager.state_timer = 1.0
			return IdleState.new(villager)
	return null

func exit() -> void:
	villager._set_visible(true)
	# Safety: depositar cualquier cosa que aún tenga al despertar
	if villager._has_inventory():
		villager._deposit_inventory()
