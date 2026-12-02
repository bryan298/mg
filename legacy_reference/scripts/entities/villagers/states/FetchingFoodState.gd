class_name FetchingFoodState
extends VillagerState

var _timeout: float = 0.0  # se calcula en enter() según distancia
var _ate: bool = false

func get_state_name() -> String: return "FETCHING_FOOD"
func get_state_enum() -> int: return villager.State.FETCHING_FOOD
func needs_road_routing() -> bool: return true

func enter() -> void:
	var dist: float = villager.global_position.distance_to(villager._target_pos)
	_timeout = maxf(dist / villager.BASE_SPEED * 2.5, 30.0)

func exit() -> void:
	# La reserva solo aparta la ración mientras camina: comió o no, se libera.
	# (Antes se liberaba solo si NO comía: las reservas se acumulaban y la casa
	# quedaba "toda reservada", así que nadie podía volver a comer de ella.)
	if villager._food:
		villager._food.unreserve_home_ration()
func physics_update(delta: float) -> VillagerState:
	villager._move_toward_target(delta, villager.BASE_SPEED)
	_timeout -= delta
	if _timeout <= 0.0:
		villager.state_timer = 5.0
		return IdleState.new(villager)
	if villager._arrived():
		villager.velocity = Vector3.ZERO
		var eat_st = villager._try_eat()
		if eat_st != null:
			_ate = true
			return eat_st
		villager.state_timer = 2.0
		return IdleState.new(villager)
	return null
