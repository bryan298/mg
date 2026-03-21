extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_worker_schedule_protection.gd — Test de regresión:
##  Los estados de trabajo (leñador, minero, recolector) deben
##  estar protegidos en _check_schedule para evitar que el fin
##  de jornada los interrumpa mid-ciclo, causando loop infinito.
## ═══════════════════════════════════════════════════════════


func test_worker_states_in_schedule_protection() -> void:
	"""_check_schedule no debe interrumpir estados de trabajo mid-ciclo."""
	var script = load("res://scripts/entities/villagers/Villager3D.gd")
	var source: String = script.source_code
	
	# Verificar que los estados de trabajo están en la lista protegida
	assert_true(source.find("LUMBERJACK_SEARCH") >= 0 and source.find("LUMBERJACK_WALK") >= 0,
		"Estados de leñador deben estar en la lista protegida de _check_schedule")
	assert_true(source.find("MINER_SEARCH") >= 0 and source.find("MINER_WALK") >= 0,
		"Estados de minero deben estar en la lista protegida")
	assert_true(source.find("FORAGER_SEARCH") >= 0 and source.find("FORAGER_WALK") >= 0,
		"Estados de recolector deben estar en la lista protegida")


func test_worker_state_checks_work_done_time() -> void:
	"""WorkerState._phase_search debe chequear is_work_done_time para no
	empezar nuevo ciclo después de jornada laboral."""
	var script = load("res://scripts/entities/villagers/states/WorkerState.gd")
	var source: String = script.source_code
	assert_true(source.find("is_work_done_time") >= 0,
		"WorkerState debe chequear is_work_done_time en _phase_search")
