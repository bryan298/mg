extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_game_simulation.gd — Simulaciones lógicas del juego
##  Simula escenarios completos usando datos REALES del catálogo
##  sin necesitar el motor gráfico ni la escena completa
## ═══════════════════════════════════════════════════════════


## ═══ HELPERS DE SIMULACIÓN ═══

## Simular un recurso pool global
class SimResources:
	var pool: Dictionary = {"wood": 50, "stone": 30, "food": 20}
	
	func add(res: String, amount: int) -> void:
		pool[res] = pool.get(res, 0) + amount
	
	func spend(res: String, amount: int) -> bool:
		if pool.get(res, 0) < amount: return false
		pool[res] -= amount
		return true
	
	func get_amount(res: String) -> int:
		return pool.get(res, 0)
	
	func can_afford(cost: Dictionary) -> bool:
		for res in cost:
			if pool.get(res, 0) < cost[res]: return false
		return true
	
	func pay(cost: Dictionary) -> bool:
		if not can_afford(cost): return false
		for res in cost:
			pool[res] -= cost[res]
		return true


## Simular un edificio construido
class SimBuilding:
	var type: String
	var data: Dictionary
	var stored: Dictionary = {}
	var workers: Array = []
	
	func _init(btype: String) -> void:
		type = btype
		data = BuildingData3D.get_building(btype)
		# Inicializar storage vacío
		for res in data.get("storage", {}):
			stored[res] = 0
	
	func storage_free(res: String) -> int:
		var max_cap: int = data.get("storage", {}).get(res, 0)
		return max_cap - stored.get(res, 0)
	
	func deposit(res: String, amount: int) -> int:
		var can_fit: int = storage_free(res)
		var deposited: int = mini(amount, can_fit)
		stored[res] = stored.get(res, 0) + deposited
		return deposited
	
	func withdraw(res: String, amount: int) -> int:
		var available: int = stored.get(res, 0)
		var taken: int = mini(amount, available)
		stored[res] -= taken
		return taken


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 1: Inicio del juego — construir primeras chozas
## ═══════════════════════════════════════════════════════════

func test_sim_early_game_building_order() -> void:
	gut.p("═══ SIMULACIÓN: Inicio del juego ═══")
	var res := SimResources.new()
	res.pool = {"wood": 50, "stone": 30}  # Recursos iniciales del camp
	gut.p("📦 Recursos iniciales: 🪵%d 🪨%d" % [res.get_amount("wood"), res.get_amount("stone")])
	
	# ¿Puedo construir una choza?
	var hut_cost: Dictionary = BuildingData3D.get_building("hut")["cost"]
	assert_true(res.can_afford(hut_cost), "Debo poder pagar una choza al inicio")
	res.pay(hut_cost)
	gut.p("🏠 Choza construida → 🪵%d 🪨%d" % [res.get_amount("wood"), res.get_amount("stone")])
	
	# ¿Puedo construir un leñador?
	var lj_cost: Dictionary = BuildingData3D.get_building("lumberjack")["cost"]
	assert_true(res.can_afford(lj_cost), "Debo poder pagar un leñador después de la choza")
	res.pay(lj_cost)
	gut.p("🪓 Leñador construido → 🪵%d 🪨%d" % [res.get_amount("wood"), res.get_amount("stone")])
	
	# ¿Puedo construir un minero?
	var miner_cost: Dictionary = BuildingData3D.get_building("miner_hut")["cost"]
	var can_miner: bool = res.can_afford(miner_cost)
	gut.p("⛏️ ¿Minero posible? %s → 🪵%d 🪨%d (necesita 🪵%d 🪨%d)" % [
		"SÍ" if can_miner else "NO",
		res.get_amount("wood"), res.get_amount("stone"),
		miner_cost["wood"], miner_cost["stone"]])
	
	# Verificar que no tenemos recursos negativos
	assert_true(res.get_amount("wood") >= 0, "Madera no negativa")
	assert_true(res.get_amount("stone") >= 0, "Piedra no negativa")
	gut.p("✅ Orden: Choza → Leñador → viable al inicio")


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 2: Producción de leña — ciclo del leñador
## ═══════════════════════════════════════════════════════════

func test_sim_lumberjack_production_cycle() -> void:
	gut.p("═══ SIMULACIÓN: Ciclo del leñador (5 minutos) ═══")
	
	var lj_hut := SimBuilding.new("lumberjack")
	var storehouse := SimBuilding.new("storehouse")
	var res := SimResources.new()
	res.pool = {"wood": 10, "stone": 10}
	
	# Simular 5 minutos de producción (1 viaje = ~30s ida+vuelta+talar)
	# WorkerState: buscar→caminar→talar→volver→depositar
	var wood_per_trip: int = 5  # ~5 madera por viaje
	var trip_time: float = 30.0  # ~30 segundos por viaje
	var sim_time: float = 300.0  # 5 minutos
	var trips: int = int(sim_time / trip_time)
	
	gut.p("⏱️ Simulando %d viajes en %.0f segundos" % [trips, sim_time])
	
	var total_wood: int = 0
	for i in trips:
		# Depositar en choza del leñador
		var deposited: int = lj_hut.deposit("wood", wood_per_trip)
		total_wood += deposited
		
		# Si la choza está llena, overflow al almacén
		if deposited < wood_per_trip:
			var overflow: int = wood_per_trip - deposited
			var to_sh: int = storehouse.deposit("wood", overflow)
			total_wood += to_sh - deposited + deposited  # ya contado arriba
			gut.p("  Viaje %d: +🪵%d → choza LLENA, overflow 🪵%d → almacén" % [
				i + 1, wood_per_trip, overflow])
		else:
			gut.p("  Viaje %d: +🪵%d → choza (%d/%d)" % [
				i + 1, deposited, lj_hut.stored["wood"],
				lj_hut.data["storage"]["wood"]])
	
	gut.p("📊 Resultado: choza=%d, almacén=%d, total producido=%d" % [
		lj_hut.stored["wood"], storehouse.stored["wood"], total_wood])
	assert_gt(total_wood, 0, "Debe haber producido madera")
	assert_true(lj_hut.stored["wood"] <= lj_hut.data["storage"]["wood"],
		"Choza no debe exceder capacidad")


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 3: Cadena completa — Leña → Carbón
## ═══════════════════════════════════════════════════════════

func test_sim_charcoal_production_chain() -> void:
	gut.p("═══ SIMULACIÓN: Cadena Leña → Carbón ═══")
	
	var storehouse := SimBuilding.new("storehouse")
	var kiln := SimBuilding.new("charcoal_kiln")
	
	# Empezar con 30 madera en el almacén
	storehouse.deposit("wood", 30)
	gut.p("📦 Almacén: 🪵%d" % storehouse.stored["wood"])
	
	var kiln_data: Dictionary = BuildingData3D.get_building("charcoal_kiln")
	var input_wood: int = kiln_data["input"]["wood"]       # 3
	var output_charcoal: int = kiln_data["output"]["charcoal"]  # 1
	var craft_time: float = kiln_data["craft_time"]         # 6.0
	
	gut.p("📋 Receta: 🪵×%d → 🛢×%d (%.0fs)" % [input_wood, output_charcoal, craft_time])
	
	var cycles: int = 0
	var total_time: float = 0.0
	var fetch_time: float = 20.0  # Ida y vuelta al almacén
	
	# Simular hasta que no haya más madera
	while storehouse.stored.get("wood", 0) >= input_wood:
		# 1. Carbonero va al almacén y toma madera
		var taken: int = storehouse.withdraw("wood", input_wood)
		if taken < input_wood:
			gut.p("  ❌ Sin madera suficiente en almacén")
			break
		
		# 2. Camina al horno + deposita + hornea
		total_time += fetch_time + craft_time
		
		# 3. Produce carbón
		kiln.deposit("charcoal", output_charcoal)
		cycles += 1
		
		gut.p("  Ciclo %d: 🪵%d→🛢%d | almacén: 🪵%d | horno: 🛢%d | ⏱️%.0fs" % [
			cycles, input_wood, output_charcoal,
			storehouse.stored.get("wood", 0),
			kiln.stored.get("charcoal", 0),
			total_time])
	
	gut.p("📊 Resultado final:")
	gut.p("  🪵 30 madera → 🛢 %d carbón en %.0fs (%.1f min)" % [
		kiln.stored.get("charcoal", 0), total_time, total_time / 60.0])
	gut.p("  Eficiencia: %.1f madera por carbón" % [30.0 / maxf(kiln.stored.get("charcoal", 0), 1)])
	
	assert_eq(cycles, 10, "30÷3 = 10 ciclos de producción")
	assert_eq(kiln.stored.get("charcoal", 0), 10, "10 ciclos × 1 = 10 carbón")
	assert_eq(storehouse.stored.get("wood", 0), 0, "Toda la madera consumida")


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 4: Cadena completa — Leña → Tablas
## ═══════════════════════════════════════════════════════════

func test_sim_sawmill_production_chain() -> void:
	gut.p("═══ SIMULACIÓN: Cadena Leña → Tablas ═══")
	
	var storehouse := SimBuilding.new("storehouse")
	var sawmill := SimBuilding.new("sawmill")
	
	storehouse.deposit("wood", 20)
	gut.p("📦 Almacén: 🪵%d" % storehouse.stored["wood"])
	
	var mill_data: Dictionary = BuildingData3D.get_building("sawmill")
	var input_wood: int = mill_data["input"]["wood"]       # 2
	var output_planks: int = mill_data["output"]["planks"]  # 3
	var craft_time: float = mill_data["craft_time"]         # 5.0
	
	gut.p("📋 Receta: 🪵×%d → 🪚×%d (%.0fs)" % [input_wood, output_planks, craft_time])
	
	var cycles: int = 0
	while storehouse.stored.get("wood", 0) >= input_wood:
		storehouse.withdraw("wood", input_wood)
		sawmill.deposit("planks", output_planks)
		cycles += 1
	
	gut.p("📊 Resultado: 🪵20 → 🪚%d tablas en %d ciclos" % [
		sawmill.stored.get("planks", 0), cycles])
	
	assert_eq(cycles, 10, "20÷2 = 10 ciclos")
	assert_eq(sawmill.stored.get("planks", 0), 30, "10 × 3 = 30 tablas")


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 5: ¿Alcanza para construir todo?
## ═══════════════════════════════════════════════════════════

func test_sim_can_i_build_everything() -> void:
	gut.p("═══ SIMULACIÓN: ¿Cuánto cuesta construir todo? ═══")
	
	var total_wood: int = 0
	var total_stone: int = 0
	var buildable: Array = BuildingData3D.get_buildable()
	
	gut.p("📋 Edificios construibles: %d" % buildable.size())
	
	for btype in buildable:
		var data: Dictionary = BuildingData3D.get_building(btype)
		var cost: Dictionary = data.get("cost", {})
		var max_count: int = data.get("max_count", 1)
		var w: int = cost.get("wood", 0) * max_count
		var s: int = cost.get("stone", 0) * max_count
		total_wood += w
		total_stone += s
		if w > 0 or s > 0:
			gut.p("  %s %s (×%d): 🪵%d 🪨%d" % [
				data.get("icon", ""), data.get("name", btype),
				max_count, w, s])
	
	gut.p("═══════════════════════════════")
	gut.p("📊 TOTAL para construir TODO: 🪵%d 🪨%d" % [total_wood, total_stone])
	gut.p("  Con 1 leñador (5/viaje, 2viajes/min): %.0f minutos" % [total_wood / 10.0])
	gut.p("  Con 2 leñadores: %.0f minutos" % [total_wood / 20.0])
	
	assert_gt(total_wood, 0)
	assert_gt(total_stone, 0)


## ═══════════════════════════════════════════════════════════
##  ESCENARIO 6: Competencia por madera — leñador vs carbonero vs aserradero
## ═══════════════════════════════════════════════════════════

func test_sim_wood_competition() -> void:
	gut.p("═══ SIMULACIÓN: Competencia por madera ═══")
	gut.p("1 Leñador produce 🪵, 1 Carbonero y 1 Aserrador la consumen")
	
	var storehouse := SimBuilding.new("storehouse")
	
	# Leñador produce ~10 madera/minuto (5 por viaje, 2 viajes/min)
	var wood_per_min: int = 10
	
	# Carbonero consume 3 madera cada 26s (ida 10 + vuelta 10 + craft 6)
	# = ~7 madera/min
	var charcoal_wood_per_min: float = 3.0 * (60.0 / 26.0)  # ~6.9
	
	# Aserradero consume 2 madera cada 25s (ida 10 + vuelta 10 + craft 5)
	# = ~4.8 madera/min
	var sawmill_wood_per_min: float = 2.0 * (60.0 / 25.0)  # ~4.8
	
	var total_demand: float = charcoal_wood_per_min + sawmill_wood_per_min
	var surplus: float = wood_per_min - total_demand
	
	gut.p("📊 Balance por minuto:")
	gut.p("  🪓 Leñador produce:     +🪵%.1f/min" % wood_per_min)
	gut.p("  🔥 Carbonero consume:    -🪵%.1f/min" % charcoal_wood_per_min)
	gut.p("  🪚 Aserradero consume:   -🪵%.1f/min" % sawmill_wood_per_min)
	gut.p("  ─────────────────────────")
	
	if surplus >= 0:
		gut.p("  ✅ Superávit: +🪵%.1f/min → alcanza" % surplus)
	else:
		gut.p("  ❌ DÉFICIT: 🪵%.1f/min → necesitas más leñadores!" % surplus)
		gut.p("  💡 Necesitas %d leñadores para suplir la demanda" % ceili(total_demand / wood_per_min))
	
	# Con 1 leñador NO alcanza para ambos
	assert_lt(surplus, 0.0, "1 leñador NO alcanza para carbonero + aserradero")
	
	# Con 2 leñadores SÍ alcanza
	var surplus_2lj: float = (wood_per_min * 2) - total_demand
	assert_gt(surplus_2lj, 0.0, "2 leñadores SÍ alcanzan")
	gut.p("  💡 Con 2 leñadores: +🪵%.1f/min superávit ✅" % surplus_2lj)
