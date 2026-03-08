extends Node
## ═══════════════════════════════════════════════════════════
##  DebugMonitor.gd — Simulación a velocidad x5 (como el juego)
##  Rastrea TODO hasta que mueran los aldeanos
## ═══════════════════════════════════════════════════════════

var _gm: Node = null
var _vm: Node = null
var _fm: Node = null
var _meals_today: int = 0
var _deaths: Array[String] = []
var _day_events: Array[String] = []

func _ready() -> void:
	# NO tocar Engine.time_scale — acelerar el reloj del juego directamente
	# day_duration normal = 480s. Con 48s un día pasa en 48 seg reales (x10)
	
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	
	_gm = get_node_or_null("/root/GameManager3D")
	_vm = get_node_or_null("/root/Main/VillagerManager")
	_fm = get_node_or_null("/root/Main/FoodManager")
	
	var v_count: int = _vm.villagers.size() if _vm else 0
	
	# Acelerar: día de 480s → 48s (x10 velocidad de reloj)
	if _gm:
		_gm.day_duration = 48.0
	
	print("\n╔══════════════════════════════════════════════════╗")
	print("║  🔍 SIMULACIÓN x10 reloj — %d aldeanos          ║" % v_count)
	print("║  1 día game = 48 seg reales                     ║")
	print("╚══════════════════════════════════════════════════╝\n")
	
	if _gm:
		_gm.connect("day_changed", _on_day)
		_gm.connect("notification", _on_notification)


func _on_day(d: int) -> void:
	var food_count: int = _fm.get_total_food_count() if _fm else -1
	
	# Contar aldeanos vivos y muertos
	var alive: int = 0
	var dead: int = 0
	var villager_lines: String = ""
	
	if _vm:
		for v in _vm.villagers:
			if not is_instance_valid(v):
				dead += 1
				continue
			if not v.needs.is_alive:
				dead += 1
				if not (v.villager_name in _deaths):
					_deaths.append(v.villager_name)
					_day_events.append("💀 %s murió: %s" % [v.villager_name, v.needs.cause_of_death])
				continue
			alive += 1
			var st: String = v.current_state.get_state_name() if v.current_state else "?"
			var pc: int = v.pocket.get("food", []).size()
			var inv: int = 0
			for k in v.inventory: inv += v.inventory[k]
			villager_lines += "\n│   %-10s H:%-3.0f E:%-3.0f T:%-3.0f W:%-3.0f 📦%-2d 🎒%-1d [%s]" % [
				v.villager_name, v.needs.hunger, v.needs.energy,
				v.needs.thirst, v.needs.warmth, inv, pc, st
			]
	
	# Pilas suelo
	var piles = get_tree().get_nodes_in_group("resource_piles")
	var pile_total: int = 0
	for p in piles:
		if is_instance_valid(p): pile_total += p.get_meta("resource_amount", 0)
	
	print("\n┌─── 📅 DÍA %d (%s) ─── ❤️%d 💀%d ─────────────" % [d, _gm.get_season_name(), alive, dead])
	print("│ 🍖Almacén:%d  🪵%d 🪨%d  📦Pilas:%d  🍽️Comidas:%d" % [
		food_count, _gm.resources.get("wood", 0), _gm.resources.get("stone", 0),
		pile_total, _meals_today
	])
	if _day_events.size() > 0:
		for e in _day_events:
			print("│ %s" % e)
	print("│ Aldeanos:%s" % villager_lines)
	print("└──────────────────────────────────────────────")
	
	_meals_today = 0
	_day_events.clear()
	
	if alive == 0 and d > 1:
		print("\n╔══════════════════════════════════════════════════╗")
		print("║  💀 EXTINCIÓN — Día %d                          ║" % (d - 1))
		print("║  Duración real: ~%d min (%d seg)                ║" % [(d-1) * 8, (d-1) * 480])
		print("║  Muertes: %s" % str(_deaths))
		print("╚══════════════════════════════════════════════════╝")
		get_tree().quit()


func _on_notification(msg: String, _type: String) -> void:
	if "comió" in msg: _meals_today += 1
	if "hambre" in msg: _day_events.append("⚠️ " + msg)
	if "bolsillo" in msg: _day_events.append("🎒 " + msg)
	if "murió" in msg or "inanición" in msg: _day_events.append("💀 " + msg)
	if "estropearon" in msg: _day_events.append("🗑️ " + msg)


# Stubs para hooks en Villager3D y VillagerWork
func log_state_change(_vname: String, _from: String, _to: String) -> void:
	pass

func log_pickup(_vname: String, _res: String, _amt: int) -> void:
	pass

func log_meal_source(_source: String) -> void:
	pass
