extends GutTest
## ═══════════════════════════════════════════════════════════
##  test_system_consistency.gd — Tests de integración
##  Verifican que los sistemas son consistentes entre sí
## ═══════════════════════════════════════════════════════════


# ═══ FOOD TYPES SYNC ═══
# ResourceManager.FOOD_TYPES debe ser consistente con FoodDatabase3D.FOODS

func test_resource_food_types_in_food_db() -> void:
	for ft in ResourceManager.FOOD_TYPES:
		if ft == "fish": continue  # fish aún no está en FoodDatabase3D
		var data: Dictionary = FoodDatabase3D.get_food(ft)
		assert_ne(data.size(), 0,
			"FOOD_TYPE '%s' debe existir en FoodDatabase3D" % ft)


func test_food_db_entries_in_resource_food_types() -> void:
	# Comidas del FoodDatabase (salvo cultivos especiales) deben estar en FOOD_TYPES
	var skip: Array = ["wheat_grain", "pumpkin_food"]  # Cultivos procesados
	for fid in FoodDatabase3D.FOODS:
		if fid in skip: continue
		assert_has(ResourceManager.FOOD_TYPES, fid,
			"FoodDB '%s' debe estar en ResourceManager.FOOD_TYPES" % fid)


# ═══ JOB ↔ STATE CONSISTENCY ═══
# Cada job en JobRegistry debe poder crear un estado de trabajo

func test_all_jobs_create_valid_state_class() -> void:
	# No podemos instanciar estados sin Villager3D real,
	# pero podemos verificar que los scripts existen
	var job_to_state: Dictionary = {
		"lumberjack": "LumberjackState",
		"forager": "ForagerState",
		"farmer": "FarmerState",
		"miner": "MinerState",
		"watchman": "WatchmanState",
		"charcoal_burner": "CharcoalBurnerState",
		"sawyer": "SawyerState",
		"smelter_worker": "SmelterState",
	}
	for job in job_to_state:
		assert_true(JobRegistry.is_valid_job(job), "Job '%s' debe ser válido" % job)
		var state_name: String = job_to_state[job]
		var path: String = "res://scripts/entities/villagers/states/%s.gd" % state_name
		var script = load(path)
		assert_not_null(script, "Estado '%s' debe existir para job '%s'" % [state_name, job])


# ═══ BUILDING ↔ STORAGE CONSISTENCY ═══

func test_building_storage_matches_building_accepts() -> void:
	# Si un edificio tiene storage para un recurso, ResourceManager._building_accepts
	# también debe aceptarlo. EXCEPTO:
	# - Edificios de trabajo que usan storage internamente
	# - Casas que se abastecen via FetchingHomeState (no via sistema global)
	var rm := ResourceManager.new(Node.new())
	var excluded: Array = ["lumberjack", "miner_hut", "forager", "farm", "charcoal_kiln", "sawmill", "smelter",
		"hut", "house", "stone_house"]  # Casas usan FetchingHomeState directo
	
	for btype in BuildingData3D.CATALOG:
		if btype in excluded: continue  # Storage interno o casas
		var b := BuildingInstance.new()
		b.type = btype
		b.active = true
		b.data = BuildingData3D.CATALOG[btype]
		b.stored = {}
		
		var storage: Dictionary = b.data.get("storage", {})
		for res_key in storage:
			if storage[res_key] <= 0: continue
			if res_key == "food":
				var any_accepted: bool = false
				for ft in ResourceManager.FOOD_TYPES:
					if rm._building_accepts(b, ft):
						any_accepted = true
						break
				assert_true(any_accepted,
					"'%s' tiene storage food pero no acepta ningún FOOD_TYPE" % btype)
			else:
				assert_true(rm._building_accepts(b, res_key),
					"'%s' tiene storage '%s' pero no lo acepta" % [btype, res_key])


# ═══ COMBAT ↔ BUILDING UNLOCK CONSISTENCY ═══

func test_weapon_unlock_buildings_exist() -> void:
	for wid in CombatData.WEAPONS:
		var unlock: String = CombatData.WEAPONS[wid]["unlock"]
		if unlock.is_empty(): continue
		# El edificio de unlock debe existir en el catálogo O ser futuro ("blacksmith")
		var exists: bool = BuildingData3D.CATALOG.has(unlock)
		var is_future: bool = unlock in ["blacksmith", "armory"]
		assert_true(exists or is_future,
			"Arma '%s' requiere '%s' que no existe en catálogo" % [wid, unlock])


func test_armor_unlock_buildings_exist() -> void:
	for aid in CombatData.ARMORS:
		var unlock: String = CombatData.ARMORS[aid]["unlock"]
		if unlock.is_empty(): continue
		var exists: bool = BuildingData3D.CATALOG.has(unlock)
		var is_future: bool = unlock in ["blacksmith", "armory"]
		assert_true(exists or is_future,
			"Armadura '%s' requiere '%s' que no existe en catálogo" % [aid, unlock])


# ═══ HOUSING ↔ OCCUPANT CONSISTENCY ═══

func test_housing_buildings_provide_housing() -> void:
	var housing_types: Array = ["hut", "house", "stone_house"]
	for btype in housing_types:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var housing: int = data.get("provides", {}).get("housing", 0)
		assert_gt(housing, 0, "'%s' debe proveer housing > 0" % btype)


func test_non_housing_buildings_zero_housing() -> void:
	var non_housing: Array = ["storehouse", "granary", "lumberjack", "barracks", "watchtower"]
	for btype in non_housing:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		var housing: int = data.get("provides", {}).get("housing", 0)
		assert_eq(housing, 0, "'%s' NO debe proveer housing" % btype)


# ═══ SEASON CONSISTENCY ═══

func test_season_names_match_food_spoil_keys() -> void:
	# FoodDatabase3D.SEASON_SPOIL_MULT keys must match 0-3 range
	for i in range(4):
		assert_has(FoodDatabase3D.SEASON_SPOIL_MULT, i,
			"Estación %d debe tener multiplicador de spoil" % i)


# ═══ BUILDING MAX_COUNT VALIDATION ═══

func test_limited_buildings_have_max_count() -> void:
	var limited: Array = ["storehouse", "lumberjack", "miner_hut", "forager", "farm",
		"barracks", "watchtower", "palisade", "palisade_gate", "charcoal_kiln", "sawmill", "smelter"]
	for btype in limited:
		var data: Dictionary = BuildingData3D.CATALOG[btype]
		assert_has(data, "max_count",
			"'%s' debe tener max_count para limitar construcción" % btype)
		assert_gt(data["max_count"], 0, "'%s' max_count debe ser > 0" % btype)
