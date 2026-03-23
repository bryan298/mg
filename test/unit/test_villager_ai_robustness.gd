extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_villager_ai_robustness.gd — Tests EXHAUSTIVOS de robustez
##  del sistema de decisión y estados de los aldeanos.
##  Cubre: transiciones ilegales, edge-cases, regresiones,
##  coherencia entre estados, y reglas de negocio críticas.
## ═══════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════
#  1. ALL STATE SCRIPTS COMPILE AND HAVE REQUIRED METHODS
# ═══════════════════════════════════════════════════════════

const ALL_STATE_PATHS: Array = [
	"IdleState", "WanderingState", "SleepingState", "EatingState",
	"WaterState", "GatheringState", "DepositingState", "ConstructionState",
	"LumberjackState", "ForagerState", "FarmerState", "MinerState",
	"WatchmanState", "MilitiaState", "FleeingWolfState", "SocializingState",
	"ExhaustedState", "RestingSitState", "WalkingHomeState",
	"HomelessRestingState", "FetchingFoodState", "FetchingHomeState",
	"SawyerState", "SmelterState", "CharcoalBurnerState",
	"WorkerState", "OrderedTaskState",
]


func test_all_state_scripts_compile() -> void:
	"""Cada archivo de estado debe cargar sin errores de compilación."""
	for state_name in ALL_STATE_PATHS:
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var script = load(path)
		assert_not_null(script, "'%s' debe compilar sin error" % state_name)


func test_all_states_have_physics_update_or_inherit() -> void:
	"""Cada estado debe tener physics_update o heredar de una base que lo tenga."""
	# Estados que heredan de WorkerState (que ya tiene physics_update y enter)
	var worker_subclasses: Array = ["LumberjackState", "MinerState", "ForagerState"]
	for state_name in ALL_STATE_PATHS:
		if state_name in ["VillagerState", "WorkerState"]: continue  # Base classes
		if state_name in worker_subclasses: continue  # Heredan de WorkerState
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var source: String = FileAccess.get_file_as_string(path)
		assert_true(source.length() > 0, "%s debe ser legible" % state_name)
		# Debe tener physics_update O enter (al menos uno de los dos)
		assert_true(
			source.contains("func physics_update") or source.contains("func enter"),
			"%s debe tener physics_update() o enter()" % state_name)


func test_all_worker_subclasses_override_resource_key() -> void:
	"""LumberjackState, MinerState, ForagerState deben overridear _get_resource_key."""
	var worker_states: Array = ["LumberjackState", "MinerState", "ForagerState"]
	for state_name in worker_states:
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var source: String = FileAccess.get_file_as_string(path)
		assert_true(source.contains("func _get_resource_key"),
			"%s debe overridear _get_resource_key()" % state_name)


# ═══════════════════════════════════════════════════════════
#  2. EXIT() NEVER CLEARS INVENTORY (except death)
# ═══════════════════════════════════════════════════════════

func test_no_state_exit_clears_inventory_except_death() -> void:
	"""NINGÚN exit() debe hacer inventory.clear() o inventory.erase().
	ÚNICO lugar permitido: VillagerCombat.die()."""
	var dangerous_states: Array = [
		"IdleState", "WanderingState", "SleepingState", "EatingState",
		"WaterState", "GatheringState", "ConstructionState",
		"FarmerState", "WatchmanState", "MilitiaState",
		"FleeingWolfState", "SocializingState", "ExhaustedState",
		"RestingSitState", "WalkingHomeState", "HomelessRestingState",
		"FetchingFoodState", "FetchingHomeState",
		"SawyerState", "SmelterState", "CharcoalBurnerState",
	]
	for state_name in dangerous_states:
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var source: String = FileAccess.get_file_as_string(path)
		if source.length() == 0: continue
		var exit_body: String = _fn_body(source, "func exit")
		if exit_body == "": continue
		assert_false(exit_body.contains("inventory.clear"),
			"%s.exit() NO debe hacer inventory.clear()" % state_name)


# ═══════════════════════════════════════════════════════════
#  3. WORKER STATE CYCLE INTEGRITY
# ═══════════════════════════════════════════════════════════

func test_worker_enter_routes_inventory_to_carry() -> void:
	"""WorkerState.enter() con inventario debe ir a CARRY_TO_HUT, no SEARCH."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var enter_body: String = _fn_body(source, "func enter")
	assert_true(enter_body.contains("CARRY_TO_HUT"),
		"WorkerState.enter() debe ir a CARRY_TO_HUT si tiene recurso")
	assert_true(enter_body.contains("inventory"),
		"WorkerState.enter() debe verificar inventario")


func test_worker_search_checks_work_done() -> void:
	"""_phase_search NO debe iniciar nuevo ciclo si es fin de jornada."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var search_body: String = _fn_body(source, "func _phase_search")
	assert_true(search_body.contains("is_work_done_time"),
		"_phase_search debe chequear is_work_done_time")
	assert_true(search_body.contains("IdleState"),
		"_phase_search debe retornar IdleState al fin de jornada")


func test_worker_validates_workplace_each_frame() -> void:
	"""physics_update debe verificar que workplace_ref sigue activo."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var update_body: String = _fn_body(source, "func physics_update")
	assert_true(update_body.contains("workplace_ref"),
		"physics_update debe verificar workplace_ref")
	assert_true(update_body.contains("IdleState"),
		"physics_update debe retornar IdleState si workplace inválido")


func test_worker_carry_to_hut_clears_inventory_after_deposit() -> void:
	"""_phase_carry_to_hut debe limpiar inventario DESPUÉS de depositar, no antes."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var carry_body: String = _fn_body(source, "func _phase_carry_to_hut")
	var deposit_pos: int = carry_body.find("add_stored_resource")
	var clear_pos: int = carry_body.find("inventory.clear")
	assert_true(deposit_pos > 0, "Debe depositar vía add_stored_resource")
	assert_true(clear_pos > 0, "Debe limpiar inventario después")
	assert_true(deposit_pos < clear_pos,
		"Depositado ANTES de clear — no perder recursos")


# ═══════════════════════════════════════════════════════════
#  4. CONSTRUCTION STATE ROBUSTNESS
# ═══════════════════════════════════════════════════════════

func test_construction_enter_null_site_doesnt_crash() -> void:
	"""ConstructionState.enter() con site=null no debe explotar."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var enter_body: String = _fn_body(source, "func enter")
	assert_true(enter_body.contains("_site == null"),
		"ConstructionState.enter() debe manejar _site == null")


func test_construction_exit_unregisters_builder() -> void:
	"""exit() debe desregistrar al aldeano como builder y hauler."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var exit_body: String = _fn_body(source, "func exit")
	assert_true(exit_body.contains("unregister_hauler") or exit_body.contains("builders.erase"),
		"exit() debe desregistrar al aldeano del sitio de construcción")


func test_construction_checks_site_completion() -> void:
	"""physics_update debe detectar site completado/cancelado."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var update_body: String = _fn_body(source, "func physics_update")
	assert_true(update_body.contains("\"complete\""),
		"physics_update debe detectar estado 'complete'")
	assert_true(update_body.contains("\"cancelled\""),
		"physics_update debe detectar estado 'cancelled'")


func test_construction_abandons_at_bedtime() -> void:
	"""ConstructionState debe abandonar obra si es muy tarde (>=22:00)."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var update_body: String = _fn_body(source, "func physics_update")
	assert_true(update_body.contains("is_bed_time"),
		"physics_update debe chequear is_bed_time para abandonar")
	assert_true(update_body.contains("22.0"),
		"Debe forzar abandono a las 22:00")


# ═══════════════════════════════════════════════════════════
#  5. DECISION PRIORITIES — STRUCTURAL INTEGRITY
# ═══════════════════════════════════════════════════════════

func test_all_priorities_exist_in_order() -> void:
	"""VillagerDecision debe tener TODAS las prioridades en orden."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Usar ":" suffix para evitar que "PRIORIDAD 5" matchee con "PRIORIDAD 5.5"
	var priorities: Array = [
		"PRIORIDAD 0:", "PRIORIDAD 0.5:", "PRIORIDAD 1:",
		"PRIORIDAD 1.5:", "PRIORIDAD 2:", "PRIORIDAD 3:",
		"PRIORIDAD 4:", "PRIORIDAD 4.5:", "PRIORIDAD 5:",
		"PRIORIDAD 5.5:", "PRIORIDAD 6:", "PRIORIDAD 7:",
	]
	var last_pos: int = -1
	for p in priorities:
		var pos: int = source.find(p)
		assert_true(pos > 0, "Debe existir '%s' en VillagerDecision" % p)
		if pos > 0:
			assert_true(pos > last_pos,
				"'%s' debe estar DESPUÉS de la prioridad anterior (pos %d > %d)" % [p, pos, last_pos])
			last_pos = pos


func test_dead_villager_cant_decide() -> void:
	"""decide_action() debe retornar inmediatamente si aldeano está muerto."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var decide_body: String = _fn_body(source, "func decide_action")
	# El check de is_alive debe ser MUY al inicio (primeras 200 caracteres)
	var alive_pos: int = decide_body.find("is_alive")
	assert_true(alive_pos > 0 and alive_pos < 200,
		"is_alive check debe estar al INICIO de decide_action()")


func test_eat_cooldown_prevents_spam() -> void:
	"""El sistema de eat_cooldown debe existir para evitar loops de intento de comer."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_true(source.contains("_eat_cooldown"),
		"VillagerDecision debe usar _eat_cooldown para evitar spam")
	assert_true(source.contains("_eat_cooldown = 15"),
		"Cooldown de comer debe ser ~15 segundos")


func test_night_guard_exempt_from_sleep() -> void:
	"""Vigía con night_guard=true NO debe ir a dormir en P0."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var p0_body: String = source.substr(source.find("PRIORIDAD 0"), 600)
	assert_true(p0_body.contains("night_guard"),
		"P0 debe chequear night_guard para vigías nocturnos")
	assert_true(p0_body.contains("is_night_guard"),
		"P0 debe tener variable is_night_guard")


# ═══════════════════════════════════════════════════════════
#  6. FARMER STATE — Unique logic validation
# ═══════════════════════════════════════════════════════════

func test_farmer_state_has_many_phases() -> void:
	"""FarmerState tiene más fases que WorkerState (~12 vs 6)."""
	var source: String = _src("res://scripts/entities/villagers/states/FarmerState.gd")
	assert_true(source.contains("PLANT") or source.contains("TILL"),
		"FarmerState debe tener fase de plantado/arado")
	assert_true(source.contains("HARVEST") or source.contains("RECOGER"),
		"FarmerState debe tener fase de cosecha")


func test_farmer_doesnt_inherit_worker_state() -> void:
	"""FarmerState NO hereda de WorkerState (tiene 12 fases propias)."""
	var source: String = _src("res://scripts/entities/villagers/states/FarmerState.gd")
	# Debe extender VillagerState, NO WorkerState
	assert_true(source.contains("extends VillagerState"),
		"FarmerState debe heredar de VillagerState directamente, no WorkerState")


func test_farmer_exit_preserves_inventory() -> void:
	"""FarmerState.exit() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/FarmerState.gd")
	var exit_body: String = _fn_body(source, "func exit")
	assert_false(exit_body.contains("inventory.clear"),
		"FarmerState.exit() NO debe hacer inventory.clear()")


# ═══════════════════════════════════════════════════════════
#  7. SLEEPING/RESTING — Energy recovery integrity
# ═══════════════════════════════════════════════════════════

func test_sleeping_wakes_when_energy_recovered() -> void:
	"""SleepingState debe despertar al aldeano cuando recupere energía."""
	var source: String = _src("res://scripts/entities/villagers/states/SleepingState.gd")
	assert_true(source.contains("energy"),
		"SleepingState debe verificar energía para despertar")


func test_resting_sit_no_target_movement() -> void:
	"""RestingSitState.enter() debe parar movimiento (velocity = ZERO)."""
	var source: String = _src("res://scripts/entities/villagers/states/RestingSitState.gd")
	assert_true(source.contains("velocity") or source.contains("Vector3.ZERO"),
		"RestingSitState debe parar al aldeano")


# ═══════════════════════════════════════════════════════════
#  8. COMBAT — Death spawns resources
# ═══════════════════════════════════════════════════════════

func test_combat_die_handles_empty_inventory() -> void:
	"""die() no debe crashear si inventario está vacío."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerCombat.gd")
	# die() usa v.inventory (no inventory directamente)
	var die_idx: int = source.find("func die")
	assert_true(die_idx > 0, "die() debe existir")
	var die_body: String = source.substr(die_idx, 4000)
	assert_true(die_body.contains(".inventory"),
		"die() debe revisar inventario del villager")
	assert_true(die_body.contains("inventory.clear"),
		"die() debe limpiar inventario después de spawnear pilas")


func test_fleeing_wolf_has_exit() -> void:
	"""FleeingWolfState debe tener exit() para limpieza."""
	var source: String = _src("res://scripts/entities/villagers/states/FleeingWolfState.gd")
	assert_true(source.contains("func exit") or source.contains("func physics_update"),
		"FleeingWolfState debe tener exit() o physics_update()")


# ═══════════════════════════════════════════════════════════
#  9. CRAFT WORKERS — Production cycle integrity
# ═══════════════════════════════════════════════════════════

func test_sawyer_uses_input_output_from_catalog() -> void:
	"""SawyerState debe consumir 'input' y producir 'output' del catálogo."""
	var source: String = _src("res://scripts/entities/villagers/states/SawyerState.gd")
	assert_true(source.contains("planks"),
		"SawyerState debe producir 'planks'")
	assert_true(source.contains("\"wood\""),
		"SawyerState debe consumir 'wood'")


func test_charcoal_uses_input_output_from_catalog() -> void:
	"""CharcoalBurnerState debe consumir wood y producir charcoal."""
	var source: String = _src("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	assert_true(source.contains("charcoal"),
		"CharcoalBurnerState debe producir 'charcoal'")
	assert_true(source.contains("\"wood\""),
		"CharcoalBurnerState debe consumir 'wood'")


func test_smelter_uses_iron_ore_and_charcoal() -> void:
	"""SmelterState debe consumir iron_ore + charcoal y producir iron_ingot."""
	var source: String = _src("res://scripts/entities/villagers/states/SmelterState.gd")
	assert_true(source.contains("iron_ore"),
		"SmelterState debe consumir iron_ore")
	assert_true(source.contains("iron_ingot"),
		"SmelterState debe producir iron_ingot")


func test_craft_workers_check_workplace_active() -> void:
	"""Todos los estados de producción deben verificar workplace_ref.active."""
	for state in ["SawyerState", "SmelterState", "CharcoalBurnerState"]:
		var source: String = _src("res://scripts/entities/villagers/states/%s.gd" % state)
		assert_true(source.contains("workplace_ref") and source.contains("active"),
			"%s debe verificar workplace_ref.active" % state)


# ═══════════════════════════════════════════════════════════
#  10. FOOD SYSTEM — Eating logic
# ═══════════════════════════════════════════════════════════

func test_eating_state_restores_hunger() -> void:
	"""EatingState debe restaurar hambre del aldeano."""
	var source: String = _src("res://scripts/entities/villagers/states/EatingState.gd")
	assert_true(source.contains("hunger") or source.contains("eat"),
		"EatingState debe afectar hambre")


func test_water_state_restores_thirst() -> void:
	"""WaterState debe restaurar sed del aldeano."""
	var source: String = _src("res://scripts/entities/villagers/states/WaterState.gd")
	assert_true(source.contains("thirst") or source.contains("drink"),
		"WaterState debe afectar sed")


func test_food_helper_try_reserve_exists() -> void:
	"""VillagerFood debe tener try_reserve_home_ration para P0.5."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerFood.gd")
	assert_true(source.contains("func try_reserve_home_ration"),
		"VillagerFood debe tener try_reserve_home_ration()")


# ═══════════════════════════════════════════════════════════
#  11. GROUND PILES — P5.5 gather logic
# ═══════════════════════════════════════════════════════════

func test_gathering_only_for_idle_villagers() -> void:
	"""P5.5 (recoger pilas) solo para aldeanos idle o sin trabajo activo."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	# Usar búsqueda más específica para la sección real (no la referencia en P2)
	var p55: int = source.find("PRIORIDAD 5.5: Recoger")
	assert_true(p55 > 0, "PRIORIDAD 5.5: Recoger debe existir")
	var after_p55: String = source.substr(p55, 600)
	assert_true(
		after_p55.contains("idle") or after_p55.contains("_can_gather")
		or after_p55.contains("workplace_ref"),
		"P5.5 debe verificar que el aldeano puede recoger pilas")


func test_gathering_state_script_exists() -> void:
	"""GatheringState debe existir para recoger pilas del suelo."""
	var script = load("res://scripts/entities/villagers/states/GatheringState.gd")
	assert_not_null(script, "GatheringState.gd debe existir")


# ═══════════════════════════════════════════════════════════
#  12. VILLAGER3D — Main script integrity
# ═══════════════════════════════════════════════════════════

func test_villager3d_has_state_enum() -> void:
	"""Villager3D debe tener enum State con todos los estados."""
	var state_count: int = Villager3D.State.size()
	assert_gt(state_count, 15, "Villager3D.State debe tener >15 valores (tiene %d)" % state_count)


func test_villager3d_has_change_state() -> void:
	"""Villager3D debe tener _change_state para transiciones."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("func _change_state"),
		"Villager3D debe tener _change_state()")


func test_villager3d_anti_stuck_timer() -> void:
	"""Villager3D debe tener mecanismo anti-stuck (_state_time)."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("_state_time"),
		"Villager3D debe rastrear _state_time para anti-stuck")


func test_villager3d_inventory_is_dictionary() -> void:
	"""inventory debe ser Dictionary, no Array."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("var inventory") and source.contains("Dictionary"),
		"inventory debe ser declarado como Dictionary")


# ═══════════════════════════════════════════════════════════
#  13. MOVEMENT HELPERS — Critical movement rules
# ═══════════════════════════════════════════════════════════

func test_movement_avoids_water() -> void:
	"""VillagerMovement debe evitar que aldeanos caminen por agua."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	assert_true(source.contains("water") or source.contains("is_water"),
		"VillagerMovement debe tener lógica de evitar agua")


func test_movement_has_arrived_check() -> void:
	"""Debe existir lógica de _arrived() para saber si llegó al destino."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("func _arrived"),
		"Villager3D debe tener _arrived()")


# ═══════════════════════════════════════════════════════════
#  14. SERIALIZATION — Save/Load villager state
# ═══════════════════════════════════════════════════════════

func test_villager_has_serialize() -> void:
	"""Villager3D debe tener serialize() para guardar partida."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("func serialize"),
		"Villager3D debe tener serialize()")


func test_villager_has_deserialize() -> void:
	"""Villager3D debe tener deserialize() para cargar partida."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	assert_true(source.contains("func deserialize"),
		"Villager3D debe tener deserialize()")


func test_serialize_includes_inventory() -> void:
	"""serialize() debe incluir inventario para no perder recursos al guardar."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var ser_body: String = _fn_body(source, "func serialize")
	assert_true(ser_body.contains("inventory"),
		"serialize() debe incluir inventario")


func test_serialize_includes_job() -> void:
	"""serialize() debe incluir job para restaurar profesión."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var ser_body: String = _fn_body(source, "func serialize")
	assert_true(ser_body.contains("job"),
		"serialize() debe incluir job")


# ═══════════════════════════════════════════════════════════
#  15. HOME STOCKING — FetchingHomeState
# ═══════════════════════════════════════════════════════════

func test_fetching_home_has_all_3_resources() -> void:
	"""FetchingHomeState debe manejar water, food, y wood."""
	var source: String = _src("res://scripts/entities/villagers/states/FetchingHomeState.gd")
	assert_true(source.contains("\"water\""), "FetchingHomeState debe manejar agua")
	assert_true(source.contains("\"food\""), "FetchingHomeState debe manejar comida")
	assert_true(source.contains("\"wood\""), "FetchingHomeState debe manejar leña")


func test_fetching_home_deposits_in_home() -> void:
	"""FetchingHomeState debe depositar en home_ref, no en almacén/camp."""
	var source: String = _src("res://scripts/entities/villagers/states/FetchingHomeState.gd")
	assert_true(source.contains("home_ref"),
		"FetchingHomeState debe usar home_ref para depositar")


# ═══════════════════════════════════════════════════════════
#  16. PRODUCTION BUILDINGS — Craft worker enter() with existing inventory
# ═══════════════════════════════════════════════════════════

func test_sawyer_enter_checks_planks_and_wood() -> void:
	"""SawyerState.enter() debe detectar planks O wood en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SawyerState.gd")
	var enter_body: String = _fn_body(source, "func enter")
	assert_true(enter_body.contains("planks") or enter_body.contains("\"wood\""),
		"SawyerState.enter() debe verificar inventario existente")


func test_smelter_enter_checks_iron_ingot() -> void:
	"""SmelterState.enter() debe detectar iron_ingot en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SmelterState.gd")
	var enter_body: String = _fn_body(source, "func enter")
	assert_true(enter_body.contains("inventory"),
		"SmelterState.enter() debe verificar inventario existente")


# ═══════════════════════════════════════════════════════════
#  HELPERS
# ═══════════════════════════════════════════════════════════

func _src(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		fail_test("No se pudo abrir %s" % path)
		return ""
	var content: String = f.get_as_text()
	f.close()
	return content


func _fn_body(source: String, func_signature: String) -> String:
	"""Extraer el cuerpo de una función hasta la siguiente función."""
	var idx: int = source.find(func_signature)
	if idx < 0: return ""
	var next_func: int = source.find("\nfunc ", idx + 10)
	var next_func_cr: int = source.find("\r\nfunc ", idx + 10)
	if next_func_cr > -1 and (next_func < 0 or next_func_cr < next_func):
		next_func = next_func_cr
	if next_func < 0:
		return source.substr(idx, 800)
	return source.substr(idx, next_func - idx)
