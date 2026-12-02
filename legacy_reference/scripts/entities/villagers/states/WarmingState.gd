class_name WarmingState
extends VillagerState
## Volver a casa a calentarse (otoño e invierno).
##
## En invierno, afuera, el calor del C++ baja 0,8 por segundo de juego y trabajar
## devuelve apenas 0,3: a las ~6 horas de jornada llega a 0 y la salud cae 1,5 por
## segundo. Nadie volvía a calentarse y en la partida emulada del 2-dic murieron seis de
## hipotermia con 225 de madera y casas de sobra. Ahora el que se queda sin calor deja
## lo que hace, va a su casa y se queda adentro hasta recuperarlo (para el C++, sentado
## en casa = bajo techo: recupera rápido, y más con leña en el hogar).

const LEAVE_AT: float = 75.0     ## sale cuando recuperó esto
const MAX_INSIDE: float = 90.0   ## segundos de juego como mucho adentro (que no se quede el día)

var _inside := false
var _inside_t := 0.0

func get_state_name() -> String: return "WARMING" if _inside else "WALKING_HOME"
func get_state_enum() -> int: return villager.State.RESTING_SIT if _inside else villager.State.WALKING_HOME
func is_long_duration() -> bool: return true
func needs_road_routing() -> bool: return true

func enter() -> void:
	_inside = false
	_inside_t = 0.0
	if villager.home_ref != null:
		villager._target_pos = villager.home_ref.position

func physics_update(delta: float) -> VillagerState:
	if villager.home_ref == null or not villager.home_ref.active:
		return IdleState.new(villager)
	if not _inside:
		villager._move_toward_target(delta, villager.BASE_SPEED)
		if villager._arrived():
			_inside = true
			villager.velocity = Vector3.ZERO
			villager.state = villager.State.RESTING_SIT as Villager3D.State
			villager._set_visible(false)
		return null
	villager.velocity = Vector3.ZERO
	_inside_t += delta
	if villager.needs.warmth >= LEAVE_AT or _inside_t >= MAX_INSIDE:
		villager.state_timer = 0.5
		return IdleState.new(villager)
	return null

func exit() -> void:
	villager._set_visible(true)

## ¿Hay que ir a calentarse? (puro, con tests)
const SEEK_BELOW: float = 40.0
static func should_seek(warmth: float, season: int, has_home: bool) -> bool:
	return has_home and season >= 2 and warmth < SEEK_BELOW
