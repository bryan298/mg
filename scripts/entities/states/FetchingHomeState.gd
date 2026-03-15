class_name FetchingHomeState
extends VillagerState

var _timeout: float = 60.0
var _phase: int = 0 # 0: Hacia fuente, 1: Hacia casa
var _resource_type: String = ""
var _amount_carrying: int = 0
var _target_pos: Vector3 = Vector3.ZERO
var _home_pos: Vector3 = Vector3.ZERO

func _init(v: Node3D, res_type: String, source_pos: Vector3):
	super._init(v)
	_resource_type = res_type
	_target_pos = source_pos
	if not v.home_ref.is_empty():
		_home_pos = v.home_ref.get("position", v.global_position)
	else:
		_home_pos = v.global_position

func get_state_name() -> String:
	return "FETCH_%s" % _resource_type.to_upper()
	
func get_state_enum() -> int:
	return villager.State.FETCHING_HOME
func needs_road_routing() -> bool: return true

func enter() -> void:
	villager._target_pos = _target_pos

func physics_update(delta: float) -> VillagerState:
	_timeout -= delta
	if _timeout <= 0.0:
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	# BUG-M2 fix: validar que la casa siga activa ANTES de ambas fases
	if villager.home_ref.is_empty() or not villager.home_ref.get("active", false):
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	if _phase == 0:
		villager._move_toward_target(delta, villager.BASE_SPEED * 1.5) # Un poco más rápido al abastecer
		if villager._arrived():
			# Recoger recurso global
			var gm = villager._gm
			var fetch_amount = 5 if _resource_type != "water" else 10
			
			if _resource_type == "food":
				# Tomar comida del FoodManager Y descontarla de los edificios
				var fm = villager._fm
				if fm and fm.has_method("get_total_food_count") and fm.get_total_food_count() > 0:
					var available: int = fm.get_total_food_count()
					var to_take: int = mini(fetch_amount, available)
					var taken: int = 0
					var storage = fm.get_village_storage()
					if storage:
						for _i in range(to_take):
							var item = storage.take_best_food(true)
							if item:
								taken += 1
								# Bug #3 fix: descontar la comida del edificio también
								if gm:
									# Intentar gastar del tipo específico del item
									var food_id: String = item.food_id if item.food_id != "" else "food"
									if not gm.spend_resource(food_id, 1):
										# Si no hay ese tipo en building.stored, intentar "food" genérico
										gm.spend_resource("food", 1)
							else:
								break
						if taken > 0:
							if gm:
								gm.recalc_resources()
							_amount_carrying = taken
							_phase = 1
							villager._target_pos = _home_pos
					else:
						villager.state_timer = 2.0
						return IdleState.new(villager)
				else:
					villager.state_timer = 2.0
					return IdleState.new(villager)
			elif gm and gm.resources.get(_resource_type, 0) > 0:
				var available = gm.resources.get(_resource_type, 0)
				var to_take = mini(fetch_amount, available)
				if gm.spend_resource(_resource_type, to_take):
					_amount_carrying = to_take
					_phase = 1
					villager._target_pos = _home_pos
				else:
					villager.state_timer = 2.0
					return IdleState.new(villager)
			else:
				# No hay recursos globales
				villager.state_timer = 2.0
				return IdleState.new(villager)
				
	elif _phase == 1:
		# Validar que la casa sigue activa
		if villager.home_ref.is_empty() or not villager.home_ref.get("active", false):
			_return_to_global_pool()
			villager.state_timer = 2.0
			return IdleState.new(villager)
		villager._move_toward_target(delta, villager.BASE_SPEED)
		if villager._arrived():
			# Depositar en casa
			var bm = (villager.get_node_or_null("/root/Services").building_manager if villager.get_node_or_null("/root/Services") else villager.get_node_or_null("/root/Main/BuildingManager"))
			if bm and not villager.home_ref.is_empty():
				var left = bm.add_pantry_resource(villager.home_ref, _resource_type, _amount_carrying)
				var gm_ref = villager._gm
				if left < _amount_carrying:
					# Logró meter al menos algo
					if gm_ref:
						var icon = "🪵"
						if _resource_type == "food": icon = "🍖"
						elif _resource_type == "water": icon = "💧"
						gm_ref.game_notification.emit("%s %s abasteció %s en su hogar" % [icon, villager.villager_name, _resource_type], "info")
				# Devolvemos lo sobrante al global (ej. techo lleno)
				if left > 0:
					_return_amount_to_pool(left)
			_amount_carrying = 0
			villager.state_timer = 2.0
			return IdleState.new(villager)
			
	return null


## ═══════════════════════════════════════════════════════════
##  DRY: helpers para devolver recursos al pool global
## ═══════════════════════════════════════════════════════════

func _return_to_global_pool() -> void:
	"""Devolver todos los recursos que carga al pool global (timeout/casa destruida)."""
	if _amount_carrying <= 0: return
	_return_amount_to_pool(_amount_carrying)
	_amount_carrying = 0


func _return_amount_to_pool(amount: int) -> void:
	"""Devolver una cantidad específica al pool global."""
	if amount <= 0: return
	if _resource_type == "food":
		var fm = villager._fm
		if fm and fm.has_method("add_food_to_village"):
			fm.add_food_to_village("food", amount)
			return
	var gm = villager._gm
	if gm: gm.add_resource(_resource_type, amount)

