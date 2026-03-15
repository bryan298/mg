extends Node
## ═══════════════════════════════════════════════════════════
##  FoodManager3D.gd — Gestor global de comida
##  Decay diario, estadísticas, API para aldeanos
## ═══════════════════════════════════════════════════════════

const _FDB = preload("res://scripts/food/FoodDatabase3D.gd")
const _FI = preload("res://scripts/food/FoodItem3D.gd")
const _FS = preload("res://scripts/food/FoodStorage3D.gd")

var _village_storage = null
var total_spoiled_today: int = 0
var total_food_eaten: int = 0


func _ready() -> void:
	_village_storage = _FS.new("camp", 50)
	# Comida inicial en pilas del suelo (Main.gd) — NO agregar aquí
	
	await get_tree().process_frame
	var svc = get_node_or_null("/root/Services")
	var gm = svc.game_manager if svc else get_node_or_null("/root/GameManager3D")
	if gm:
		gm.connect("day_changed", _on_day_changed)


func _on_day_changed(_day: int) -> void:
	var gm = get_node_or_null("/root/GameManager3D")
	var season: int = gm.season if gm else 0
	total_spoiled_today = 0
	var result: Dictionary = _village_storage.process_daily_decay(season)
	total_spoiled_today += result["spoiled_count"]
	if total_spoiled_today > 0 and gm:
		gm.game_notification.emit(
			"🗑️ %d alimentos se estropearon" % total_spoiled_today, "warning")


func villager_eat(villager: Node) -> Dictionary:
	"""Un aldeano intenta comer."""
	# Bug #23 fix: verificar que el aldeano esté vivo
	if not is_instance_valid(villager) or not villager.is_alive:
		return {"success": false, "reason": "dead_villager"}
	
	# Si el storage interno está vacío, intentar re-sincronizar desde edificios
	if not _village_storage.has_food():
		_resync_from_buildings()
	
	if _village_storage.has_food():
		var food = _village_storage.take_best_food(true)
		if food:
			var result: Dictionary = _apply_food_effects(villager, food)
			# Descontar del edificio también (sync dual storage)
			var gm = get_node_or_null("/root/GameManager3D")
			if gm:
				# Intentar gastar el tipo específico del building.stored
				var food_id: String = food.food_id
				if not gm.spend_resource(food_id, 1):
					# Fallback: intentar "food" genérico
					gm.spend_resource("food", 1)
				gm.recalc_resources()
			return result
	return {"success": false, "reason": "no_food"}


var _resync_cooldown: float = 0.0

func _resync_from_buildings() -> void:
	"""Re-llenar _village_storage desde building.stored cuando está desincronizado.
	Limpieza + rebuild completo para evitar duplicados."""
	# Cooldown para no recalcular cada frame
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _resync_cooldown < 5.0: return
	_resync_cooldown = now
	
	var gm = get_node_or_null("/root/GameManager3D")
	if not gm: return
	if gm.resources.get("food", 0) <= 0: return
	
	_sync_capacity()
	
	var bm = gm._get_bm()
	if not bm: return
	
	# Limpiar storage interno ANTES de rellenar (evitar duplicados)
	_village_storage.items.clear()
	
	# Recorrer edificios que almacenan comida (camp, granary)
	for b in bm.placed_buildings:
		var btype: String = b.get("type", "")
		if btype not in ["camp", "granary"]: continue
		if not b.get("active", false): continue
		var stored: Dictionary = b.get("stored", {})
		for res_key in stored:
			if res_key in gm.FOOD_TYPES and stored[res_key] > 0:
				_village_storage.add_food(res_key, stored[res_key])


func _apply_food_effects(villager: Node, food) -> Dictionary:
	if not is_instance_valid(villager) or not villager.needs:
		return {"success": false, "reason": "invalid_villager"}
	var effects: Dictionary = food.consume_one_serving()
	var data: Dictionary = _FDB.get_food(food.food_id)
	villager.needs.hunger += effects.get("nutrition", 0)
	villager.needs.energy += effects.get("energy", 0)
	villager.needs.health += effects.get("health", 0)
	villager.needs.happiness += effects.get("happiness", 0)
	# GAME-4: Efecto de calor de alimentos cocinados (sopa, estofado, etc.)
	var warmth_bonus: float = data.get("warmth", 0.0)
	if warmth_bonus > 0.0 and "warmth" in villager.needs:
		villager.needs.warmth = clampf(villager.needs.warmth + warmth_bonus, 0.0, 100.0)
	villager.needs.hunger = clampf(villager.needs.hunger, 0.0, 100.0)
	villager.needs.energy = clampf(villager.needs.energy, 0.0, 100.0)
	villager.needs.health = clampf(villager.needs.health, 0.0, 100.0)
	villager.needs.happiness = clampf(villager.needs.happiness, 0.0, 100.0)
	
	var sickness_chance: float = effects.get("sickness_chance", 0.0)
	if randf() < sickness_chance and not villager.needs.is_sick:
		villager.needs.is_sick = true
		villager.needs.sickness_type = "food_poisoning"
		villager.needs.sickness_timer = randf_range(3.0, 6.0)
	
	total_food_eaten += 1
	var leftover: int = maxi(food.quantity, 0)
	return {
		"success": true,
		"food_name": data.get("name", "?"),
		"food_icon": data.get("icon", "?"),
		"food_id": food.food_id,
		"leftover_servings": leftover
	}


func add_food_to_village(food_id: String, qty: int = 1) -> int:
	# Depositar comida en edificios via gm.add_resource()
	var gm = get_node_or_null("/root/GameManager3D")
	var added: int = 0
	if gm:
		var leftover: int = gm.add_resource(food_id, qty)
		added = qty - leftover
	else:
		added = qty
	# Mantener _village_storage en sync para tracking de tipos de comida
	if added > 0:
		_village_storage.add_food(food_id, added)
	return added


func add_wolf_meat_drop() -> void:
	add_food_to_village("raw_wolf_meat", 2)


func get_total_food_count() -> int:
	_sync_capacity()
	return _village_storage.get_total_items()


func _sync_capacity() -> void:
	"""Sincronizar capacidad interna con la capacidad real de edificios."""
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		var real_cap: int = gm.get_storage_cap("food")
		if real_cap > 0 and _village_storage.capacity != real_cap:
			_village_storage.capacity = real_cap

func get_village_storage():
	return _village_storage

func get_food_summary() -> Dictionary:
	"""Retorna {food_id: cantidad} de todos los alimentos almacenados."""
	var summary: Dictionary = {}
	for item in _village_storage.items:
		if item.quantity <= 0: continue
		summary[item.food_id] = summary.get(item.food_id, 0) + item.quantity
	return summary

func get_food_summary_text() -> String:
	var total: int = get_total_food_count()
	var fresh: float = _village_storage.get_average_freshness()
	return "🍖%d items | %.0f%% fresco" % [total, fresh]


# ═══ Bug #71 fix: Serialización (Save/Load) ═══

func serialize() -> Dictionary:
	var items_data: Array = []
	for item in _village_storage.items:
		if item.quantity <= 0: continue
		items_data.append({
			"food_id": item.food_id,
			"quantity": item.quantity,
			"freshness": item.freshness,
			"is_stored": item.is_stored,
			"spoil_days_left": item._spoil_days_left,
		})
	return {
		"storage_type": _village_storage.storage_type,
		"capacity": _village_storage.capacity,
		"items": items_data,
		"total_spoiled_today": total_spoiled_today,
		"total_food_eaten": total_food_eaten,
	}


func deserialize(data: Dictionary) -> void:
	# Recrear storage
	var s_type: String = data.get("storage_type", "camp")
	var s_cap: int = data.get("capacity", 50)
	_village_storage = _FS.new(s_type, s_cap)
	
	# Restaurar items con frescura real
	var items_data: Array = data.get("items", [])
	for id in items_data:
		var food_id: String = id.get("food_id", "")
		if food_id.is_empty(): continue
		var item = _FI.new(food_id, id.get("quantity", 1), id.get("is_stored", false))
		item.freshness = id.get("freshness", 100.0)
		item._spoil_days_left = id.get("spoil_days_left", 5.0)
		_village_storage.items.append(item)
	
	total_spoiled_today = data.get("total_spoiled_today", 0)
	total_food_eaten = data.get("total_food_eaten", 0)
	
	# Recalcular totales del HUD desde edificios
	var gm = get_node_or_null("/root/GameManager3D")
	if gm:
		gm.recalc_resources()
	
	if OS.is_debug_build():
		print("[FoodMgr] ✅ Restaurados %d items de comida (total: %d)" % [items_data.size(), get_total_food_count()])
