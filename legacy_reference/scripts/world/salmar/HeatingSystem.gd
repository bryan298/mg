class_name HeatingSystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Leña para el invierno (inspirado en Banished y Farthest Frontier)
## ═══════════════════════════════════════════════════════════════════════════
##  Una vez por día, en otoño e invierno, cada casa con gente quema leña de su
##  propio depósito (los vecinos la reponen solos desde el almacén cuando baja de
##  la mitad: VillagerDecision, prioridad "Leña"). Una casa a la que le falta leña
##  es una casa fría: sus habitantes pueden resfriarse.
##
##  Antes la leña de una casa no se gastaba nunca y la madera no tenía destino en
##  una partida larga (la simulación terminaba con miles). El frío del C++ no se
##  toca: dentro de casa siempre se entibia; lo que cambia es la salud.
## ═══════════════════════════════════════════════════════════════════════════

const AUTUMN: int = 2
const WINTER: int = 3
## Leña por día y casa ocupada. La casa de piedra es más grande pero aísla mejor.
const BURN: Dictionary = {
	"hut":         [0, 0, 1, 2],
	"house":       [0, 0, 1, 3],
	"stone_house": [0, 0, 1, 3],
}
## Chance por día y habitante de resfriarse en una casa fría.
const COLD_CHANCE: Array[float] = [0.0, 0.0, 0.04, 0.12]

var _gm: Node = null
var _rng := RandomNumberGenerator.new()
var last_cold_homes: int = 0
var last_wood_burned: int = 0

func _ready() -> void:
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

## Leña que quema por día una casa de este tipo en esta estación (0 = no quema).
static func wood_per_day(home_type: String, season: int) -> int:
	var row: Array = BURN.get(home_type, [0, 0, 0, 0])
	return int(row[clampi(season, 0, 3)])

## Quema la leña de una casa. Devuelve lo que faltó (0 = la casa quedó caliente).
static func burn(home_stored: Dictionary, need: int) -> int:
	var have: int = int(home_stored.get("wood", 0))
	var used: int = mini(have, need)
	home_stored["wood"] = have - used
	return need - used

func _svc(): return get_node_or_null("/root/Services")

func _on_day_changed(_day: int) -> void:
	if _gm == null: return
	# Presagio «Invierno eterno»: el otoño se vive como invierno
	var season: int = Presagios.cold_season(int(_gm.season))
	if season != AUTUMN and season != WINTER: return
	var svc = _svc()
	var bm = svc.building_manager if svc else null
	if bm == null: return
	var cold_homes := 0
	var burned := 0
	var sick: Array[String] = []
	for b in bm.placed_buildings:
		if not b.active or not BURN.has(b.type): continue
		var occ: Array = b.occupants if b.get("occupants") != null else []
		if occ.is_empty(): continue
		var need := wood_per_day(b.type, season) * Presagios.winter_wood_mult(season)
		var missing := burn(b.stored, need)
		burned += need - missing
		if missing <= 0: continue
		cold_homes += 1
		for v in occ:
			if not is_instance_valid(v) or not v.is_alive or v.needs.is_sick: continue
			if _rng.randf() < COLD_CHANCE[season]:
				v.needs.is_sick = true
				v.needs.sickness_type = "resfrio"
				v.needs.sickness_timer = _rng.randf_range(1.0, 2.0)
				v.needs.is_contagious = false
				sick.append(v.villager_name)
	last_cold_homes = cold_homes
	last_wood_burned = burned
	if burned > 0:
		_gm.recalc_resources()
	if cold_homes > 0:
		var msg := "🥶 %d %s sin leña" % [cold_homes, "casa" if cold_homes == 1 else "casas"]
		if not sick.is_empty():
			msg += ": se resfriaron %s" % ", ".join(sick)
		msg += ". Los vecinos la reponen del almacén si hay madera."
		_gm.game_notification.emit(msg, "warning")
