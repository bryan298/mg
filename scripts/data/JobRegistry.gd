class_name JobRegistry
extends RefCounted

const JOBS: Dictionary = {
	"lumberjack": { "tool": "axe" },
	"forager":    { "tool": "none" },
	"farmer":     { "tool": "none" },
	"miner":      { "tool": "none" },
	"watchman":   { "tool": "bow" },
	"charcoal_burner": { "tool": "none" },
	"sawyer":          { "tool": "none" },
	"smelter_worker":  { "tool": "none" },
}

const _CharcoalBurnerState = preload("res://scripts/entities/villagers/states/CharcoalBurnerState.gd")
const _SawyerState = preload("res://scripts/entities/villagers/states/SawyerState.gd")
const _SmelterState = preload("res://scripts/entities/villagers/states/SmelterState.gd")

static func create_work_state(job_name: String, villager) -> VillagerState:
	match job_name:
		"lumberjack": return LumberjackState.new(villager)
		"forager":    return ForagerState.new(villager)
		"farmer":     return FarmerState.new(villager)
		"miner":      return MinerState.new(villager)
		"watchman":   return WatchmanState.new(villager)
		"charcoal_burner": return _CharcoalBurnerState.new(villager)
		"sawyer":          return _SawyerState.new(villager)
		"smelter_worker":  return _SmelterState.new(villager)
	return null

static func is_valid_job(job_name: String) -> bool:
	return job_name in JOBS

static func get_tool(job_name: String) -> String:
	return JOBS.get(job_name, {}).get("tool", "none")
