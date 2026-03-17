extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_job_registry.gd — Tests del registro de profesiones
##  Valida que todos los jobs tienen estados, herramientas, etc.
## ═══════════════════════════════════════════════════════════


# ═══ JOBS CATALOG ═══

func test_all_jobs_have_tool() -> void:
	for job_name in JobRegistry.JOBS:
		var data: Dictionary = JobRegistry.JOBS[job_name]
		assert_has(data, "tool", "Job '%s' debe tener campo 'tool'" % job_name)


func test_expected_jobs_exist() -> void:
	var expected: Array = ["lumberjack", "forager", "farmer", "miner", "watchman"]
	for job in expected:
		assert_true(JobRegistry.is_valid_job(job),
			"'%s' debe ser un job válido" % job)


func test_idle_is_not_valid_job() -> void:
	assert_false(JobRegistry.is_valid_job("idle"),
		"'idle' NO debe ser un job registrado")


func test_invalid_job() -> void:
	assert_false(JobRegistry.is_valid_job("astronaut"),
		"'astronaut' no existe")


# ═══ TOOLS ═══

func test_lumberjack_has_axe() -> void:
	assert_eq(JobRegistry.get_tool("lumberjack"), "axe")


func test_watchman_has_bow() -> void:
	assert_eq(JobRegistry.get_tool("watchman"), "bow")


func test_forager_has_no_tool() -> void:
	assert_eq(JobRegistry.get_tool("forager"), "none")


func test_unknown_job_tool_none() -> void:
	assert_eq(JobRegistry.get_tool("pirata"), "none",
		"Job inválido debe retornar 'none'")


# ═══ JOB ↔ BUILDING CONSISTENCY ═══

func test_all_job_buildings_use_registered_jobs() -> void:
	# Cada edificio con job_type en BuildingData3D debe estar registrado en JobRegistry
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var job_type: String = data.get("job_type", "")
		if job_type == "": continue
		assert_true(JobRegistry.is_valid_job(job_type),
			"Edificio '%s' tiene job_type '%s' que NO está en JobRegistry" % [btype, job_type])


func test_all_registered_jobs_have_building() -> void:
	# Cada job en JobRegistry debe tener al menos un edificio en BuildingData3D
	for job_name in JobRegistry.JOBS:
		var found: bool = false
		for btype in BuildingData3D.CATALOG:
			if BuildingData3D.CATALOG[btype].get("job_type", "") == job_name:
				found = true
				break
		assert_true(found,
			"Job '%s' no tiene edificio asociado en BuildingData3D" % job_name)
