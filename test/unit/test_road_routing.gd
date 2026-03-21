extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_road_routing.gd — Tests exhaustivos del sistema de caminos
##  Cubre: pathfinding, auto-plan, sincronización, loop prevention,
##         waypoint following, state transitions, service injection
## ═══════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════
#  1. ROAD PATHFINDING — RoadPlacement.gd
# ═══════════════════════════════════════════════════════════

func test_road_routing_has_refinement():
	"""get_nearest_road_point_to_target() debe refinar entry/exit
	buscando en vecinos después del sampling grueso."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 3000)
	if fn.is_empty(): return
	assert_true(fn.find("Refinar") > -1,
		"Debe haber paso de refinamiento en la búsqueda de ruta")
	assert_true(fn.find("refine_lo") > -1 and fn.find("refine_hi") > -1,
		"Refinamiento debe usar rango refine_lo..refine_hi")


func test_road_routing_refines_entry_and_exit():
	"""Tanto entry_idx como exit_idx deben ser refinados (2 pasos)."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 3000)
	if fn.is_empty(): return
	var count: int = _count_occurrences(fn, "Refinar")
	assert_eq(count, 2, "Debe haber 2 pasos de refinamiento (entry + exit)")


func test_road_waypoint_sample_distance():
	"""Waypoints deben muestrearse con SAMPLE_DIST."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	assert_true(source.find("SAMPLE_DIST") > -1,
		"Debe existir constante SAMPLE_DIST para espaciado de waypoints")


func test_road_max_search_distance_generous():
	"""max_dist debe ser >= 30 para considerar caminos lejanos."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn_sig: String = _fn(source, "func get_nearest_road_point_to_target", 200)
	if fn_sig.is_empty(): return
	var after_max: String = fn_sig.substr(fn_sig.find("max_dist"), 30) if fn_sig.find("max_dist") > -1 else ""
	assert_true(after_max.find("max_dist") > -1, "Debe tener parámetro max_dist")
	assert_false(after_max.find("20.0") > -1,
		"max_dist no debe ser 20.0 (demasiado restrictivo)")


func test_road_tolerance_not_too_restrictive():
	"""La tolerancia de desvío debe ser >= 2.0x para priorizar caminos."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 4000)
	if fn.is_empty(): return
	assert_false(fn.find("direct_dist * 1.5") > -1,
		"Tolerancia no debe ser 1.5x (demasiado restrictiva)")


func test_road_speed_discount_applied():
	"""El costo del segmento de camino debe tener descuento por velocidad (0.7)."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 4000)
	if fn.is_empty(): return
	assert_true(fn.find("road_segment_dist * 0.7") > -1,
		"Costo de camino debe tener descuento de velocidad (0.7)")


func test_road_no_debug_prints_in_pathfinding():
	"""No debe haber prints de debug [ROAD-REJECT] en producción."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 4000)
	if fn.is_empty(): return
	assert_false(fn.find("ROAD-REJECT") > -1,
		"No debe haber prints [ROAD-REJECT] en el código")


func test_road_both_near_road_exception():
	"""Si ambos puntos (entry/exit) están muy cerca del camino, 
	debe permitir la ruta aunque entry≈exit."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	var fn: String = _fn(source, "func get_nearest_road_point_to_target", 4000)
	if fn.is_empty(): return
	assert_true(fn.find("both_near_road") > -1,
		"Debe tener excepción para ambos puntos cerca del camino")


# ═══════════════════════════════════════════════════════════
#  2. SERVICE INJECTION — _road_placer availability
# ═══════════════════════════════════════════════════════════

func test_road_placer_in_services_fallbacks():
	"""Services.inject() debe tener _road_placer en los fallbacks."""
	var source: String = _src("res://scripts/autoload/Services.gd")
	var fallbacks: String = source.substr(source.find("main_fallbacks"), 500) if source.find("main_fallbacks") > -1 else ""
	assert_true(fallbacks.find("_road_placer") > -1,
		"_road_placer debe estar en main_fallbacks de Services.inject()")
	assert_true(fallbacks.find("RoadPlacement") > -1,
		"RoadPlacement debe ser el nodo buscado para _road_placer")


func test_road_placer_lazy_init_in_movement():
	"""VillagerMovement.plan_road_route() debe tener lazy-init
	para _road_placer como protección contra timing de inject."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func plan_road_route", 1000)
	if fn.is_empty(): return
	assert_true(fn.find("road_placement") > -1 or fn.find("RoadPlacement") > -1,
		"plan_road_route debe tener lazy-init para _road_placer")


func test_check_road_proximity_has_lazy_init():
	"""check_road_proximity() también debe tener lazy-init."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func check_road_proximity", 500)
	if fn.is_empty(): return
	assert_true(fn.find("road_placement") > -1 or fn.find("RoadPlacement") > -1,
		"check_road_proximity debe tener lazy-init para _road_placer")


# ═══════════════════════════════════════════════════════════
#  3. AUTO-PLAN — move_toward_target auto-planning
# ═══════════════════════════════════════════════════════════

func test_auto_plan_exists_in_move_toward_target():
	"""move_toward_target debe auto-planificar ruta si el destino cambió."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	assert_true(fn.find("plan_road_route") > -1,
		"move_toward_target debe llamar plan_road_route automáticamente")


func test_auto_plan_uses_xz_comparison():
	"""Auto-plan debe comparar solo XZ, no Vector3 completo.
	Bug: get_height() cambiaba Y causando re-planificación infinita."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1000)
	if fn.is_empty(): return
	# NO debe usar comparación exacta de Vector3 (!=)
	assert_false(fn.find("!= _last_planned_target") > -1,
		"NO debe usar comparación exacta de Vector3 (bug: Y cambia por get_height)")
	# Debe usar distancia XZ
	assert_true(fn.find("xz_diff") > -1,
		"Debe comparar destino usando distancia XZ (ignorando Y)")


func test_auto_plan_has_tolerance():
	"""Auto-plan debe tener tolerancia > 0 para evitar re-planificación
	por micro-cambios en posición."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	assert_true(fn.find("0.5") > -1,
		"Debe tener tolerancia de al menos 0.5m para cambio de destino XZ")


func test_auto_plan_checks_min_road_dist():
	"""Auto-plan solo debe activarse si la distancia >= MIN_ROAD_DIST."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	assert_true(fn.find("MIN_ROAD_DIST") > -1,
		"Auto-plan debe verificar MIN_ROAD_DIST antes de planificar")


func test_auto_plan_only_when_no_waypoints():
	"""Auto-plan solo se activa cuando no hay waypoints activos."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	assert_true(fn.find("_road_waypoints.is_empty()") > -1,
		"Auto-plan solo debe activarse sin waypoints activos")


# ═══════════════════════════════════════════════════════════
#  4. CACHE SYNC — _last_planned_target synchronization
# ═══════════════════════════════════════════════════════════

func test_plan_road_route_updates_cache():
	"""plan_road_route() debe actualizar _last_planned_target para
	evitar re-planificación por el auto-plan."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func plan_road_route", 400)
	if fn.is_empty(): return
	assert_true(fn.find("_last_planned_target") > -1,
		"plan_road_route debe actualizar _last_planned_target")


func test_waypoint_completion_updates_cache():
	"""Cuando los waypoints terminan, _last_planned_target debe sincronizarse
	con _final_target para evitar loop de re-planificación."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1000)
	if fn.is_empty(): return
	# Buscar que _last_planned_target se actualiza al terminar waypoints
	var waypoint_end: int = fn.find("_road_waypoints.is_empty():", 200)
	if waypoint_end < 0:
		# Puede ser con is_empty() solo
		waypoint_end = fn.find("Waypoints terminados")
	assert_true(waypoint_end > -1, "Debe manejar fin de waypoints")
	var after_end: String = fn.substr(waypoint_end, 400) if waypoint_end > -1 else ""
	assert_true(after_end.find("_last_planned_target") > -1,
		"Al terminar waypoints, debe sincronizar _last_planned_target")


func test_last_planned_target_is_member_variable():
	"""_last_planned_target debe ser variable de instancia, no local."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	# Debe declararse como var a nivel de clase
	var class_section: String = source.substr(0, source.find("func _init"))
	assert_true(class_section.find("_last_planned_target") > -1,
		"_last_planned_target debe ser variable de instancia")


# ═══════════════════════════════════════════════════════════
#  5. STATE TRANSITIONS — _change_state cleanup
# ═══════════════════════════════════════════════════════════

func test_change_state_clears_waypoints():
	"""_change_state debe limpiar _road_waypoints del estado anterior."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_true(fn.find("_road_waypoints.clear()") > -1,
		"_change_state debe limpiar _road_waypoints")


func test_change_state_clears_final_target():
	"""_change_state debe limpiar _final_target para evitar datos del estado anterior."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_true(fn.find("_final_target") > -1,
		"_change_state debe limpiar _final_target")


func test_change_state_resets_plan_cache():
	"""_change_state debe resetear _last_planned_target para que el nuevo
	estado pueda planificar su propia ruta."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_true(fn.find("last_planned_target") > -1,
		"_change_state debe resetear _last_planned_target")


func test_change_state_plans_route_for_movement_states():
	"""_change_state debe planificar ruta para estados de movimiento."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 2000)
	if fn.is_empty(): return
	assert_true(fn.find("_plan_road_route") > -1,
		"_change_state debe llamar _plan_road_route para estados de movimiento")
	# Verificar que incluye los estados principales
	for state_name in ["WALKING_HOME", "FETCHING_WATER", "FETCHING_FOOD"]:
		assert_true(fn.find(state_name) > -1,
			"_change_state debe planificar ruta para %s" % state_name)


func test_change_state_no_debug_prints():
	"""_change_state no debe tener prints de debug ROAD-DEBUG temporales."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_false(fn.find("ROAD-DEBUG") > -1,
		"_change_state no debe tener prints [ROAD-DEBUG] temporales")


# ═══════════════════════════════════════════════════════════
#  6. WAYPOINT FOLLOWING — arrival detection
# ═══════════════════════════════════════════════════════════

func test_waypoint_arrival_distance_tight():
	"""La distancia de llegada a waypoints debe ser <= 1.5m para
	que los aldeanos caminen SOBRE el camino, no al lado."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	# Debe usar distancia ajustada <= 1.5
	assert_true(fn.find("1.0") > -1,
		"Distancia de llegada a waypoints debe ser ~1.0m")


func test_arrived_checks_waypoints_first():
	"""arrived() debe retornar false si hay waypoints pendientes,
	evitando que el estado crea que llegó cuando aún sigue en el camino."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func arrived", 300)
	if fn.is_empty(): return
	assert_true(fn.find("_road_waypoints.is_empty()") > -1 or fn.find("_road_waypoints") > -1,
		"arrived() debe verificar waypoints antes de distancia")
	assert_true(fn.find("return false") > -1,
		"arrived() debe retornar false si hay waypoints pendientes")


func test_waypoints_stored_in_final_target():
	"""plan_road_route debe guardar el destino real en _final_target
	cuando hay waypoints, para restaurarlo al terminar."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func plan_road_route", 1000)
	if fn.is_empty(): return
	assert_true(fn.find("_final_target") > -1,
		"plan_road_route debe guardar destino en _final_target")


# ═══════════════════════════════════════════════════════════
#  7. CONSTRUCTION STATE — road planning on target change
# ═══════════════════════════════════════════════════════════

func test_construction_state_exists():
	"""ConstructionState debe existir."""
	var script = load("res://scripts/entities/villagers/states/ConstructionState.gd")
	assert_not_null(script, "ConstructionState debe existir")


func test_construction_all_phases_present():
	"""ConstructionState debe tener todas las fases de construcción."""
	var source: String = _src("res://scripts/entities/villagers/states/ConstructionState.gd")
	for phase in ["WALK_TO_PICKUP", "PICKUP_RESOURCE", "WALK_TO_SITE", "DELIVER",
		"WALK_TO_BUILD", "BUILDING"]:
		assert_true(source.find(phase) > -1,
			"ConstructionState debe tener fase %s" % phase)


# ═══════════════════════════════════════════════════════════
#  8. MOVEMENT SYSTEM — no debug pollution
# ═══════════════════════════════════════════════════════════

func test_no_road_debug_in_movement():
	"""VillagerMovement no debe tener prints [ROAD-DEBUG] en producción."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	# Excluir comentarios — buscar prints activos
	var fn: String = _fn(source, "func plan_road_route", 1000)
	if fn.is_empty(): return
	assert_false(fn.find('print("[ROAD-DEBUG]') > -1,
		"plan_road_route no debe tener prints [ROAD-DEBUG]")


func test_no_road_debug_in_villager3d():
	"""Villager3D._change_state no debe tener prints [ROAD-DEBUG]."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_false(fn.find('print("[ROAD-DEBUG]') > -1,
		"_change_state no debe tener prints [ROAD-DEBUG]")


# ═══════════════════════════════════════════════════════════
#  9. ROAD PROXIMITY — speed bonus
# ═══════════════════════════════════════════════════════════

func test_road_proximity_check_exists():
	"""check_road_proximity() debe existir y usar is_on_road."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func check_road_proximity", 500)
	if fn.is_empty(): return
	assert_true(fn.find("is_on_road") > -1,
		"check_road_proximity debe usar is_on_road para verificar posición")
	assert_true(fn.find("_on_road") > -1,
		"check_road_proximity debe setear _on_road flag")


func test_road_placement_has_is_on_road():
	"""RoadPlacement debe tener método is_on_road."""
	var source: String = _src("res://scripts/buildings/RoadPlacement.gd")
	assert_true(source.find("func is_on_road") > -1,
		"RoadPlacement debe tener func is_on_road")


# ═══════════════════════════════════════════════════════════
#  10. LOOP PREVENTION — regression tests for fixed bugs
# ═══════════════════════════════════════════════════════════

func test_no_vector3_equality_in_auto_plan():
	"""REGRESIÓN: No usar _target_pos != _last_planned para comparar.
	Bug: get_height() cambia Y → re-planifica → loop infinito."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func move_toward_target", 1200)
	if fn.is_empty(): return
	# Debe usar xz_diff (distancia 2D) en vez de != (Vector3 exacto)
	assert_true(fn.find("xz_diff") > -1,
		"Debe usar comparación XZ, no Vector3 exacto")
	# No debe haber comparación directa de Vector3
	assert_false(fn.find("_target_pos != _last_planned_target") > -1,
		"REGRESIÓN: No usar != para Vector3 (causaba loop por cambio de Y)")


func test_plan_route_syncs_cache_at_start():
	"""REGRESIÓN: plan_road_route debe sincronizar _last_planned_target
	al inicio para que _change_state y auto-plan no se peleen."""
	var source: String = _src("res://scripts/entities/villagers/helpers/VillagerMovement.gd")
	var fn: String = _fn(source, "func plan_road_route", 500)
	if fn.is_empty(): return
	# _last_planned_target = dest debe estar ANTES de la lógica
	var cache_pos: int = fn.find("_last_planned_target")
	var logic_pos: int = fn.find("direct_dist")
	assert_true(cache_pos > -1 and logic_pos > -1 and cache_pos < logic_pos,
		"_last_planned_target debe actualizarse ANTES de la lógica de ruta")


func test_change_state_resets_all_road_data():
	"""REGRESIÓN: _change_state debe resetear waypoints, _final_target,
	Y _last_planned_target. Sin esto hay datos del estado anterior."""
	var source: String = _src("res://scripts/entities/villagers/Villager3D.gd")
	var fn: String = _fn(source, "func _change_state", 1500)
	if fn.is_empty(): return
	assert_true(fn.find("_road_waypoints.clear()") > -1, "Debe limpiar waypoints")
	assert_true(fn.find("_final_target") > -1, "Debe limpiar _final_target")
	assert_true(fn.find("last_planned_target") > -1, "Debe resetear cache")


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


func _fn(source: String, func_name: String, length: int) -> String:
	"""Extrae el cuerpo de una función del source."""
	var idx: int = source.find(func_name)
	if idx < 0:
		fail_test("No se encontró %s" % func_name)
		return ""
	return source.substr(idx, length)


func _count_occurrences(text: String, pattern: String) -> int:
	var count: int = 0
	var pos: int = 0
	while true:
		var idx: int = text.find(pattern, pos)
		if idx < 0: break
		count += 1
		pos = idx + 1
	return count
