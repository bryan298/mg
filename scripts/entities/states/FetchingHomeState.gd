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

func enter() -> void:
	villager._target_pos = _target_pos

func physics_update(delta: float) -> VillagerState:
	_timeout -= delta
	if _timeout <= 0.0:
		if _amount_carrying > 0:
			var gm_timeout = villager._gm
			# Bug #100 fix: devolver comida al FoodManager, no solo al HUD
			if _resource_type == "food":
				var fm_ret = villager._fm
				if fm_ret and fm_ret.has_method("add_food_to_village"):
					fm_ret.add_food_to_village("generic", _amount_carrying)
				elif gm_timeout:
					gm_timeout.add_resource(_resource_type, _amount_carrying)
			elif gm_timeout:
				gm_timeout.add_resource(_resource_type, _amount_carrying)
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	# BUG-M2 fix: validar que la casa siga activa ANTES de ambas fases
	if villager.home_ref.is_empty() or not villager.home_ref.get("active", false):
		if _amount_carrying > 0:
			# Casa destruida — devolver recursos recogidos al pool global
			if _resource_type == "food":
				var fm_ret = villager._fm
				if fm_ret and fm_ret.has_method("add_food_to_village"):
					fm_ret.add_food_to_village("generic", _amount_carrying)
				else:
					var gm_ret = villager._gm
					if gm_ret: gm_ret.add_resource(_resource_type, _amount_carrying)
			else:
				var gm_ret = villager._gm
				if gm_ret: gm_ret.add_resource(_resource_type, _amount_carrying)
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	if _phase == 0:
		villager._move_toward_target(delta, villager.BASE_SPEED * 1.5) # Un poco más rápido al abastecer
		if villager._arrived():
			# Recoger recurso global
			var gm = villager._gm
			var fetch_amount = 5 if _resource_type != "water" else 10
			
			# Bug #95 fix: para food, usar FoodManager en vez de gm.resources
			if _resource_type == "food":
				var fm = villager._fm
				if fm and fm.has_method("get_total_food_count") and fm.get_total_food_count() > 0:
					# Bug #123 fix: en vez de take_best_food() en bucle (que descarta FoodItem3D),
					# contar lo disponible y retirarlo de una vez
					var available: int = fm.get_total_food_count()
					var to_take: int = mini(fetch_amount, available)
					var taken: int = 0
					var storage = fm.get_village_storage()
					if storage:
						for _i in range(to_take):
							var item = storage.take_best_food(true)
							if item:
								taken += 1
							else:
								break
					if taken > 0:
						# Sincronizar HUD
						if gm:
							gm.resources["food"] = fm.get_total_food_count()
							gm.emit_signal("resources_changed", gm.resources)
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
			# Casa destruida — devolver recurso al global
			if _amount_carrying > 0:
				# Bug #100 fix: devolver comida al FoodManager, no solo al HUD
				if _resource_type == "food":
					var fm_ret = villager._fm
					if fm_ret and fm_ret.has_method("add_food_to_village"):
						fm_ret.add_food_to_village("generic", _amount_carrying)
					else:
						var gm_ret2 = villager._gm
						if gm_ret2: gm_ret2.add_resource(_resource_type, _amount_carrying)
				else:
					var gm_ret = villager._gm
					if gm_ret: gm_ret.add_resource(_resource_type, _amount_carrying)
			villager.state_timer = 2.0
			return IdleState.new(villager)
		villager._move_toward_target(delta, villager.BASE_SPEED)
		if villager._arrived():
			# Depositar en casa
			var bm = villager.get_node_or_null("/root/Main/BuildingManager")
			if bm and not villager.home_ref.is_empty():
				var left = bm.add_pantry_resource(villager.home_ref, _resource_type, _amount_carrying)
				var gm_ref = villager._gm
				if left < _amount_carrying:
					# Logró meter al menos algo
					if gm_ref:
						var icon = "🪵"
						if _resource_type == "food": icon = "🍖"
						elif _resource_type == "water": icon = "💧"
						gm_ref.emit_signal("notification", "%s %s abasteció %s en su hogar" % [icon, villager.villager_name, _resource_type], "info")
				# Devolvemos lo sobrante al global (ej. techo lleno)
				if left > 0:
					# Bug #100 fix: devolver comida al FoodManager
					if _resource_type == "food":
						var fm_ret2 = villager._fm
						if fm_ret2 and fm_ret2.has_method("add_food_to_village"):
							fm_ret2.add_food_to_village("generic", left)
						elif gm_ref:
							gm_ref.add_resource(_resource_type, left)
					elif gm_ref:
						gm_ref.add_resource(_resource_type, left)
			villager.state_timer = 2.0
			return IdleState.new(villager)
			
	return null
