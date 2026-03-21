class_name FetchingHomeState
extends VillagerState

var _timeout: float = 60.0
var _phase: int = 0 # 0: Hacia fuente, 1: Hacia casa
var _resource_type: String = ""
var _amount_carrying: int = 0
var _food_carrying: Dictionary = {} # {"berries": 2, "cooked_meat": 3} — tipos específicos
var _target_pos: Vector3 = Vector3.ZERO
var _home_pos: Vector3 = Vector3.ZERO

const FETCH_AMOUNT_DEFAULT: int = 5 # constantes en vez de magic numbers
const FETCH_AMOUNT_WATER: int = 10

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
	if villager.AI_DEBUG:
		print("[🏠 %s] FETCH_HOME enter — recurso:%s fuente:%s" % [
			villager.villager_name, _resource_type, _target_pos])

func exit() -> void:
	# Si muere o se interrumpe mientras carga, devolver al pool global
	_return_to_global_pool()

func physics_update(delta: float) -> VillagerState:
	_timeout -= delta
	if _timeout <= 0.0:
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	# validar que la casa siga activa ANTES de ambas fases
	if (villager.home_ref == null) or not villager.home_ref.active:
		if villager.AI_DEBUG:
			print("[🏠 %s] Casa destruida durante fetch → IDLE" % villager.villager_name)
		_return_to_global_pool()
		villager.state_timer = 2.0
		return IdleState.new(villager)
	
	if _phase == 0:
		villager._move_toward_target(delta, villager.BASE_SPEED * 1.5)
		if villager._arrived():
			# Recoger recurso global
			var gm = villager._gm
			var fetch_amount = FETCH_AMOUNT_WATER if _resource_type == "water" else FETCH_AMOUNT_DEFAULT
			
			if _resource_type == "food":
				# Tomar comida de edificios (camp/granary) — preservando tipo
				var fm = villager._fm
				if fm and fm.get_total_food_count() > 0:
					var to_take: int = mini(fetch_amount, fm.get_total_food_count())
					var taken: int = 0
					var bm = get_bm()
					if bm:
						# Tomar por prioridad: cocidos primero
						var priority: Array[String] = [
							"stew", "bread", "cooked_meat", "smoked_meat",
							"vegetable", "apple", "berries", "fish",
							"raw_meat", "raw_wolf_meat"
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
						if villager.AI_DEBUG:
							# Determinar fuente principal
							var source_types: Array = []
							if bm:
								for b in bm.placed_buildings:
									if not b.active: continue
									if b.type in ["camp", "granary"] and b.type not in source_types:
										source_types.append(b.type)
							print("[🏠 %s] Recogió comida ×%d (%s) de %s → a casa" % [
								villager.villager_name, taken, str(_food_carrying),
								str(source_types) if source_types.size() > 0 else "?"])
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
				if villager.AI_DEBUG:
					print("[🏠 %s] Recogió agua ×%d del pozo → llevando a casa" % [
						villager.villager_name, fetch_amount])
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
				villager.state_timer = 2.0
				return IdleState.new(villager)
				
	elif _phase == 1:
		# Validar que la casa sigue activa
		if (villager.home_ref == null) or not villager.home_ref.active:
			_return_to_global_pool()
			villager.state_timer = 2.0
			return IdleState.new(villager)
		villager._move_toward_target(delta, villager.BASE_SPEED)
		if villager._arrived():
			# Depositar en casa
			var bm = get_bm()
			var gm_ref = villager._gm
			if bm and villager.home_ref != null:
				if not _food_carrying.is_empty():
					# Depositar comida por tipo específico
					var total_deposited: int = 0
					for food_id in _food_carrying:
						var qty: int = _food_carrying[food_id]
						var left: int = bm.add_stored_resource(villager.home_ref, food_id, qty)
						total_deposited += qty - left
						# Sobrante: devolver al FoodManager con tipo original
						if left > 0:
							var fm = villager._fm
							if fm and fm.has_method("add_food_to_village"):
								fm.add_food_to_village(food_id, left)
					_food_carrying.clear()
					if total_deposited > 0 and gm_ref:
						gm_ref.game_notification.emit("🍖 %s abasteció comida en su hogar" % villager.villager_name, "info")
				else:
					# Recursos no-comida (water, wood)
					var left = bm.add_stored_resource(villager.home_ref, _resource_type, _amount_carrying)
					if left < _amount_carrying and gm_ref:
						const RESOURCE_ICONS: Dictionary = {
							"water": "💧", "wood": "🪵", "stone": "⛏️"
						}
						var icon: String = RESOURCE_ICONS.get(_resource_type, "📦")
						gm_ref.game_notification.emit("%s %s abasteció %s en su hogar" % [icon, villager.villager_name, _resource_type], "info")
					if left > 0:
						if gm_ref: gm_ref.add_resource(_resource_type, left)
				# Recalcular totales
				if gm_ref:
					gm_ref.recalc_resources()
			_amount_carrying = 0
			_food_carrying.clear()
			if villager.AI_DEBUG and villager.home_ref:
				print("[🏠 %s] Depositó en casa → stored:%s" % [
					villager.villager_name, str(villager.home_ref.stored)])
			villager.state_timer = 2.0
			return IdleState.new(villager)
			
	return null


## ═══════════════════════════════════════════════════════════
##  DRY: helpers para devolver recursos al pool global
## ═══════════════════════════════════════════════════════════

func _return_to_global_pool() -> void:
	"""Devolver todos los recursos que carga al pool global (timeout/casa destruida)."""
	# Devolver comida con tipo original
	if not _food_carrying.is_empty():
		var fm = villager._fm
		for food_id in _food_carrying:
			var qty: int = _food_carrying[food_id]
			if qty > 0 and fm and fm.has_method("add_food_to_village"):
				fm.add_food_to_village(food_id, qty)
		_food_carrying.clear()
		_amount_carrying = 0
		return
	
	# Devolver recursos no-comida
	if _amount_carrying <= 0: return
	if _resource_type == "water":
		# Agua del pozo es infinita, no devolver
		_amount_carrying = 0
		return
	var gm = villager._gm
	if gm: gm.add_resource(_resource_type, _amount_carrying)
	_amount_carrying = 0
