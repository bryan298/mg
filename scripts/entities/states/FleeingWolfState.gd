class_name FleeingWolfState
extends VillagerState
## ═══════════════════════════════════════════════════════════
##  FleeingWolfState.gd — Aldeano huye hacia el campamento
##  Al llegar se esconde (invisible + no targetable) hasta
##  que el lobo se aleje o pase un tiempo de gracia.
## ═══════════════════════════════════════════════════════════

const FLEE_SPEED_MULT: float = 1.39 # 1.8 * 1.39 ≈ 2.5 — corren con adrenalina
const SAFE_DISTANCE: float = 25.0 # Distancia para considerar lobo lejano
const MAX_HIDE_TIME: float = 30.0 # Máximo tiempo escondido (segundos game)
const WOLF_CHECK_INTERVAL: float = 2.0 # Cada cuánto revisar si el lobo se fue

var _hiding: bool = false
var _hide_timer: float = 0.0
var _wolf_check_timer: float = 0.0
var _threat_wolf: Node = null # Referencia al lobo que provocó la huida

func _init(v: Villager3D, wolf: Node = null) -> void:
	super._init(v)
	_threat_wolf = wolf


func get_state_name() -> String:
	if _hiding:
		return "HIDING"
	return "FLEEING_WOLF"

func get_state_enum() -> int:
	if _hiding:
		return villager.State.HIDING
	return villager.State.FLEEING_WOLF
func is_long_duration() -> bool: return _hiding  # Solo HIDING puede durar >120s
func needs_road_routing() -> bool: return not _hiding  # Solo FLEEING camina a destino


func enter() -> void:
	# Correr hacia la casa asignada (si tiene) o al campamento
	if not villager.home_ref.is_empty() and villager.home_pos != Vector3.ZERO:
		villager._target_pos = villager.home_pos
	else:
		villager._target_pos = villager._camp_pos
	villager.velocity = Vector3.ZERO
	_hiding = false
	_hide_timer = 0.0
	_wolf_check_timer = 0.0
	
	# Notificación (solo la primera vez, no spamear)
	var gm = villager._gm
	if gm:
		gm.game_notification.emit(
			"🐺🏃 ¡%s huye de un lobo!" % villager.villager_name, "danger")


func physics_update(delta: float) -> VillagerState:
	# ROB-3 fix: verificar que el aldeano sigue vivo
	if not is_villager_valid(): return null
	if _hiding:
		return _update_hiding(delta)
	else:
		return _update_fleeing(delta)


func _update_fleeing(delta: float) -> VillagerState:
	# Correr hacia el campamento a velocidad aumentada
	var flee_speed: float = villager.BASE_SPEED * FLEE_SPEED_MULT
	villager._move_toward_target(delta, flee_speed)
	
	if villager._arrived():
		# Llegó al campamento — esconderse
		_start_hiding()
	return null


func _update_hiding(delta: float) -> VillagerState:
	villager.velocity = Vector3.ZERO
	_hide_timer += delta
	_wolf_check_timer -= delta
	
	# Revisar periódicamente si el lobo se fue
	if _wolf_check_timer <= 0.0:
		_wolf_check_timer = WOLF_CHECK_INTERVAL
		if _is_safe():
			# El lobo se fue — salir del escondite
			return _emerge()
	
	# Tiempo máximo escondido
	if _hide_timer >= MAX_HIDE_TIME:
		return _emerge()
	
	return null


func _start_hiding() -> void:
	_hiding = true
	_hide_timer = 0.0
	_wolf_check_timer = 3.0 # Esperar al menos 3s antes de chequear
	villager._set_visible(false)
	villager.velocity = Vector3.ZERO
	# ── Sincronizar el enum de estado para que lobos lo detecten ──
	villager.state = villager.State.HIDING


func _is_safe() -> bool:
	# Verificar si hay lobos peligrosos cerca del refugio (usando EntityTracker O(1))
	var hide_pos: Vector3 = villager._target_pos # Donde se escondió (casa o campamento)
	var tracker = villager._tracker
	if tracker:
		var wolf = tracker.get_nearest(hide_pos, SAFE_DISTANCE, "wolves", villager)
		if wolf and is_instance_valid(wolf) and wolf.is_alive:
			return false
		return true
	# Fallback sin tracker
	var wolves = villager.get_tree().get_nodes_in_group("wolves")
	for wolf in wolves:
		if not is_instance_valid(wolf): continue
		if not wolf.is_alive: continue
		var dist: float = hide_pos.distance_to(wolf.global_position)
		if dist < SAFE_DISTANCE:
			return false
	return true


func _emerge() -> VillagerState:
	villager._set_visible(true)
	villager.state_timer = randf_range(1.0, 3.0)
	
	var gm = villager._gm
	if gm:
		gm.game_notification.emit(
			"😮‍💨 %s sale del refugio" % villager.villager_name, "info")
	
	return IdleState.new(villager)


func exit() -> void:
	# Asegurar que el aldeano sea visible al salir del estado
	if _hiding:
		villager._set_visible(true)
