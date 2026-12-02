extends GutTest
## ═══════════════════════════════════════════════════════════════════════════════
## TEST: JobRegistry — Registro de trabajos y creación de estados de trabajo
## ═══════════════════════════════════════════════════════════════════════════════


# ═══════════════════════════════════════════════════════════════════════════════
# JOB VALIDATION
# ═══════════════════════════════════════════════════════════════════════════════

func test_is_valid_job_all_known_jobs():
	var known_jobs: Array = [
		"lumberjack", "forager", "farmer", "miner", "watchman",
		"charcoal_burner", "sawyer", "smelter_worker", "smoker",
		"blacksmith", "hunter", "miller", "baker", "tanner",
	]
	for j in known_jobs:
		assert_true(JobRegistry.is_valid_job(j), "Job '%s' debería ser válido" % j)

func test_is_valid_job_invalid():
	assert_false(JobRegistry.is_valid_job("idle"), "'idle' no es un job válido en el registro")
	assert_false(JobRegistry.is_valid_job("wizard"), "'wizard' no existe")
	assert_false(JobRegistry.is_valid_job(""), "Cadena vacía no es un job")
	assert_false(JobRegistry.is_valid_job("LUMBERJACK"), "Case-sensitive: 'LUMBERJACK' no es válido")


# ═══════════════════════════════════════════════════════════════════════════════
# JOB TOOLS
# ═══════════════════════════════════════════════════════════════════════════════

func test_get_tool_lumberjack():
	assert_eq(JobRegistry.get_tool("lumberjack"), "axe", "Leñador usa hacha")

func test_get_tool_watchman():
	assert_eq(JobRegistry.get_tool("watchman"), "bow", "Vigía usa arco")

func test_get_tool_hunter():
	assert_eq(JobRegistry.get_tool("hunter"), "bow", "Cazador usa arco")

func test_get_tool_farmer():
	assert_eq(JobRegistry.get_tool("farmer"), "none", "Granjero no tiene herramienta")

func test_get_tool_miner():
	assert_eq(JobRegistry.get_tool("miner"), "none", "Minero sin herramienta específica")

func test_get_tool_crafter_jobs():
	var crafter_jobs: Array = [
		"charcoal_burner", "sawyer", "smelter_worker",
		"smoker", "blacksmith", "miller", "baker", "tanner"
	]
	for j in crafter_jobs:
		assert_eq(JobRegistry.get_tool(j), "none", "'%s' no tiene herramienta" % j)

func test_get_tool_unknown_job():
	assert_eq(JobRegistry.get_tool("pirate"), "none",
		"Job desconocido retorna 'none' por defecto")


# ═══════════════════════════════════════════════════════════════════════════════
# STATE PATH MAPPING
# ═══════════════════════════════════════════════════════════════════════════════

func test_state_paths_all_jobs_have_paths():
	var jobs: Array = JobRegistry.JOBS.keys()
	for j in jobs:
		var path: String = JobRegistry._STATE_PATHS.get(j, "")
		assert_ne(path, "", "Job '%s' debería tener un STATE_PATH" % j)

func test_crafter_jobs_share_state():
	# Todos los crafters usan CrafterState.gd
	var crafter_jobs: Array = [
		"charcoal_burner", "sawyer", "smelter_worker",
		"smoker", "blacksmith", "miller", "baker", "tanner"
	]
	var expected_path: String = "res://scripts/entities/villagers/states/CrafterState.gd"
	for j in crafter_jobs:
		var path: String = JobRegistry._STATE_PATHS.get(j, "")
		assert_eq(path, expected_path, "'%s' debería usar CrafterState" % j)

func test_unique_state_paths():
	# Lumberjack, forager, farmer, miner, watchman, hunter usan estados únicos
	var unique_jobs: Dictionary = {
		"lumberjack": "LumberjackState",
		"forager":    "ForagerState",
		"farmer":     "FarmerState",
		"miner":      "MinerState",
		"watchman":   "WatchmanState",
		"hunter":     "HunterState",
	}
	for j in unique_jobs:
		var path: String = JobRegistry._STATE_PATHS.get(j, "")
		assert_true(path.contains(unique_jobs[j]),
			"'%s' debería contener '%s'" % [j, unique_jobs[j]])


# ═══════════════════════════════════════════════════════════════════════════════
# JOBS DATA INTEGRITY
# ═══════════════════════════════════════════════════════════════════════════════

func test_jobs_dict_not_empty():
	assert_gt(JobRegistry.JOBS.size(), 0, "JOBS no debería estar vacío")

func test_state_paths_count_matches_jobs():
	assert_eq(JobRegistry._STATE_PATHS.size(), JobRegistry.JOBS.size(),
		"Debería haber la misma cantidad de paths que de jobs")

func test_every_job_has_tool_key():
	for j in JobRegistry.JOBS:
		var job_data: Dictionary = JobRegistry.JOBS[j]
		assert_true(job_data.has("tool"),
			"Job '%s' debería tener key 'tool'" % j)
