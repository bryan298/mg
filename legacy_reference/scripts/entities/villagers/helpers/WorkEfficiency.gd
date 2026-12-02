class_name WorkEfficiency
extends RefCounted
## Qué tan rápido trabaja un aldeano (lógica pura, probada en GUT).
##
## eficiencia = estado × oficio × herramientas
##   - estado: cansado, herido, enfermo o con hambre trabaja más lento (piso 0,4);
##   - oficio: la experiencia que junta trabajando (Villager3D.get_skill_speed_bonus,
##     hasta +20 % con 100 de experiencia);
##   - herramientas: +25 % en los oficios que las usan, mientras la aldea tenga.
## Las herramientas se gastan: 1 por día por cada 12 trabajadores que las usan
## (SettlementSystem). Antes la eficiencia era siempre 1,0 (el C++ no tiene
## get_work_efficiency), la experiencia no servía y las herramientas solo hacían
## barcos aunque la caja del naufragio dijera "se construye más rápido".

const TOOL_BONUS: float = 0.25
const WORKERS_PER_TOOL_DAY: float = 12.0
const MIN_EFFICIENCY: float = 0.4
## Oficios que usan herramientas (el recolector y el cazador no).
const TOOL_JOBS: Array[String] = ["lumberjack", "miner", "builder", "farmer", "sawyer",
	"charcoal_burner", "smelter_worker", "blacksmith", "tanner", "miller", "baker",
	"smoker", "salter", "herbalist", "cook"]

static func needs_factor(energy: float, health: float, sick: bool, hunger: float) -> float:
	var f := 1.0
	if energy < 20.0: f *= 0.70
	elif energy < 40.0: f *= 0.88
	if health < 40.0: f *= 0.80
	if sick: f *= 0.60
	if hunger < 20.0: f *= 0.80
	return f

static func uses_tools(skill: String) -> bool:
	return skill in TOOL_JOBS

static func combine(needs_f: float, skill_bonus: float, tools: bool) -> float:
	return maxf(needs_f * skill_bonus * (1.0 + (TOOL_BONUS if tools else 0.0)), MIN_EFFICIENCY)

## Herramientas que se gastan en un día con estos trabajadores.
static func daily_wear(workers_with_tools: int) -> int:
	if workers_with_tools <= 0: return 0
	return int(ceil(float(workers_with_tools) / WORKERS_PER_TOOL_DAY))

## Eficiencia de un aldeano en un oficio, con lo que hay hoy en la aldea.
static func of(v: Node, skill: String) -> float:
	if v == null or v.needs == null: return 1.0
	var n = v.needs
	var nf := needs_factor(n.energy, n.health, n.is_sick, n.hunger)
	var sb: float = v.get_skill_speed_bonus(skill) if v.has_method("get_skill_speed_bonus") else 1.0
	var tools := false
	if uses_tools(skill) and v._gm and "resources" in v._gm:
		tools = int(v._gm.resources.get("tools", 0)) > 0
	# Saberes de los Fareros: cimientos (constructor), redes (pescador), salmuera (salinero)
	# …y Bonds: trabajar al lado de alguien con quien se peleó rinde un 15 % menos
	# …y el buey (Livestock): leñadores y aserradores rinden más con uno en la aldea
	return combine(nf, sb, tools) * Saberes.work_bonus(skill) * Bonds.rival_factor(v) * Livestock.ox_factor(skill, _oxen())

static func _oxen() -> int:
	return FarmAnimals.current.count("buey") if FarmAnimals.current else 0

## Texto para el panel del aldeano: "Eficiencia 132 % (oficio +12 %, herramientas +25 %)".
static func describe(v: Node, skill: String) -> String:
	if v == null or v.needs == null: return ""
	var n = v.needs
	var nf := needs_factor(n.energy, n.health, n.is_sick, n.hunger)
	var sb: float = v.get_skill_speed_bonus(skill)
	var tools := uses_tools(skill) and v._gm != null and int(v._gm.resources.get("tools", 0)) > 0
	var parts: Array[String] = []
	if sb > 1.001: parts.append("oficio +%d %%" % int(round((sb - 1.0) * 100.0)))
	if tools: parts.append("herramientas +%d %%" % int(TOOL_BONUS * 100.0))
	elif uses_tools(skill): parts.append("sin herramientas")
	if nf < 0.999: parts.append("cansancio o salud −%d %%" % int(round((1.0 - nf) * 100.0)))
	var sab := Saberes.work_bonus(skill)
	if sab > 1.001: parts.append("Saber de los Fareros +%d %%" % int(round((sab - 1.0) * 100.0)))
	if Livestock.ox_factor(skill, _oxen()) > 1.001: parts.append("buey +%d %%" % int(round(Livestock.OX_BONUS * 100.0)))
	var riv := Bonds.rival_factor(v)
	if riv < 0.999: parts.append("peleado con un compañero −%d %%" % int(round((1.0 - riv) * 100.0)))
	var txt := "⚙ Eficiencia %d %%" % int(round(combine(nf, sb, tools) * sab * riv * 100.0))
	if not parts.is_empty(): txt += " (" + ", ".join(parts) + ")"
	return txt
