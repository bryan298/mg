class_name EatingState
extends VillagerState

var _hunger_before: float = 0.0

func get_state_name() -> String: return "EATING"
func get_state_enum() -> int: return villager.State.EATING
func is_long_duration() -> bool: return true

func enter() -> void:
	villager.velocity = Vector3.ZERO
	_hunger_before = villager.get_meta("hunger_before_eating", villager.needs.hunger)

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		if villager._last_food_name == "":
			villager._consume_food()
		# solo emitir notificación si realmente hay nombre de comida
		if villager._last_food_name != "":
			var gm = villager._gm
			if gm:
				var msg: String = "%s %s comió %s" % [str(villager._last_food_icon), villager.villager_name, str(villager._last_food_name)]
				gm.game_notification.emit(msg, "info")
				if OS.is_debug_build():
					print("[🍽️] %s (H:%.0f→%.0f)" % [msg, _hunger_before, villager.needs.hunger])
		villager._last_food_name = ""
		villager._last_food_icon = ""
		villager._last_food_id = ""
		villager.state_timer = 1.0
		return IdleState.new(villager)
	return null
