class_name JobRegistry
extends RefCounted

const JOBS: Dictionary = {
	"lumberjack":      { "tool": "axe" },
	"forager":         { "tool": "none" },
	"farmer":          { "tool": "none" },
	"miner":           { "tool": "none" },
	"watchman":        { "tool": "bow" },
	"charcoal_burner": { "tool": "none" },
	"sawyer":          { "tool": "none" },
	"smelter_worker":  { "tool": "none" },
	"smoker":          { "tool": "none" },
	"blacksmith":      { "tool": "none" },
	"hunter":          { "tool": "bow" },
	"miller":          { "tool": "none" },
	"baker":           { "tool": "none" },
	"tanner":          { "tool": "none" },
	"salter":          { "tool": "none" },
	"herbalist":       { "tool": "none" },
	"fisher":          { "tool": "none" },   # la caña la pone FisherState solo mientras pesca
	"cook":            { "tool": "none" },
}

## Nombre del oficio para los avisos ("Guiomar asignada como Cocinera").
const NAMES: Dictionary = {
	"lumberjack": ["Leñador", "Leñadora"], "forager": ["Recolector", "Recolectora"],
	"farmer": ["Granjero", "Granjera"], "miner": ["Minero", "Minera"],
	"watchman": ["Vigía", "Vigía"], "charcoal_burner": ["Carbonero", "Carbonera"],
	"sawyer": ["Aserrador", "Aserradora"], "smelter_worker": ["Fundidor", "Fundidora"],
	"smoker": ["Ahumador", "Ahumadora"], "blacksmith": ["Herrero", "Herrera"],
	"hunter": ["Cazador", "Cazadora"], "miller": ["Molinero", "Molinera"],
	"baker": ["Panadero", "Panadera"], "tanner": ["Curtidor", "Curtidora"],
	"salter": ["Salinero", "Salinera"], "herbalist": ["Curandero", "Curandera"],
	"fisher": ["Pescador", "Pescadora"], "cook": ["Cocinero", "Cocinera"],
}

static func job_name(job: String, female: bool) -> String:
	var n: Array = NAMES.get(job, [job, job])
	return n[1] if female else n[0]

const _STATE_PATHS: Dictionary = {
	"lumberjack":      "res://scripts/entities/villagers/states/LumberjackState.gd",
	"forager":         "res://scripts/entities/villagers/states/ForagerState.gd",
	"farmer":          "res://scripts/entities/villagers/states/FarmerState.gd",
	"miner":           "res://scripts/entities/villagers/states/MinerState.gd",
	"watchman":        "res://scripts/entities/villagers/states/WatchmanState.gd",
	"hunter":          "res://scripts/entities/villagers/states/HunterState.gd",
	"charcoal_burner": "res://scripts/entities/villagers/states/CrafterState.gd",
	"sawyer":          "res://scripts/entities/villagers/states/CrafterState.gd",
	"smelter_worker":  "res://scripts/entities/villagers/states/CrafterState.gd",
	"smoker":          "res://scripts/entities/villagers/states/CrafterState.gd",
	"blacksmith":      "res://scripts/entities/villagers/states/CrafterState.gd",
	"miller":          "res://scripts/entities/villagers/states/CrafterState.gd",
	"baker":           "res://scripts/entities/villagers/states/CrafterState.gd",
	"tanner":          "res://scripts/entities/villagers/states/CrafterState.gd",
	"salter":          "res://scripts/entities/villagers/states/CrafterState.gd",
	"herbalist":       "res://scripts/entities/villagers/states/CrafterState.gd",
	"fisher":          "res://scripts/entities/villagers/states/FisherState.gd",
	"cook":            "res://scripts/entities/villagers/states/CrafterState.gd",
}

static func create_work_state(job_name: String, villager) -> RefCounted:
	var path: String = _STATE_PATHS.get(job_name, "")
	if path == "": return null
	var script: Script = load(path)
	if script == null: return null
	return script.new(villager)

static func is_valid_job(job_name: String) -> bool:
	return job_name in JOBS

static func get_tool(job_name: String) -> String:
	return JOBS.get(job_name, {}).get("tool", "none")
