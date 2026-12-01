class_name RaidPlanner
extends RefCounted
## A qué viene una incursión (biblia de diseño, pilar 6: «los Saqueadores atacan de
## noche desde la Bruma, con un objetivo concreto —la salina, el granero, un faro—,
## no contra el edificio más cercano»). Lógica pura, probada en GUT.
##
## Toda la partida elige UN objetivo al desembarcar y va derecho a él: así el
## jugador sabe qué defender. Antes cada bandido buscaba por su cuenta el edificio
## más cercano (con una prioridad fija por tipo) y la incursión se desparramaba.
##
## Puntaje = botín × preferencia del atacante ÷ (1 + distancia / 60 m)
##   · botín: lo guardado, valuado como en el comercio (TradePricing.BASE_VALUE);
##     la sal-de-luz vale 20; un faro encendido vale como 60 (lo que cuesta volver
##     a encenderlo), apagado no vale nada.
##   · preferencia: los Saqueadores de los cayos odian la luz y quieren sal; los de
##     una isla vienen por la riqueza del almacén.

const TARGET_TYPES: Array[String] = ["granary", "storehouse", "saltworks", "lighthouse",
	"house", "stone_house", "hut", "smokehouse", "kitchen"]
const LIT_FARO_VALUE: float = 60.0
const SAL_DE_LUZ_VALUE: float = 20.0
const DISTANCE_SCALE: float = 60.0

## kind: "saqueadores" (oleadas de los cayos) o "isla" (desembarco de una facción).
const PREFS: Dictionary = {
	"saqueadores": {"lighthouse": 1.5, "saltworks": 1.3, "granary": 1.0, "storehouse": 0.8,
		"smokehouse": 0.9, "kitchen": 0.6, "house": 0.3, "stone_house": 0.3, "hut": 0.3},
	"isla": {"storehouse": 1.3, "saltworks": 1.0, "granary": 0.8, "lighthouse": 0.3,
		"smokehouse": 0.7, "kitchen": 0.5, "house": 0.3, "stone_house": 0.3, "hut": 0.3},
}

const NAMES: Dictionary = {
	"granary": "el granero", "storehouse": "el almacén", "saltworks": "la salina",
	"lighthouse": "el faro", "house": "una casa", "stone_house": "una casa de piedra",
	"hut": "una choza", "smokehouse": "el ahumadero", "kitchen": "la cocina",
}

static func loot_of(type: String, stored: Dictionary, lit: bool) -> float:
	if type == "lighthouse":
		return LIT_FARO_VALUE if lit else 0.0
	var v := 0.0
	for res in stored:
		if str(res).begins_with("reserved"): continue
		var n: float = float(stored[res])
		if n <= 0.0: continue
		if res == "sal_de_luz": v += n * SAL_DE_LUZ_VALUE
		else: v += n * float(TradePricing.BASE_VALUE.get(res, 1.0))
	return v

static func score(c: Dictionary, origin: Vector3, kind: String) -> float:
	var prefs: Dictionary = PREFS.get(kind, PREFS["saqueadores"])
	var pref: float = float(prefs.get(c.get("type", ""), 0.0))
	var loot: float = float(c.get("loot", 0.0))
	if pref <= 0.0 or loot <= 0.0: return 0.0
	var pos: Vector3 = c.get("pos", origin)
	var d := Vector2(pos.x, pos.z).distance_to(Vector2(origin.x, origin.z))
	return loot * pref / (1.0 + d / DISTANCE_SCALE)

## candidates: [{type, loot, pos, ...}]. Devuelve el elegido o {} si nada vale la pena.
static func pick(candidates: Array, origin: Vector3, kind: String) -> Dictionary:
	var best: Dictionary = {}
	var best_s := 0.0
	for c in candidates:
		var s := score(c, origin, kind)
		if s > best_s:
			best_s = s
			best = c
	return best

static func unit_value(res: String) -> float:
	if res == "sal_de_luz": return SAL_DE_LUZ_VALUE
	return float(TradePricing.BASE_VALUE.get(res, 1.0))

## Los recursos de más valioso a menos (lo que un saqueador se lleva primero).
static func by_value(keys: Array) -> Array:
	var out := keys.duplicate()
	out.sort_custom(func(a, b): return unit_value(str(a)) > unit_value(str(b)))
	return out

static func name_of(type: String) -> String:
	return String(NAMES.get(type, "la aldea"))
