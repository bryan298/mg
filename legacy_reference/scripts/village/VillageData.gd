class_name VillageData
extends RefCounted

var village_id: String = "player"
var village_name: String = "Tu Aldea"
var is_player: bool = true
var island_id: int = 0

var resources: Dictionary = {
	"wood": 0, "stone": 0, "gold": 0,
	"food": 0, "berries": 0, "water": 0
}

var population: int = 0
var max_population: int = 0
var villagers_died: int = 0

var center_position: Vector3 = Vector3.ZERO
var territory_radius: float = 80.0

var villager_manager: Node = null
var building_manager: Node = null

signal resources_changed(res: Dictionary)
signal population_changed(count: int)

func update_resources(new_totals: Dictionary) -> void:
	"""Llamado por ResourceManager.recalc_resources()."""
	resources = new_totals
	resources_changed.emit(new_totals)

func update_population(count: int, max_cap: int) -> void:
	population = count
	max_population = max_cap
	population_changed.emit(count)

func register_death() -> void:
	villagers_died += 1

func serialize() -> Dictionary:
	return {
		"village_id": village_id,
		"village_name": village_name,
		"is_player": is_player,
		"island_id": island_id,
		"resources": resources.duplicate(),
		"population": population,
		"max_population": max_population,
		"villagers_died": villagers_died,
		"center_position": {
			"x": center_position.x,
			"y": center_position.y,
			"z": center_position.z
		},
		"territory_radius": territory_radius,
	}

func deserialize(data: Dictionary) -> void:
	village_id = data.get("village_id", "player")
	village_name = data.get("village_name", "Tu Aldea")
	is_player = data.get("is_player", true)
	island_id = data.get("island_id", 0)
	resources = data.get("resources", {
		"wood": 0, "stone": 0, "gold": 0,
		"food": 0, "berries": 0, "water": 0
	})
	if not resources.has("water"):
		resources["water"] = 0
	population = data.get("population", 0)
	max_population = data.get("max_population", 0)
	villagers_died = data.get("villagers_died", 0)
	var cp: Dictionary = data.get("center_position", {})
	center_position = Vector3(cp.get("x", 0), cp.get("y", 0), cp.get("z", 0))
	territory_radius = data.get("territory_radius", 80.0)
