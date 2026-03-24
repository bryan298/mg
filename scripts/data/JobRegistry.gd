class_name JobRegistry
extends RefCounted

const JOBS: Dictionary = {
	"lumberjack":      { "tool": "axe" },
	"forager":         { "tool": "none" },
	"farmer":          { "tool": "none" },
	"miner":           { "tool": "none" },
	"watchman":        { "tool": "bow" },
	# Todos los jobs de producción usan CrafterState genérico
	"charcoal_burner": { "tool": "none" },
	"sawyer":          { "tool": "none" },
	"smelter_worker":  { "tool": "none" },
	"smoker":          { "tool": "none" },
	"blacksmith":      { "tool": "none" },
	"hunter":          { "tool": "bow" },
}

const _CrafterState = preload("res://scripts/entities/villagers/states/CrafterState.gd")
const _HunterState  = preload("res://scripts/entities/villagers/states/HunterState.gd")

static func create_work_state(job_name: String, villager) -> VillagerState:
	match job_name:
		"lumberjack": return LumberjackState.new(villager)
		"forager":    return ForagerState.new(villager)
		"farmer":     return FarmerState.new(villager)
		"miner":      return MinerState.new(villager)
		"watchman":   return WatchmanState.new(villager)
		"hunter":     return _HunterState.new(villager)
		# Producción genérica — cualquier edificio con recipe en BuildingData
		"charcoal_burner", "sawyer", "smelter_worker", "smoker", "blacksmith":
			return _CrafterState.new(villager)
	return null

static func is_valid_job(job_name: String) -> bool:
	return job_name in JOBS

static func get_tool(job_name: String) -> String:
	return JOBS.get(job_name, {}).get("tool", "none")
