class_name BuildingData3D

const CATALOG: Dictionary = {
	"camp": {
		"name": "Campamento", "icon": "⛺", "cost": {},
		"description": "Donde pasaron la primera noche los del naufragio. Guarda lo rescatado hasta que haya un almacén.",
		# Herramientas y lingotes: lo que se rescató de la caja del naufragio tiene que
		# poder guardarse antes de que haya almacén (si no, quedaba tirado en el suelo).
		"provides": {}, "storage": {"wood": 80, "stone": 80, "food": 60, "tools": 20, "iron_ingot": 20},
		"color": Color(0.6, 0.4, 0.2), "workers": 0,
	},
	"hut": {
		"name": "Choza", "icon": "🛖", "cost": {"wood": 5},
		"provides": {"housing": 2}, "storage": {"food": 8, "water": 8, "wood": 5},
		"color": Color(0.65, 0.5, 0.3), "workers": 0,
	},
	"house": {
		"name": "Casa", "icon": "🏠", "cost": {"wood": 10, "stone": 5},
		"provides": {"housing": 4}, "storage": {"food": 20, "water": 20, "wood": 10},
		"color": Color(0.9, 0.7, 0.4), "workers": 0,
	},
	"stone_house": {
		"name": "Casa de Piedra", "icon": "🏡", "cost": {"wood": 15, "stone": 20},
		"provides": {"housing": 6}, "storage": {"food": 35, "water": 35, "wood": 20},
		"color": Color(0.75, 0.72, 0.68), "workers": 0,
	},
	"lumberjack": {
		"name": "Leñador", "icon": "🪓", "cost": {"wood": 8},
		"provides": {}, "storage": {"wood": 50, "pine_seed": 50, "oak_seed": 50, "birch_seed": 50},
		"color": Color(0.5, 0.3, 0.1), "workers": 1, "max_workers": 2, "max_count": 4,
		"work_radius": 16.0, "job_type": "lumberjack",
	},
	"miner_hut": {
		"name": "Minero", "icon": "⛏️", "cost": {"wood": 10, "stone": 5},
		"provides": {}, "storage": {"stone": 30, "iron_ore": 15, "gold_ore": 10},
		"color": Color(0.45, 0.42, 0.48), "workers": 1, "max_workers": 2, "max_count": 3,
		"work_radius": 18.0, "job_type": "miner",
	},
	"well": {
		"name": "Pozo", "icon": "🪣", "cost": {"wood": 5, "stone": 10},
		"provides": {"water": 100}, "storage": {},
		"color": Color(0.3, 0.6, 0.9), "workers": 0,
	},
	"storehouse": {
		"name": "Almacén", "icon": "🏪", "cost": {"wood": 18, "stone": 8},
		"provides": {"storage": 100}, "storage": {"wood": 1500, "stone": 1500, "charcoal": 500, "planks": 800, "iron_ore": 300, "gold_ore": 100, "iron_ingot": 200, "gold_ingot": 50, "tools": 200, "hide": 200, "leather": 200, "gold": 2000, "salt": 400, "sal_de_luz": 20, "salt_steel": 60, "herbs": 100, "whale_oil": 60},
		"color": Color(0.7, 0.5, 0.3), "workers": 0, "max_count": 2,
	},
	"granary": {
		"name": "Granero", "icon": "🌾", "cost": {"wood": 15, "stone": 5},
		"provides": {"food_storage": 1500}, "storage": {"food": 1500, "berries": 500, "raw_meat": 500, "smoked_meat": 500, "bread": 500, "flour": 500, "pine_seed": 500, "oak_seed": 500, "birch_seed": 500},
		"color": Color(0.8, 0.7, 0.3), "workers": 0,
	},
	"forager": {
		"name": "Recolector", "icon": "🫐", "cost": {"wood": 6, "stone": 2},
		"provides": {}, "storage": {"berries": 30},
		"color": Color(0.35, 0.55, 0.25), "workers": 1, "max_workers": 2, "max_count": 3,
		"work_radius": 20.0, "job_type": "forager",
	},
	# Cocina comunal: el guiso es la comida más nutritiva (85) y la que más ánimo da;
	# antes figuraba en las listas de comida pero nadie lo cocinaba.
	"kitchen": {
		"name": "Cocina", "icon": "🍲", "cost": {"wood": 14, "stone": 6},
		"provides": {}, "storage": {"vegetable": 10, "raw_meat": 6, "fish": 6, "wood": 6, "stew": 24},
		"color": Color(0.55, 0.38, 0.22), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "cook", "skill": "cook",
		"recipes": [
			{"input": {"vegetable": 2, "raw_meat": 1, "wood": 1}, "output": {"stew": 3}, "craft_time": 15.0},
			{"input": {"vegetable": 2, "fish": 1, "wood": 1}, "output": {"stew": 3}, "craft_time": 15.0},
		],
		"input": {"vegetable": 2, "raw_meat": 1, "wood": 1}, "output": {"stew": 3}, "craft_time": 15.0,
		"deliver_threshold": 6,
		"supply": {"vegetable": 8, "raw_meat": 4, "fish": 4, "wood": 4},
	},
	"fisher_hut": {
		"name": "Pescador", "icon": "🎣", "cost": {"wood": 10, "stone": 2},
		"provides": {}, "storage": {"fish": 30},
		"color": Color(0.40, 0.42, 0.40), "workers": 1, "max_workers": 2, "max_count": 4,
		"work_radius": 26.0, "job_type": "fisher", "is_coastal": true,
	},
	"farm": {
		"name": "Granja", "icon": "🌾", "cost": {"wood": 12, "stone": 4},
		"provides": {}, "storage": {"food": 40},
		"color": Color(0.55, 0.4, 0.15), "workers": 1, "max_workers": 3, "max_count": 4,
		"work_radius": 10.0, "job_type": "farmer",
		"farm_size_x": 4, "farm_size_z": 4,
	},
	"barracks": {
		"name": "Cuartel", "icon": "🏰", "cost": {"wood": 25, "stone": 15},
		"provides": {"militia_slots": 6}, "storage": {},
		"color": Color(0.50, 0.35, 0.22), "workers": 0, "max_count": 2,
	},
	"watchtower": {
		"name": "Torre Vigía", "icon": "🗼", "cost": {"wood": 20, "stone": 15},
		"provides": {"detection_range": 25}, "storage": {},
		"color": Color(0.55, 0.48, 0.38), "workers": 1, "max_workers": 1, "max_count": 3,
		"work_radius": 25.0, "job_type": "watchman",
	},
	"palisade": {
		"name": "Empalizada", "icon": "🪵", "cost": {"wood": 8},
		"provides": {"wall_hp": 80}, "storage": {},
		"color": Color(0.45, 0.32, 0.18), "workers": 0, "max_count": 200,
		"is_wall": true,
	},
	"palisade_post": {
		"name": "Poste", "icon": "🪵", "cost": {"wood": 4},
		"provides": {"wall_hp": 40}, "storage": {},
		"color": Color(0.35, 0.24, 0.12), "workers": 0, "max_count": 200,
		"is_wall": true,
	},
	"palisade_gate": {
		"name": "Puerta", "icon": "🚪", "cost": {"wood": 12},
		"provides": {"wall_hp": 60}, "storage": {},
		"color": Color(0.42, 0.30, 0.16), "workers": 0, "max_count": 4,
		"is_wall": true, "is_gate": true,
	},
	"sawmill": {
		"name": "Aserradero", "icon": "🪚", "cost": {"wood": 15, "stone": 5},
		"provides": {}, "storage": {"planks": 40, "wood": 10},
		"color": Color(0.55, 0.42, 0.22), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "sawyer", "skill": "sawyer",
		"input": {"wood": 2}, "output": {"planks": 3}, "craft_time": 10.0,
		"deliver_threshold": 9,
		"supply": {"wood": 10},  # stock local deseado antes de producir
	},
	"charcoal_kiln": {
		"name": "Horno de Carbón", "icon": "🔥", "cost": {"wood": 12, "stone": 8},
		"provides": {}, "storage": {"charcoal": 30, "wood": 30},
		"color": Color(0.3, 0.28, 0.25), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "charcoal_burner", "skill": "charcoal_burner",
		"input": {"wood": 3}, "output": {"charcoal": 1}, "craft_time": 15.0,
		"deliver_threshold": 4,
		"supply": {"wood": 15},
	},
	"smokehouse": {
		"name": "Ahumadero", "icon": "🥓", "cost": {"wood": 14, "stone": 8},
		"provides": {}, "storage": {"raw_meat": 10, "fish": 10, "charcoal": 10, "smoked_meat": 20},
		"color": Color(0.35, 0.22, 0.15), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "smoker", "skill": "smoker",
		# Carne o pescado: el pescado fresco dura 6 días guardado, ahumado 60. Es como
		# la pesca del verano llega al invierno.
		"recipes": [
			{"input": {"raw_meat": 2, "charcoal": 1}, "output": {"smoked_meat": 2}, "craft_time": 20.0},
			{"input": {"fish": 3, "charcoal": 1}, "output": {"smoked_meat": 2}, "craft_time": 18.0},
		],
		"input": {"raw_meat": 2, "charcoal": 1}, "output": {"smoked_meat": 2}, "craft_time": 20.0,
		"deliver_threshold": 4,
		"supply": {"raw_meat": 8, "fish": 9, "charcoal": 6},
	},
	"smelter": {
		"name": "Fundición", "icon": "🫕", "cost": {"stone": 20, "wood": 10},
		"provides": {}, "storage": {"iron_ingot": 20, "gold_ingot": 10, "iron_ore": 10, "gold_ore": 8, "charcoal": 10},
		"color": Color(0.5, 0.3, 0.2), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "smelter_worker", "skill": "smelter_worker",
		"recipes": [
			{"input": {"iron_ore": 2, "charcoal": 1}, "output": {"iron_ingot": 1}, "craft_time": 8.0},
			{"input": {"gold_ore": 2, "charcoal": 1}, "output": {"gold_ingot": 1}, "craft_time": 12.0},
		],
		"input": {"iron_ore": 2, "charcoal": 1}, "output": {"iron_ingot": 1}, "craft_time": 8.0,
		"deliver_threshold": 4,
		"supply": {"iron_ore": 8, "gold_ore": 6, "charcoal": 6},
	},
	"blacksmith": {
		"name": "Herrería", "icon": "⚒️", "cost": {"stone": 25, "wood": 15, "planks": 10},
		"provides": {}, "storage": {"iron_ingot": 15, "charcoal": 10, "tools": 20},
		"color": Color(0.3, 0.25, 0.22), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "blacksmith", "skill": "blacksmith",
		"input": {"iron_ingot": 2, "charcoal": 1}, "output": {"tools": 1}, "craft_time": 12.0,
		"deliver_threshold": 4,
		"supply": {"iron_ingot": 8, "charcoal": 6},
	},
	"hunter_hut": {
		"name": "Cabaña del Cazador", "icon": "🏹", "cost": {"wood": 12, "stone": 4},
		"provides": {}, "storage": {"raw_meat": 20, "hide": 15},
		"color": Color(0.42, 0.28, 0.18), "workers": 1, "max_workers": 1, "max_count": 2,
		"work_radius": 30.0, "job_type": "hunter",
	},
	"mill": {
		"name": "Molino", "icon": "🏭", "cost": {"wood": 18, "stone": 12},
		"provides": {}, "storage": {"wheat_grain": 20, "flour": 30},
		"color": Color(0.65, 0.55, 0.35), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "miller", "skill": "miller",
		"input": {"wheat_grain": 3}, "output": {"flour": 2}, "craft_time": 8.0,
		"deliver_threshold": 6,
		"supply": {"wheat_grain": 12},
	},
	"bakery": {
		"name": "Panadería", "icon": "🍞", "cost": {"wood": 15, "stone": 10},
		"provides": {}, "storage": {"flour": 15, "bread": 25},
		"color": Color(0.72, 0.58, 0.32), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "baker", "skill": "baker",
		"input": {"flour": 2}, "output": {"bread": 3}, "craft_time": 10.0,
		"deliver_threshold": 6,
		"supply": {"flour": 10},
	},
	"tannery": {
		"name": "Curtiembre", "icon": "🧶", "cost": {"wood": 14, "stone": 8},
		"provides": {}, "storage": {"hide": 15, "leather": 20},
		"color": Color(0.50, 0.35, 0.20), "workers": 1, "max_workers": 2, "max_count": 2,
		"job_type": "tanner", "skill": "tanner",
		"input": {"hide": 2}, "output": {"leather": 1}, "craft_time": 12.0,
		"deliver_threshold": 4,
		"supply": {"hide": 8},
	},
	## Salmar (higiene, inspirado en Farthest Frontier): una letrina a menos de
	## 30 m de cada casa evita la disentería (HygieneSystem).
	"latrine": {
		"name": "Letrina", "icon": "🚽", "cost": {"wood": 8},
		"provides": {"sanitation_radius": 30}, "storage": {},
		"color": Color(0.5, 0.38, 0.25), "workers": 0, "max_count": 20,
	},
	## Salmar: la curandera prepara hierbas con bayas; cada enfermo gasta 1 por día
	## y se cura más rápido (SettlementSystem).
	"herbalist": {
		"name": "Curandera", "icon": "🌿", "cost": {"wood": 12, "stone": 4},
		"provides": {}, "storage": {"berries": 10, "herbs": 30},
		"color": Color(0.35, 0.55, 0.30), "workers": 1, "max_workers": 1, "max_count": 3,
		"job_type": "herbalist", "skill": "herbalist",
		"input": {"berries": 1}, "output": {"herbs": 2}, "craft_time": 20.0,
		"deliver_threshold": 30,
		"supply": {"berries": 6},
	},
	## Salmar: salinas en la costa. El agua de mar se hierve con leña (como en las
	## salinas de fuego históricas) y a veces deja un cristal de sal-de-luz.
	"saltworks": {
		"name": "Salinas", "icon": "🧂", "cost": {"wood": 20, "stone": 6},
		"provides": {}, "storage": {"wood": 10, "salt": 40, "sal_de_luz": 5},
		"color": Color(0.92, 0.92, 0.88), "workers": 1, "max_workers": 2, "max_count": 4,
		"job_type": "salter", "skill": "salter",
		"input": {"wood": 1}, "output": {"salt": 2}, "craft_time": 25.0,
		"deliver_threshold": 6,
		"supply": {"wood": 6},
		"bonus_output": {"sal_de_luz": 0.05},
		"is_coastal": true,
	},
	## Salmar: no se construye desde la barra. Solo se restaura sobre una ruina
	## (LighthouseSystem crea la obra). La linterna y el combustible los maneja ese sistema.
	"lighthouse": {
		"name": "Faro", "icon": "🗼", "cost": {"wood": 60, "stone": 120},
		"provides": {}, "storage": {"charcoal": 60},
		"color": Color(0.62, 0.60, 0.55), "workers": 0, "max_count": 7,
	},
	## Salmar: hito del Pueblo (SettlementTiers). Mientras haya uno, ánimo +3 para todos.
	"tide_temple": {
		"name": "Templo de las mareas", "icon": "⛪", "cost": {"stone": 40, "wood": 20},
		"provides": {}, "storage": {},
		"color": Color(0.50, 0.48, 0.44), "workers": 0, "max_count": 1,
		"description": "Capilla de piedra con la pila de marea. Hito para ser Pueblo; mientras esté en pie, la aldea anda de mejor ánimo.",
	},
	## Salmar (pilar 1): muro de piedra contra la Crecida (FloodDefense).
	"dike": {
		"name": "Dique", "icon": "🧱", "cost": {"stone": 30, "wood": 6},
		"provides": {}, "storage": {},
		"color": Color(0.45, 0.43, 0.38), "workers": 0, "max_count": 16,
		"is_coastal": true,
		"description": "Muro de piedra en la orilla: lo que está a menos de 24 m queda 1,5 m más alto para el mar.",
	},
	"dock": {
		"name": "Muelle / Astillero", "icon": "⚓",
		"cost": {"wood": 30, "stone": 10, "planks": 20},
		"provides": {"dock": 1},
		## Storage ampliado: guarda materiales para construir barcos
		"storage": {
			"planks": 120, "iron_ingot": 40, "tools": 20,
			"wood": 30, "stone": 20,
		},
		"color": Color(0.38, 0.26, 0.14), "workers": 0, "max_count": 1,
		"is_coastal": true,
		## Máximo de barcos en cola simultáneamente (usado por ShipyardQueue)
		"max_boats": 3,
		"description": "Astillero y puerto. Construye hasta 3 barcos y gestiona expediciones.",
	},
	"road": {
		"name": "Camino", "icon": "🛤️", "cost": {},
		"provides": {}, "storage": {},
		"color": Color(0.55, 0.38, 0.18), "workers": 0,
	},
}

static func get_building(btype: String) -> Dictionary:
	return CATALOG.get(btype, {})

static func get_buildable() -> Array:
	"""Edificios que el jugador puede construir (excluye internos)."""
	var result: Array = []
	for key in CATALOG:
		if key in ["camp", "palisade_post"]: continue
		result.append(key)
	return result
