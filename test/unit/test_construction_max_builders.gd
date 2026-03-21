extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_construction_max_builders.gd — Regresión: máximo 3 constructores
##  Bug: todos los aldeanos idle iban a construir simultaneamente
##  Fix: registrar builder inmediatamente en enter(), no al llegar
## ═══════════════════════════════════════════════════════════

const ConstructionStateClass = preload("res://scripts/entities/villagers/states/ConstructionState.gd")


func test_builder_registered_immediately_in_enter():
	"""ConstructionState.enter() debe registrar al villager en site.builders
	inmediatamente cuando entra en fase WALK_TO_BUILD, no al llegar."""
	# Verificar que el código de enter() contiene la línea de registro
	var source: String = _get_script_source("res://scripts/entities/villagers/states/ConstructionState.gd")
	
	# Buscar patrón: en enter(), después de WALK_TO_BUILD, se registra en builders
	var has_immediate_register: bool = source.find("_site.builders.append(villager)") > -1
	assert_true(has_immediate_register,
		"enter() debe registrar villager en site.builders inmediatamente")


func test_walk_to_build_does_not_re_register():
	"""La fase WALK_TO_BUILD al llegar NO debe re-agregar al builder,
	ya fue registrado en enter()."""
	var source: String = _get_script_source("res://scripts/entities/villagers/states/ConstructionState.gd")
	
	# En physics_update, buscar la sección donde WALK_TO_BUILD maneja arrived()
	# Debe verificar 'villager in builders' (ya registrado) en vez de append
	var physics_start: int = source.find("func physics_update")
	if physics_start < 0:
		fail_test("No se encontró physics_update en ConstructionState")
		return
	
	var physics_body: String = source.substr(physics_start, 8000)
	var walk_in_physics: int = physics_body.find("Phase.WALK_TO_BUILD:")
	if walk_in_physics < 0:
		fail_test("No se encontró Phase.WALK_TO_BUILD en physics_update")
		return
	
	var walk_section: String = physics_body.substr(walk_in_physics, 500)
	
	# Debe verificar que el villager YA está en builders
	assert_true(walk_section.find("villager in builders") > -1,
		"WALK_TO_BUILD arrival debe verificar que villager YA está en builders")


func test_deliver_to_build_transition_registers_builder():
	"""La transición DELIVER → WALK_TO_BUILD también debe registrar
	al builder inmediatamente."""
	var source: String = _get_script_source("res://scripts/entities/villagers/states/ConstructionState.gd")
	
	# Buscar la sección de entrega → build en physics_update
	var physics_start: int = source.find("func physics_update")
	if physics_start < 0:
		fail_test("No se encontró physics_update en ConstructionState")
		return
	
	var physics_body: String = source.substr(physics_start, 8000)
	var deliver_section: int = physics_body.find("Phase.DELIVER:")
	if deliver_section < 0:
		fail_test("No se encontró Phase.DELIVER en physics_update")
		return
	
	# El código después de DELIVER que hace WALK_TO_BUILD debe registrar builder
	var after_deliver: String = physics_body.substr(deliver_section, 3000)
	var walk_to_build_in_deliver: int = after_deliver.find("Phase.WALK_TO_BUILD")
	if walk_to_build_in_deliver < 0:
		fail_test("DELIVER no tiene transición a WALK_TO_BUILD")
		return
	
	# Después de esa transición, debe registrar en builders
	var transition_code: String = after_deliver.substr(walk_to_build_in_deliver, 400)
	assert_true(transition_code.find("_site.builders.append(villager)") > -1,
		"Transición DELIVER→WALK_TO_BUILD debe registrar builder inmediatamente")


func test_max_builders_is_respected_in_site_needing_builders():
	"""get_site_needing_builders() debe respetar max_builders
	contando builders registrados (incluyendo los en camino)."""
	var source: String = _get_script_source("res://scripts/buildings/ConstructionManager.gd")
	
	var fn_start: int = source.find("func get_site_needing_builders()")
	if fn_start < 0:
		fail_test("No se encontró get_site_needing_builders")
		return
	
	var fn_body: String = source.substr(fn_start, 500)
	# Debe verificar valid.size() < max_w
	assert_true(fn_body.find("valid.size() < max_w") > -1,
		"get_site_needing_builders debe comparar valid.size() < max_w")


func test_construction_site_default_max_builders():
	"""ConstructionSite.max_builders debe tener default de 3."""
	var site := ConstructionSite.new()
	assert_eq(site.max_builders, 3, "Default max_builders debe ser 3")


func _get_script_source(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f: return ""
	var content: String = f.get_as_text()
	f.close()
	return content
