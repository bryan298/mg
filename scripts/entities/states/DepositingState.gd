class_name DepositingState
extends VillagerState

func get_state_name() -> String: return "DEPOSITING"
func get_state_enum() -> int: return 19 # State.DEPOSITING

func enter() -> void:
	villager.velocity = Vector3.ZERO
	# Bug #51 fix: forzar un timer máximo razonable para depositar
	if villager.state_timer > 2.0 or villager.state_timer <= 0.0:
		villager.state_timer = 1.5

func physics_update(_delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	if villager.state_timer <= 0.0:
		villager._deposit_inventory()
		# Bug #22 fix: verificar que la choza sigue activa antes de enviar a trabajar
		if villager.job == "lumberjack" and not villager.workplace_ref.is_empty() and villager.workplace_ref.get("active", false):
			var ls := LumberjackState.new(villager)
			ls.phase = LumberjackState.Phase.SEARCH
			return ls
		elif villager.job == "forager" and not villager.workplace_ref.is_empty() and villager.workplace_ref.get("active", false):
			var fs := ForagerState.new(villager)
			fs.phase = ForagerState.Phase.SEARCH
			return fs
		else:
			villager.state_timer = randf_range(0.5, 1.5)
			return IdleState.new(villager)
	return null
