class_name EatingState
extends VillagerState

func get_state_name() -> String: return "EATING"

func enter() -> void:
	villager.velocity = Vector3.ZERO

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		if villager._last_food_name == "":
			villager._consume_food()
		else:
			villager.needs.register_meal(villager._last_food_id)
		# Notificación
		var gm = villager._gm
		if gm and villager._last_food_name != "":
			var msg: String = "%s %s comió %s" % [villager._last_food_icon, villager.villager_name, villager._last_food_name]
			gm.emit_signal("notification", msg, "info")
			print("[🍽️] %s (H:%.0f→%.0f)" % [msg, villager.needs.hunger - 25.0, villager.needs.hunger])
		villager._last_food_name = ""
		villager._last_food_icon = ""
		villager._last_food_id = ""
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
