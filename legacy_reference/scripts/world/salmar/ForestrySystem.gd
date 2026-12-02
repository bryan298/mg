class_name ForestrySystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Silvicultura: los leñadores replantan
## ═══════════════════════════════════════════════════════════════════════════
##  Un árbol talado deja un tocón que se pudre y el lugar queda muerto: el bosque
##  cerca de la aldea se acababa y el leñador caminaba cada vez más lejos. Las
##  semillas que suelta cada árbol al caer (1–3, de su especie) se guardaban sin uso.
##
##  Cada amanecer, cada leñería con trabajadores replanta en los claros muertos de
##  su radio: 2 plantines por trabajador, de la especie de cada claro (el modelo es
##  de esa especie), mientras haya semillas. El plantín crece tres días
##  (TreeManager.SAPLING_GROW_SECONDS) y vuelve a ser talable.
## ═══════════════════════════════════════════════════════════════════════════

const PER_WORKER: int = 2
const RADIUS: float = 26.0
const SEED_NAMES: Dictionary = {"pine_seed": "pino", "oak_seed": "roble", "birch_seed": "abedul"}

var _gm: Node = null

func _ready() -> void:
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

## Qué claros plantar: los más cercanos primero, solo si hay semilla de esa especie.
## `spots` = [{idx, seed, dist}], `seeds` = {seed_key: cantidad} (se descuenta acá).
static func pick(spots: Array, seeds: Dictionary, budget: int) -> Array:
	var sorted := spots.duplicate()
	sorted.sort_custom(func(a, b): return a.dist < b.dist)
	var out: Array = []
	for s in sorted:
		if out.size() >= budget: break
		var k: String = s.seed
		if k == "" or int(seeds.get(k, 0)) <= 0: continue
		seeds[k] = int(seeds[k]) - 1
		out.append(s)
	return out

func _on_day_changed(_day: int) -> void:
	var svc = get_node_or_null("/root/Services")
	var bm = svc.building_manager if svc else null
	var tm = get_node_or_null("/root/Main/TreeManager")
	if bm == null or tm == null or _gm == null: return
	_gm.recalc_resources()
	var seeds: Dictionary = {}
	for k in SEED_NAMES:
		seeds[k] = int(_gm.resources.get(k, 0))
	var planted: Dictionary = {}
	for b in bm.placed_buildings:
		if b.type != "lumberjack" or not b.active: continue
		var workers: int = b.workers.size() if "workers" in b else 0
		if workers <= 0: continue
		var chosen := pick(tm.dead_spots_near(b.position, RADIUS), seeds, workers * PER_WORKER)
		for s in chosen:
			if _gm.spend_resource(s.seed, 1) and tm.plant_tree(s.idx):
				planted[s.seed] = int(planted.get(s.seed, 0)) + 1
	if planted.is_empty(): return
	var parts: Array[String] = []
	for k in planted:
		parts.append("%d de %s" % [planted[k], SEED_NAMES[k]])
	_gm.game_notification.emit("🌱 Los leñadores replantaron %s: en tres días se pueden talar." % ", ".join(parts), "info")
