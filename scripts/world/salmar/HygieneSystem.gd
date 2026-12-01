class_name HygieneSystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Higiene (inspirado en Farthest Frontier)
## ═══════════════════════════════════════════════════════════════════════════
##  Una vez por día: quien vive en una casa sin letrina a menos de 30 m tiene
##  una chance de enfermar de disentería (no contagiosa). Los que no tienen casa
##  corren una chance menor (hacen sus necesidades lejos). Más gente en la misma
##  casa = más riesgo.
## ═══════════════════════════════════════════════════════════════════════════

const DYSENTERY_CHANCE: float = 0.05        ## por día, casa sin letrina
const CROWDING_EXTRA: float = 0.01          ## por cada habitante extra en la casa
const HOMELESS_CHANCE: float = 0.02
const DEFAULT_RADIUS: float = 30.0

var _gm: Node = null
var _rng := RandomNumberGenerator.new()
var last_day_cases: int = 0

func _ready() -> void:
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

func _svc(): return get_node_or_null("/root/Services")

## ¿Hay una letrina activa cerca de esta posición?
func has_sanitation(pos: Vector3) -> bool:
	var svc = _svc()
	var bm = svc.building_manager if svc else null
	if bm == null or not bm.has_method("get_buildings_of_type"): return false
	for l in bm.get_buildings_of_type("latrine"):
		if not l.active: continue
		var r: float = float(l.data.get("provides", {}).get("sanitation_radius", DEFAULT_RADIUS))
		if Vector2(l.position.x, l.position.z).distance_to(Vector2(pos.x, pos.z)) <= r:
			return true
	return false

func _on_day_changed(_day: int) -> void:
	var svc = _svc()
	var vm = svc.villager_manager if svc else null
	if vm == null or not "villagers" in vm: return
	var cases: Array[String] = []
	var checked_homes: Dictionary = {}
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive or v.needs.is_sick: continue
		var chance := 0.0
		if v.home_ref == null or v.home_ref.type == "camp":
			chance = HOMELESS_CHANCE
		else:
			var key = v.home_ref
			if not checked_homes.has(key):
				checked_homes[key] = has_sanitation(v.home_ref.position)
			if not checked_homes[key]:
				var occ: int = v.home_ref.occupants.size() if v.home_ref.get("occupants") != null else 1
				chance = DYSENTERY_CHANCE + CROWDING_EXTRA * maxi(occ - 1, 0)
		if chance > 0.0 and _rng.randf() < chance:
			v.needs.is_sick = true
			v.needs.sickness_type = "disenteria"
			v.needs.sickness_timer = _rng.randf_range(1.0, 2.5)
			v.needs.is_contagious = false
			cases.append(v.villager_name)
	last_day_cases = cases.size()
	if not cases.is_empty() and _gm:
		_gm.game_notification.emit(
			"🤢 Disentería: %s. Una letrina a menos de 30 m de cada casa la evita." % ", ".join(cases), "warning")
