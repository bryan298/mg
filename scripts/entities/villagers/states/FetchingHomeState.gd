class_name FetchingHomeState
extends VillagerState

var _timeout: float = 0.0  # se calcula en enter() según distancia de ida y vuelta
var _phase: int = 0
var _resource_type: String = ""
var _amount_carrying: int = 0
var _food_carrying: Dictionary = {}
var _target_pos: Vector3 = Vector3.ZERO
var _home_pos: Vector3 = Vector3.ZERO

const FETCH_AMOUNT_DEFAULT: int = 5
const FETCH_AMOUNT_WATER: int = 5

func _init(v: Villager3D, res_type: String, source_pos: Vector3):
	super._init(v)
	_resource_type = res_type
	_target_pos = source_pos
	if v.home_ref != null:
		_home_pos = v.home_ref.position
	else:
		_home_pos = v.global_position

func get_state_name() -> String:
	return "FETCH_%s" % _resource_type.to_upper()
	
func get_state_enum() -> int:
	return villager.State.FETCHING_HOME
func needs_road_routing() -> bool: return true

func enter() -> void:
	villager._target_pos = _target_pos
	# Timeout dinámico: distancia aldeano→source + source→casa, con margen ×2.0
	var dist_to_source: float = villager.global_position.distance_to(_target_pos)
	var dist_to_home: float = _target_pos.distance_to(_home_pos)
	_timeout = maxf((dist_to_source + dist_to_home) / villager.BASE_SPEED * 2.0, 30.0)
func exit() -> void:
	_return_to_global_pool()

func physics_update(delta: float) -> VillagerState:
	_timeout -= delta
	if _timeout <= 0.0:
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	if (villager.home_ref == null) or not villager.home_ref.active:
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	if _phase == 0:
		villager._move_toward_target(delta, villager.BASE_SPEED * 1.5)
		if villager._arrived():
			var gm = villager._gm
			var fetch_amount = FETCH_AMOUNT_WATER if _resource_type == "water" else FETCH_AMOUNT_DEFAULT
			
			if _resource_type == "food":
				# Tomar comida de edificios (camp/granary) — preservando tipo
				var fm = villager.fm
				if fm and fm.get_total_food_count() > 0:
					var to_take: int = mini(fetch_amount, fm.get_total_food_count())
					var taken: int = 0
					var bm = get_bm()
					if bm:
						var priority: Array[String] = [
							"stew", "bread", "smoked_meat",
							"vegetable", "apple", "berries", "fish",
							"raw_meat", "raw_meat"
						]
						for food_id in priority:
							if taken >= to_take: break
							for b in bm.placed_buildings:
								if taken >= to_take: break
								if not b.active: continue
								if b.type not in ["camp", "granary"]: continue
								var avail: int = b.stored.get(food_id, 0)
								if avail <= 0: continue
								var grab: int = mini(avail, to_take - taken)
								b.stored[food_id] = avail - grab
								_food_carrying[food_id] = _food_carrying.get(food_id, 0) + grab
								taken += grab
					if taken > 0:
						if gm:
							gm.recalc_resources()
						_amount_carrying = taken
						_phase = 1
						villager._target_pos = _home_pos
					else:
						villager.state_timer = 5.0
						return IdleState.new(villager)
				else:
					villager.state_timer = 2.0
					return IdleState.new(villager)
			elif _resource_type == "water":
				# El pozo es fuente infinita
				_amount_carrying = fetch_amount
				_phase = 1
				villager._target_pos = _home_pos
			else:
				# Tomar recurso (wood, stone, etc) del building.stored directamente
				var bm = get_bm()
				var taken: int = 0
				if bm:
					for b in bm.placed_buildings:
						if taken >= fetch_amount: break
						if not b.active: continue
						if b.type not in ["camp", "storehouse"]: continue
						var avail: int = b.stored.get(_resource_type, 0)
						if avail <= 0: continue
						var grab: int = mini(avail, fetch_amount - taken)
						b.stored[_resource_type] = avail - grab
						taken += grab
				if taken > 0:
					_amount_carrying = taken
					_phase = 1
					villager._target_pos = _home_pos
					if gm: gm.recalc_resources()
				else:
					villager.state_timer = 2.0
					return IdleState.new(villager)
				
	elif _phase == 1:
		if (villager.home_ref == null) or not villager.home_ref.active:
			_return_to_global_pool()
			villager.state_timer = 2.0
			return IdleState.new(villager)
		villager._move_toward_target(delta, villager.BASE_SPEED)
		if villager._arrived():
			var bm = get_bm()
			var gm_ref = villager._gm
			if bm and villager.home_ref != null:
				if not _food_carrying.is_empty():
					var total_deposited: int = 0
					for food_id in _food_carrying:
						var qty: int = _food_carrying[food_id]
						var left: int = bm.add_stored_resource(villager.home_ref, food_id, qty)
						total_deposited += qty - left
						if left > 0:
							var fm = villager.fm
							if fm and fm.has_method("add_food_to_village"):
								fm.add_food_to_village(food_id, left)
					_food_carrying.clear()
					if total_deposited > 0 and gm_ref:
						gm_ref.game_notification.emit("🍖 %s abasteció comida en su hogar" % villager.villager_name, "info")
				else:
					var left = bm.add_stored_resource(villager.home_ref, _resource_type, _amount_carrying)
					if left < _amount_carrying and gm_ref:
						const RESOURCE_ICONS: Dictionary = {
							"water": "💧", "wood": "🪵", "stone": "⛏️"
						}
						var icon: String = RESOURCE_ICONS.get(_resource_type, "📦")
						gm_ref.game_notification.emit("%s %s abasteció %s en su hogar" % [icon, villager.villager_name, _resource_type], "info")
					if left > 0:
						if gm_ref: gm_ref.add_resource(_resource_type, left)
				if gm_ref:
					gm_ref.recalc_resources()
			_amount_carrying = 0
			_food_carrying.clear()
			villager.state_timer = 2.0
			return IdleState.new(villager)
			
	return null

func _return_to_global_pool() -> void:
	"""Devolver todos los recursos que carga al pool global (timeout/casa destruida)."""
	if not _food_carrying.is_empty():
		var fm = villager.fm
		for food_id in _food_carrying:
			var qty: int = _food_carrying[food_id]
			if qty > 0 and fm and fm.has_method("add_food_to_village"):
				fm.add_food_to_village(food_id, qty)
		_food_carrying.clear()
		_amount_carrying = 0
		return
	
	if _amount_carrying <= 0: return
	if _resource_type == "water":
		_amount_carrying = 0
		return
	var gm = villager._gm
	if gm: gm.add_resource(_resource_type, _amount_carrying)
	_amount_carrying = 0
