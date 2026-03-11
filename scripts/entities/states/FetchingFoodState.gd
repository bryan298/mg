class_name FetchingFoodState
extends VillagerState

var _timeout: float = 30.0
var _ate: bool = false

func get_state_name() -> String: return "FETCHING_FOOD"
func get_state_enum() -> int: return 18 # State.FETCHING_FOOD

func exit() -> void:
	if not _ate:
		villager._food.unreserve_home_ration()

func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_timeout -= delta
	if _timeout <= 0.0:
		villager.state_timer = 5.0
		return IdleState.new(villager)
	if villager._arrived():
		villager._try_eat()
		# Bug #46 fix: solo marcar _ate si realmente comió (así exit() liberará la reserva si falló)
		if villager.state == villager.State.EATING:
			_ate = true
		else:
			# Bug #13 fix: si try_eat() no pudo comer, no quedarse congelado
			villager.state_timer = 3.0
			return IdleState.new(villager)
	return null
