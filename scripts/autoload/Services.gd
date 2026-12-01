extends Node

var building_manager: Node = null
var villager_manager: Node = null
var food_manager: Node = null
var farm_manager: Node = null
var wolf_manager: Node = null
var deer_manager: Node = null
var bandit_manager: Node = null
var alarm_system: Node = null
var berry_patch_manager: Node = null
var weather_system: Node = null
var world_generator: Node3D = null
var build_placement: Node = null
var plot_placement: Node = null
var road_placement: Node = null
var tree_manager: Node = null
var rock_manager: Node = null
var construction_manager: Node = null
var boat_manager: Node = null
var tide_system: Node = null
var lighthouse_system: Node = null

var game_manager: Node = null
var entity_tracker: Node = null
var event_log: Node = null
var save_manager: Node = null

var player_village: RefCounted = null

var _initialized: bool = false

func _ready() -> void:
	game_manager = get_node_or_null("/root/GameManager3D")
	entity_tracker = get_node_or_null("/root/EntityTracker")
	event_log = get_node_or_null("/root/EventLog")
	save_manager = get_node_or_null("/root/SaveManager")
	
	get_tree().tree_changed.connect(_on_tree_changed)

var _refresh_cooldown: float = 0.0

func _process(delta: float) -> void:
	if not _initialized:
		_refresh_cooldown -= delta
		if _refresh_cooldown <= 0.0:
			_refresh_cooldown = 1.0
			refresh()

func _on_tree_changed() -> void:
	if _initialized and is_inside_tree():
		var main = get_node_or_null("/root/Main")
		if not main or not is_instance_valid(building_manager):
			_initialized = false
			_refresh_cooldown = 0.1

func refresh() -> void:
	"""Recachear todas las referencias. Llamar después de scene change."""
	var main = get_node_or_null("/root/Main")
	if not main:
		_initialized = false
		return
	
	building_manager = main.get_node_or_null("BuildingManager")
	villager_manager = main.get_node_or_null("VillagerManager")
	food_manager = main.get_node_or_null("FoodManager")
	farm_manager = main.get_node_or_null("FarmManager")
	wolf_manager = main.get_node_or_null("WolfManager")
	deer_manager = main.get_node_or_null("DeerManager")
	bandit_manager = main.get_node_or_null("BanditManager")
	alarm_system = main.get_node_or_null("AlarmSystem")
	berry_patch_manager = main.get_node_or_null("BerryPatchManager")
	weather_system = main.get_node_or_null("WeatherSystem")
	build_placement = main.get_node_or_null("BuildPlacement")
	plot_placement = main.get_node_or_null("PlotPlacement")
	road_placement = main.get_node_or_null("RoadPlacement")
	tree_manager = main.get_node_or_null("TreeManager")
	rock_manager = main.get_node_or_null("RockManager")

	boat_manager = main.get_node_or_null("BoatManager")
	tide_system = main.get_node_or_null("TideSystem")
	lighthouse_system = main.get_node_or_null("LighthouseSystem")

	world_generator = get_tree().get_first_node_in_group("world")
	if not world_generator:
		world_generator = main.get_node_or_null("WorldGenerator")
	
	if building_manager and "construction" in building_manager:
		construction_manager = building_manager.get("_construction")
	
	game_manager = get_node_or_null("/root/GameManager3D")
	entity_tracker = get_node_or_null("/root/EntityTracker")
	event_log = get_node_or_null("/root/EventLog")
	save_manager = get_node_or_null("/root/SaveManager")
	
	if game_manager and "player_village" in game_manager:
		player_village = game_manager.player_village
	
	_initialized = true
	
	if OS.is_debug_build():
		var _found: int = 0
		for prop in ["building_manager", "villager_manager", "food_manager", 
				"farm_manager", "world_generator", "game_manager"]:
			if get(prop) != null: _found += 1

func ensure_ready() -> void:
	"""Garantizar que los servicios estén cacheados."""
	if not _initialized:
		refresh()

func inject(target: Node, mapping: Dictionary = {}) -> void:
	"""Inyectar referencias de servicios en un nodo objetivo.
	mapping: { '_gm': 'game_manager', '_bm': 'building_manager', ... }
	Si mapping está vacío, usa el mapeo estándar completo.
	Elimina el boilerplate repetido de init en cada entidad."""
	ensure_ready()
	
	var default_mapping: Dictionary = {
		"_gm": "game_manager",
		"_vm": "villager_manager",
		"fm": "food_manager",
		"tm": "tree_manager",
		"rm": "rock_manager",
		"_bm": "building_manager",
		"bpm": "berry_patch_manager",
		"_ws": "weather_system",
		"_world": "world_generator",
		"_tracker": "entity_tracker",
		"road_placer": "road_placement",

	}
	
	var m: Dictionary = mapping if not mapping.is_empty() else default_mapping
	
	for prop in m:
		if prop in target:
			var svc_name: String = m[prop]
			var svc_val = get(svc_name)
			if svc_val != null:
				target.set(prop, svc_val)
	
	if "_gm" in target and target.get("_gm") == null:
		target.set("_gm", target.get_node_or_null("/root/GameManager3D"))
	if "_tracker" in target and target.get("_tracker") == null:
		target.set("_tracker", target.get_node_or_null("/root/EntityTracker"))
	
	var main = target.get_node_or_null("/root/Main")
	if main:
		var main_fallbacks: Dictionary = {
			"_vm": "VillagerManager", "fm": "FoodManager",
			"tm": "TreeManager", "rm": "RockManager",
			"_bm": "BuildingManager", "bpm": "BerryPatchManager",
			"road_placer": "RoadPlacement",

		}
		for prop in main_fallbacks:
			if prop in target and target.get(prop) == null:
				var node_name: String = main_fallbacks[prop]
				target.set(prop, main.get_node_or_null(node_name))
