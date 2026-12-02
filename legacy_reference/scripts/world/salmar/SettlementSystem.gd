class_name SettlementSystem
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  El asentamiento crece (inspirado en Farthest Frontier y Manor Lords)
## ═══════════════════════════════════════════════════════════════════════════
##  Una vez por día de juego:
##  · DESEABILIDAD de cada vivienda según lo que tiene cerca: pozo, letrina,
##    granero, camino y faro encendido suman; talleres ruidosos y humo restan.
##    Los vecinos de una casa deseable están más contentos.
##  · NIVELES: una choza con deseabilidad ≥ 3 se convierte en casa, y una casa
##    con deseabilidad ≥ 5 en casa de piedra, pagando la diferencia de materiales
##    (lo hacen los propios vecinos, como en Farthest Frontier).
##  · APROBACIÓN de la aldea = ánimo medio. Alta y con lugar en las casas →
##    llegan náufragos de otros barcos del Éxodo. Baja tres días seguidos → una
##    familia se va en un bote (Manor Lords).
##  · CURANDERA: cada enfermo gasta 1 de hierbas por día y se cura más rápido.
## ═══════════════════════════════════════════════════════════════════════════

signal house_upgraded(building, new_type: String)

const UPGRADE: Dictionary = {
	"hut": {"to": "house", "min_des": 3},
	"house": {"to": "stone_house", "min_des": 5},
}
const NOISY: Array[String] = ["smelter", "blacksmith", "tannery", "charcoal_kiln", "sawmill"]
const APPROVAL_ARRIVAL: float = 65.0
const APPROVAL_LEAVE: float = 35.0
const ARRIVAL_CHANCE: float = 0.35
const HERB_HEAL_TIMER: float = 1.5
const HERB_HEAL_HEALTH: float = 10.0

var approval: float = 60.0
var low_approval_days: int = 0
var arrivals_total: int = 0
var departures_total: int = 0

var _gm: Node = null
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	add_to_group("settlement_system")
	_rng.randomize()
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day_changed)

func _svc(): return get_node_or_null("/root/Services")
## Para tests: si se asigna, se usa en lugar del BuildingManager de Services.
var bm_override: Node = null

func _bm():
	if bm_override: return bm_override
	var s = _svc()
	return s.building_manager if s else null
func _vm():
	var s = _svc()
	return s.villager_manager if s else null

# ── Deseabilidad ───────────────────────────────────────────────────────────

func _near(bm, types: Array, pos: Vector3, radius: float) -> bool:
	for t in types:
		for b in bm.get_buildings_of_type(t):
			if b.active and Vector2(b.position.x, b.position.z).distance_to(Vector2(pos.x, pos.z)) <= radius:
				return true
	return false

func desirability_of(house) -> int:
	var bm = _bm()
	if bm == null or not bm.has_method("get_buildings_of_type"): return 0
	var p: Vector3 = house.position
	var d := 0
	if _near(bm, ["well"], p, 25.0): d += 2
	if _near(bm, ["latrine"], p, 30.0): d += 1
	if _near(bm, ["granary", "storehouse"], p, 40.0): d += 1
	if _near(bm, ["road"], p, 8.0): d += 1
	var ls = get_tree().get_first_node_in_group("lighthouse_system")
	if ls and ls.is_in_light(p): d += 1
	if _near(bm, NOISY, p, 15.0): d -= 2
	return d

# ── Ciclo diario ───────────────────────────────────────────────────────────

func _on_day_changed(_day: int) -> void:
	_temple_blessing()
	_update_houses()
	_update_approval()
	_heal_with_herbs()
	_winter_forecast()
	_tool_wear()

## Templo de las mareas: mientras haya uno, la aldea anda un poco mejor de ánimo.
const TEMPLE_MOOD: float = 3.0
func _temple_blessing() -> void:
	var bm = _bm()
	var vm = _vm()
	if bm == null or vm == null: return
	var has := false
	for b in bm.placed_buildings:
		if b.active and b.type == "tide_temple": has = true; break
	if not has: return
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive:
			v.needs.add_mood_buff("templo", TEMPLE_MOOD, 420.0)

## Las herramientas se gastan: 1 por día cada 12 trabajadores que las usan
## (WorkEfficiency). Sin herramientas se trabaja igual, pero un 25 % más lento.
func _tool_wear() -> void:
	var vm = _vm()
	if _gm == null or vm == null or not "villagers" in vm: return
	var users := 0
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and WorkEfficiency.uses_tools(v.job):
			users += 1
	var wear := WorkEfficiency.daily_wear(users)
	# Saber «Temple de sal»: duran el doble (la fracción se tira a la suerte, si no
	# con pocos trabajadores el desgaste de 1 por día no cambiaría nunca)
	var m := Saberes.tool_wear_mult()
	if m < 1.0:
		var exact := float(wear) * m
		wear = int(exact) + (1 if randf() < exact - floor(exact) else 0)
	if wear <= 0: return
	_gm.recalc_resources()
	var have: int = int(_gm.resources.get("tools", 0))
	if have <= 0: return
	var used := mini(wear, have)
	_gm.spend_resource("tools", used)
	if have - used <= 0:
		_gm.game_notification.emit("🔨 Se gastaron las últimas herramientas: se trabaja un 25 % más lento. La herrería las hace con lingotes de hierro y carbón.", "warning")
	elif have - used <= used * 3:
		_gm.game_notification.emit("🔨 Quedan %d herramientas (se gastan %d por día)." % [have - used, used], "info")

## Avisa en otoño e invierno si la comida guardada no alcanza (ver WinterForecast).
func _winter_forecast() -> void:
	if _gm == null: return
	_gm.recalc_resources()
	var food: int = int(_gm.resources.get("food", 0))
	var msg := WinterForecast.message(food, int(_gm.population), int(_gm.season), int(_gm.day))
	if msg != "":
		_gm.game_notification.emit(msg, "warning")
	var wood_msg := WinterForecast.firewood_message(int(_gm.resources.get("wood", 0)), int(_gm.population), int(_gm.season), int(_gm.day))
	if wood_msg != "":
		_gm.game_notification.emit(wood_msg, "warning")

func _update_houses() -> void:
	var bm = _bm()
	if bm == null: return
	for b in bm.placed_buildings.duplicate():
		if not b.active or not b.type in ["hut", "house", "stone_house"]: continue
		var des := desirability_of(b)
		b.set_meta("desirability", des)
		# Ánimo: los vecinos de una casa deseable están más contentos.
		for v in b.occupants:
			if is_instance_valid(v) and v.is_alive:
				v.needs.happiness = clampf(v.needs.happiness + des * 0.6, 0.0, 100.0)
		var up: Dictionary = UPGRADE.get(b.type, {})
		if up.is_empty() or des < int(up.min_des): continue
		# La casa de madera llega con la Aldea; la de piedra, con el Pueblo (SettlementTiers)
		if not SettlementTiers.can_build(str(up.to)): continue
		_try_upgrade(bm, b, str(up.to))

func _try_upgrade(bm, b, new_type: String) -> void:
	var old_cost: Dictionary = BuildingData3D.get_building(b.type).get("cost", {})
	var new_data: Dictionary = BuildingData3D.get_building(new_type)
	var diff: Dictionary = {}
	for res in new_data.get("cost", {}):
		var n: int = int(new_data.cost[res]) - int(old_cost.get(res, 0))
		if n > 0: diff[res] = n
	if not _gm.has_resources(diff): return
	for res in diff:
		_gm.spend_resource(res, int(diff[res]))
	var old_name: String = b.data.get("name", b.type)
	if bm.has_method("_index_remove"): bm._index_remove(b)
	b.type = new_type
	b.data = new_data
	b.housing_total = int(new_data.get("provides", {}).get("housing", b.housing_total))
	for k in new_data.get("storage", {}):
		if not b.stored.has(k): b.stored[k] = 0
	if bm.has_method("_index_add"): bm._index_add(b)
	if b.node and is_instance_valid(b.node):
		var rot: float = b.node.rotation.y
		var parent: Node = b.node.get_parent()
		b.node.queue_free()
		var vis := BuildingVisuals.create_building_visual(new_type, b.position, new_data)
		vis.rotation.y = rot
		if parent: parent.add_child(vis)
		b.node = vis
		StiltsVisual.apply(b)   # si estaba sobre pilotes, el modelo nuevo también
	house_upgraded.emit(b, new_type)
	_gm.game_notification.emit("🏡 Los vecinos mejoraron su %s: ahora es %s." % [old_name, new_data.get("name", new_type)], "success")

func _update_approval() -> void:
	var vm = _vm()
	if vm == null or not "villagers" in vm: return
	var total := 0.0
	var n := 0
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive:
			total += float(v.needs.happiness)
			n += 1
	if n == 0: return
	approval = total / n
	if approval < APPROVAL_LEAVE:
		low_approval_days += 1
	else:
		low_approval_days = 0
	if approval >= APPROVAL_ARRIVAL and _free_housing() >= 2 and _rng.randf() < ARRIVAL_CHANCE * SettlementTiers.arrival_mult():
		var food := _food_total()
		if arrivals_fed(food, n, int(_gm.season)):
			_arrival()
		elif _gm.season != _arrivals_blocked_season:
			_arrivals_blocked_season = int(_gm.season)
			_gm.game_notification.emit("⛵ Un bote de náufragos ve la aldea sin reservas de comida y sigue de largo. Guardá comida para recibir gente.", "warning")
	elif low_approval_days >= 3 and n > 3:
		low_approval_days = 0
		_departure(vm)

## Llegan náufragos solo si hay comida guardada para unos días por persona (más días
## cuanto más cerca está el invierno). Partida emulada del 2-dic: la aldea pasó de 8 a
## 30 con 50 de comida guardada y el invierno la vació.
const FOOD_DAYS_TO_RECEIVE: Array[float] = [4.0, 5.0, 8.0, 10.0]   ## primavera, verano, otoño, invierno
const MEALS_PER_DAY: float = 1.3   ## lo que estima WinterForecast (~255 comidas para 28 personas en 7 días)
var _arrivals_blocked_season: int = -1

static func arrivals_fed(food: int, pop: int, season: int) -> bool:
	var days: float = FOOD_DAYS_TO_RECEIVE[clampi(season, 0, 3)]
	return float(food) >= float(pop + 2) * MEALS_PER_DAY * days

func _food_total() -> int:
	var n := 0
	for f in ResourceManager.FOOD_TYPES: n += int(_gm.resources.get(f, 0))
	return n

func _free_housing() -> int:
	var bm = _bm()
	if bm == null: return 0
	var free := 0
	for b in bm.placed_buildings:
		if b.active and b.type in ["hut", "house", "stone_house"]:
			var cap: int = b.housing_total if b.housing_total > 0 else int(b.data.get("provides", {}).get("housing", 0))
			free += maxi(cap - b.occupants.size(), 0)
	return free

func _arrival() -> void:
	var vm = _vm()
	if vm == null or not vm.has_method("spawn_villager"): return
	var camp: Vector3 = vm._camp_pos if "_camp_pos" in vm else Vector3.ZERO
	var names: Array[String] = []
	for i in range(2):
		var pos := camp + Vector3(_rng.randf_range(-5, 5), 0, _rng.randf_range(-5, 5))
		var v = vm.spawn_villager(pos)
		if v: names.append(v.villager_name)
	arrivals_total += names.size()
	if not names.is_empty():
		_gm.game_notification.emit(
			"⛵ Llegan náufragos de otro barco del Éxodo: %s. La aldea los recibe (aprobación %d %%)." % [" y ".join(names), int(approval)],
			"success")

func _departure(vm) -> void:
	var cand = null
	for v in vm.villagers:
		if is_instance_valid(v) and v.is_alive and not v.is_militia:
			if cand == null or v.needs.happiness < cand.needs.happiness:
				cand = v
	if cand == null: return
	var who: String = cand.villager_name
	# Se va: sale de la casa, del trabajo y de la lista, sin contarse como muerte.
	if cand.current_state:
		cand.current_state.exit()
		cand.current_state = null
	if cand.home_ref != null and cand in cand.home_ref.occupants:
		cand.home_ref.occupants.erase(cand)
	if cand.workplace_ref != null and "workers" in cand.workplace_ref and cand in cand.workplace_ref.workers:
		cand.workplace_ref.workers.erase(cand)
	vm.villagers.erase(cand)
	if vm.has_signal("population_changed"):
		vm.population_changed.emit(vm.villagers.size())
	if vm.has_method("_sync_population"):
		vm._sync_population()
	cand.is_alive = false
	cand.queue_free()
	departures_total += 1
	_gm.game_notification.emit(
		"🚣 %s se fue en un bote: la aldea está descontenta (aprobación %d %%). Más comida variada, casas y calor la suben." % [who, int(approval)],
		"danger")

# ── Curandera ──────────────────────────────────────────────────────────────

func _heal_with_herbs() -> void:
	var vm = _vm()
	if vm == null or not "villagers" in vm: return
	var healed := 0
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive or not v.needs.is_sick: continue
		if not _gm.spend_resource("herbs", 1): break
		v.needs.sickness_timer = maxf(float(v.needs.sickness_timer) - HERB_HEAL_TIMER, 0.0)
		v.needs.health = minf(float(v.needs.health) + HERB_HEAL_HEALTH, 100.0)
		healed += 1
	if healed > 0:
		_gm.game_notification.emit("🌿 La curandera atendió a %d enfermos con hierbas." % healed, "info")

# ── Guardado ───────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"approval": approval, "low_days": low_approval_days, "arrivals": arrivals_total, "departures": departures_total}

func deserialize(data: Dictionary) -> void:
	approval = float(data.get("approval", 60.0))
	low_approval_days = int(data.get("low_days", 0))
	arrivals_total = int(data.get("arrivals", 0))
	departures_total = int(data.get("departures", 0))
