extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_inventory_preservation.gd — Tests EXHAUSTIVOS de preservación de inventario
##  Regla: NINGÚN estado debe borrar inventario excepto al depositar
##  voluntariamente en su destino (choza/almacén/sitio de construcción)
##  o al morir (spawn resource pile).
## ═══════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════
#  1. EXIT FUNCTIONS — Ningún exit() borra inventario
# ═══════════════════════════════════════════════════════════

func test_worker_exit_preserves_inventory():
	"""WorkerState.exit() NO debe borrar el inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("inventory.clear") or section.contains("inventory.erase"),
		"WorkerState.exit() NO debe borrar inventario")
	assert_true(section.contains("PRESERVA"),
		"WorkerState.exit() debe indicar que preserva inventario")


func test_construction_exit_preserves_inventory():
	"""ConstructionState.exit() NO debe borrar inventario (excepto en _abandon_delivery)."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("inventory.clear"),
		"ConstructionState.exit() NO debe hacer inventory.clear()")


func test_farmer_exit_preserves_inventory():
	"""FarmerState.exit() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/FarmerState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("inventory.erase") or section.contains("inventory.clear"),
		"FarmerState.exit() NO debe borrar inventario")


func test_smelter_exit_preserves_inventory():
	"""SmelterState.exit() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SmelterState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_true(section.contains("PRESERVA"),
		"SmelterState.exit() debe indicar que preserva inventario")


func test_sawyer_exit_preserves_inventory():
	"""SawyerState.exit() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SawyerState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("inventory.clear") or section.contains("inventory.erase"),
		"SawyerState.exit() NO debe borrar inventario")


func test_charcoal_exit_preserves_inventory():
	"""CharcoalBurnerState.exit() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("inventory.clear") or section.contains("inventory.erase"),
		"CharcoalBurnerState.exit() NO debe borrar inventario")


# ═══════════════════════════════════════════════════════════
#  2. SLEEPING/RESTING — NO tocan inventario
# ═══════════════════════════════════════════════════════════

func test_sleeping_enter_no_deposit():
	"""SleepingState.enter() NO debe depositar inventario.
	REGRESIÓN: antes llamaba _deposit_inventory() causando pérdida de materiales."""
	var source: String = _src("res://scripts/entities/villagers/states/SleepingState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_false(section.contains("deposit_inventory"),
		"SleepingState.enter() NO debe depositar inventario")
	assert_false(section.contains("inventory.clear"),
		"SleepingState.enter() NO debe borrar inventario")


func test_sleeping_exit_no_deposit():
	"""SleepingState.exit() NO debe depositar inventario.
	REGRESIÓN: antes llamaba _deposit_inventory() al despertar."""
	var source: String = _src("res://scripts/entities/villagers/states/SleepingState.gd")
	var section: String = _fn_body(source, "func exit")
	assert_false(section.contains("deposit_inventory"),
		"SleepingState.exit() NO debe depositar inventario")


func test_resting_sit_no_inventory_touch():
	"""RestingSitState NO debe tocar el inventario en ninguna parte."""
	var source: String = _src("res://scripts/entities/villagers/states/RestingSitState.gd")
	assert_false(source.contains("inventory"),
		"RestingSitState NO debe mencionar 'inventory' en absoluto")


func test_homeless_resting_no_inventory_touch():
	"""HomelessRestingState NO debe tocar el inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/HomelessRestingState.gd")
	assert_false(source.contains("inventory"),
		"HomelessRestingState NO debe mencionar 'inventory'")


# ═══════════════════════════════════════════════════════════
#  3. IDLE STATE — NO deposita automáticamente
# ═══════════════════════════════════════════════════════════

func test_idle_enter_no_deposit():
	"""IdleState.enter() NO debe depositar inventario.
	REGRESIÓN: antes depositaba automáticamente si estaba cerca del camp."""
	var source: String = _src("res://scripts/entities/villagers/states/IdleState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_false(section.contains("deposit_inventory"),
		"IdleState.enter() NO debe depositar inventario")


# ═══════════════════════════════════════════════════════════
#  4. DECIDE_ACTION — NO deposita
# ═══════════════════════════════════════════════════════════

func test_decide_action_no_deposit():
	"""decide_action() NO debe depositar inventario.
	REGRESIÓN: PRIORIDAD 1.8 llamaba deposit_inventory() causando pérdida."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	var before_p2: String = source.substr(0, source.find("PRIORIDAD 2"))
	assert_false(before_p2.contains("deposit_inventory"),
		"decide_action() NO debe llamar deposit_inventory antes de PRIORIDAD 2")


func test_decide_action_no_inventory_clear():
	"""decide_action() NUNCA debe hacer inventory.clear() o inventory.erase()."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerDecision.gd")
	assert_false(source.contains("inventory.clear()"),
		"decide_action() NO debe hacer inventory.clear()")
	assert_false(source.contains("inventory.erase"),
		"decide_action() NO debe hacer inventory.erase()")


# ═══════════════════════════════════════════════════════════
#  5. ENTER FUNCTIONS — Re-entrada con inventario
# ═══════════════════════════════════════════════════════════

func test_worker_enter_handles_existing_inventory():
	"""WorkerState.enter() debe detectar inventario existente y resumir."""
	var source: String = _src("res://scripts/entities/villagers/states/WorkerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("inventory"),
		"WorkerState.enter() debe verificar inventario existente")
	assert_true(section.contains("CARRY_TO_HUT"),
		"WorkerState.enter() debe ir a CARRY_TO_HUT si tiene recurso")


func test_construction_enter_handles_existing_inventory():
	"""ConstructionState.enter() debe detectar inventario y entregar directo.
	REGRESIÓN: antes ignoraba inventario y mandaba al almacén by default."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("inventory"),
		"ConstructionState.enter() debe verificar inventario")
	assert_true(section.contains("WALK_TO_SITE"),
		"ConstructionState.enter() debe ir directo a WALK_TO_SITE con inventario")


func test_farmer_enter_handles_existing_inventory():
	"""FarmerState.enter() debe detectar comida en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/FarmerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("inventory"),
		"FarmerState.enter() debe verificar inventario")
	assert_true(section.contains("CARRY_TO_HUT"),
		"FarmerState.enter() debe ir a CARRY_TO_HUT si tiene cosecha")


func test_smelter_enter_handles_existing_inventory():
	"""SmelterState.enter() debe detectar iron_ore/charcoal en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SmelterState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("inventory"),
		"SmelterState.enter() debe verificar inventario")
	assert_true(section.contains("WALK_TO_SMELTER"),
		"SmelterState.enter() debe ir a WALK_TO_SMELTER si tiene materiales")


func test_sawyer_enter_handles_planks_inventory():
	"""SawyerState.enter() debe detectar tablas en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SawyerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("planks"),
		"SawyerState.enter() debe verificar 'planks' en inventario")
	assert_true(section.contains("WALK_TO_DEPOSIT"),
		"SawyerState.enter() debe ir a depositar si tiene tablas")


func test_sawyer_enter_handles_wood_inventory():
	"""SawyerState.enter() debe detectar leña en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/SawyerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("\"wood\""),
		"SawyerState.enter() debe verificar 'wood' en inventario")
	assert_true(section.contains("WALK_TO_MILL"),
		"SawyerState.enter() debe ir a WALK_TO_MILL si tiene leña")


func test_charcoal_enter_handles_charcoal_inventory():
	"""CharcoalBurnerState.enter() debe detectar carbón en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("charcoal"),
		"CharcoalBurnerState.enter() debe verificar 'charcoal' en inventario")


func test_charcoal_enter_handles_wood_inventory():
	"""CharcoalBurnerState.enter() debe detectar leña en inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
	var section: String = _fn_body(source, "func enter")
	assert_true(section.contains("\"wood\""),
		"CharcoalBurnerState.enter() debe verificar 'wood' en inventario")


# ═══════════════════════════════════════════════════════════
#  6. DEATH — Único caso legítimo para borrar inventario
# ═══════════════════════════════════════════════════════════

func test_death_spawns_resource_piles():
	"""VillagerCombat.die() es el ÚNICO lugar que debe borrar inventario,
	spawneando pilas de recursos en el suelo."""
	var source: String = FileAccess.get_file_as_string(
		"res://scripts/entities/villagers/helpers/VillagerCombat.gd")
	assert_true(source.length() > 0, "VillagerCombat.gd debe existir")
	var die_start: int = source.find("func die")
	assert_true(die_start > -1, "VillagerCombat debe tener func die()")
	if die_start < 0: return
	var die_body: String = source.substr(die_start, 5000)
	assert_true(die_body.contains("spawn_resource_pile"),
		"die() debe spawnear pilas de recursos del inventario")
	assert_true(die_body.contains("inventory.clear"),
		"die() debe limpiar inventario DESPUÉS de spawnear pilas")


# ═══════════════════════════════════════════════════════════
#  7. ABANDON DELIVERY — NO borra inventario
# ═══════════════════════════════════════════════════════════

func test_abandon_delivery_preserves_inventory():
	"""_abandon_delivery() NO debe borrar inventario."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	var section: String = _fn_body(source, "func _abandon_delivery")
	assert_true(section.contains("PRESERVA"),
		"_abandon_delivery() debe indicar que preserva inventario")
	assert_false(section.contains("inventory.erase"),
		"_abandon_delivery() NO debe borrar inventario")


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
	if idx < 0:
		fail_test("No se encontró %s" % func_signature)
		return ""
	# Buscar el inicio de la siguiente función (manejar LF y CRLF)
	var next_func: int = source.find("\nfunc ", idx + 10)
	var next_func_cr: int = source.find("\r\nfunc ", idx + 10)
	if next_func_cr > -1 and (next_func < 0 or next_func_cr < next_func):
		next_func = next_func_cr
	if next_func < 0:
		return source.substr(idx, 800)
	return source.substr(idx, next_func - idx)
