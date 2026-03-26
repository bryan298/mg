extends GutTest

# ═══════════════════════════════════════════════════════════════════════════════
# TEST: JobRegistry — Registro de trabajos, estados de trabajo, herramientas
# ═══════════════════════════════════════════════════════════════════════════════

# ── Catálogo de trabajos ─────────────────────────────────────────────────────

func test_jobs_not_empty():
	assert_gt(JobRegistry.JOBS.size(), 0, "El registro de trabajos no debe estar vacío")

func test_all_known_jobs_exist():
	var expected: Array = [
		"lumberjack", "forager", "farmer", "miner", "watchman",
		"charcoal_burner", "sawyer", "smelter_worker", "smoker",
		"blacksmith", "hunter", "miller", "baker", "tanner"
	]
	for job_name in expected:
		assert_true(JobRegistry.is_valid_job(job_name), "%s debe ser un trabajo válido" % job_name)

func test_invalid_job_returns_false():
	assert_false(JobRegistry.is_valid_job("wizard"))
	assert_false(JobRegistry.is_valid_job("alchemist"))
	assert_false(JobRegistry.is_valid_job(""))

# ── Herramientas ─────────────────────────────────────────────────────────────

func test_lumberjack_has_axe():
	assert_eq(JobRegistry.get_tool("lumberjack"), "axe")

func test_watchman_has_bow():
	assert_eq(JobRegistry.get_tool("watchman"), "bow")

func test_hunter_has_bow():
	assert_eq(JobRegistry.get_tool("hunter"), "bow")

func test_farmer_has_no_tool():
	assert_eq(JobRegistry.get_tool("farmer"), "none")

func test_forager_has_no_tool():
	assert_eq(JobRegistry.get_tool("forager"), "none")

func test_unknown_job_tool_returns_none():
	assert_eq(JobRegistry.get_tool("nonexistent"), "none")

# ── Todos los jobs tienen la key "tool" ──────────────────────────────────────

func test_all_jobs_have_tool_key():
	for job_name in JobRegistry.JOBS:
		var data: Dictionary = JobRegistry.JOBS[job_name]
		assert_has(data, "tool", "%s debe tener key 'tool'" % job_name)

# ── Consistencia con BuildingData3D ──────────────────────────────────────────

func test_all_building_job_types_exist_in_registry():
	for btype in BuildingData3D.CATALOG:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var job_type: String = data.get("job_type", "")
		if job_type != "":
			assert_true(JobRegistry.is_valid_job(job_type),
				"El job_type '%s' del edificio '%s' debe existir en JobRegistry" % [job_type, btype])
