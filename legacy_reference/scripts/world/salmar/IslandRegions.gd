class_name IslandRegions
extends Node
## ═══════════════════════════════════════════════════════════════════════════
##  Regiones de la isla e influencia (SALMAR_GUERRA.md, fase 1; como Manor Lords)
## ═══════════════════════════════════════════════════════════════════════════
##  La isla de inicio se parte en regiones (Voronoi sobre la tierra, con semillas
##  bien separadas). Cada una tiene nombre y lo que la distingue: bosque, piedra,
##  costa o tierra fértil. La aldea empieza dueña de la suya; el resto está libre.
##  · Influencia: se junta cada día (más con más nivel, faros encendidos y regiones)
##    y con hitos (un campamento de Saqueadores destruido).
##  · Reclamar una región libre cuesta influencia; la de un señor rival, el doble y
##    trae guerra (fase 4).
##  · Solo se construye en regiones propias (los caminos y los faros, en cualquiera).
## ═══════════════════════════════════════════════════════════════════════════

static var current: IslandRegions = null
signal owners_changed

const SAMPLE_STEP := 8.0            ## metros entre muestras de tierra
const SAMPLE_REACH := 540.0         ## radio de muestreo alrededor del centro
const MIN_SEED_DIST := 105.0        ## semillas más juntas que esto no se aceptan
const MAX_REGIONS := 7
const CLAIM_COST := 60              ## influencia para una región libre
const RIVAL_CLAIM_MULT := 2         ## la de un rival cuesta el doble (y trae guerra)
const FREE_BUILD_TYPES := ["road", "camp"]

const KIND_NAMES := {"bosque": "bosque", "piedra": "piedra", "costa": "costa", "fertil": "tierra fértil"}
const NAMES := {
	"bosque": ["Los Pinares", "El Robledal", "Bosque del Cuervo"],
	"piedra": ["Cantera Gris", "Lomas del Viento", "Peña Alta"],
	"costa": ["La Caleta", "Playa de los Restos", "Las Salinas Viejas"],
	"fertil": ["El Valle Manso", "Los Prados", "La Vega"],
}

var regions: Array = []        ## [{id, name, kind, seed: Vector2, owner: "player"|"libre"|"rival", area}]
var influence: float = 0.0
var _seeds: PackedVector2Array = PackedVector2Array()
var _gm: Node = null
var _ready_done := false

func _ready() -> void:
	current = self
	add_to_group("island_regions")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day)

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Semillas por "el más lejano primero": arranca en el campamento y suma la muestra
## de tierra que queda más lejos de todas las elegidas, hasta `max_n` o hasta que la
## más lejana quede a menos de `min_dist` (regiones demasiado chicas).
static func pick_seeds(land: PackedVector2Array, start: Vector2, max_n: int, min_dist: float) -> PackedVector2Array:
	var seeds := PackedVector2Array([start])
	if land.is_empty(): return seeds
	var best_d := PackedFloat32Array()
	best_d.resize(land.size())
	for i in land.size():
		best_d[i] = land[i].distance_to(start)
	while seeds.size() < max_n:
		var far_i := -1
		var far_d := 0.0
		for i in land.size():
			if best_d[i] > far_d:
				far_d = best_d[i]; far_i = i
		if far_i < 0 or far_d < min_dist: break
		var s: Vector2 = land[far_i]
		seeds.append(s)
		for i in land.size():
			best_d[i] = minf(best_d[i], land[i].distance_to(s))
	return seeds

## Celdas de tierra unidas a (sx, sz) en una grilla `n`×`n` (4 vecinos). Si el punto
## de partida no es tierra, arranca en la celda de tierra más cercana.
static func flood_connected(is_land: PackedByteArray, n: int, sx: int, sz: int) -> PackedInt32Array:
	var start := sz * n + sx
	if is_land[start] != 1:
		var best := -1
		var bd := INF
		for k in is_land.size():
			if is_land[k] == 1:
				var d := Vector2(k % n - sx, k / n - sz).length_squared()
				if d < bd: bd = d; best = k
		if best < 0: return PackedInt32Array()
		start = best
	var seen := PackedByteArray(); seen.resize(is_land.size())
	var out := PackedInt32Array()
	var stack := [start]
	seen[start] = 1
	while not stack.is_empty():
		var k: int = stack.pop_back()
		out.append(k)
		var x := k % n
		var z := k / n
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var nz: int = z + d.y
			if nx < 0 or nz < 0 or nx >= n or nz >= n: continue
			var nk := nz * n + nx
			if seen[nk] == 0 and is_land[nk] == 1:
				seen[nk] = 1
				stack.append(nk)
	return out

## Región de un punto: la semilla más cercana (-1 si no hay).
static func nearest(seeds: PackedVector2Array, p: Vector2) -> int:
	var best := -1
	var bd := INF
	for i in seeds.size():
		var d := p.distance_squared_to(seeds[i])
		if d < bd:
			bd = d; best = i
	return best

## Qué distingue a una región según sus muestras: {height_mean, coast_share, forest_mean}.
## Un nombre que no se repita: primero los de su clase; si se acabaron, uno libre de
## cualquier otra (dos "La Caleta" en la misma isla confundían el panel y la Crónica).
static func region_name(kind: String, used: Dictionary) -> String:
	for n in NAMES.get(kind, []):
		if not used.has(n):
			used[n] = true
			return String(n)
	for k in NAMES:
		for n in NAMES[k]:
			if not used.has(n):
				used[n] = true
				return String(n)
	var extra := "Región %d" % (used.size() + 1)
	used[extra] = true
	return extra

static func classify(stats: Dictionary, high_h: float) -> String:
	if float(stats.get("coast_share", 0.0)) > 0.35: return "costa"
	if float(stats.get("height_mean", 0.0)) > high_h: return "piedra"
	if float(stats.get("forest_mean", 0.0)) > 0.12: return "bosque"
	return "fertil"

## Influencia por día: 1 de base, +1 por nivel de la aldea, +1 por faro encendido y
## +0,5 por cada región propia además de la primera.
static func daily_influence(tier: int, lit_faros: int, owned: int) -> float:
	return 1.0 + float(tier) + float(lit_faros) + maxf(float(owned - 1), 0.0) * 0.5

static func claim_cost(owner: String) -> int:
	return CLAIM_COST * (RIVAL_CLAIM_MULT if owner == "rival" else 1)

## ¿Se puede reclamar? "" si sí; si no, por qué.
static func claim_problem(owner: String, influence_now: float, adjacent: bool) -> String:
	if owner == "player": return "Ya es de Salmar."
	if not adjacent: return "Tiene que tocar una región de Salmar."
	if influence_now < claim_cost(owner): return "Falta influencia: %d de %d." % [int(influence_now), claim_cost(owner)]
	return ""

# ── Armar las regiones de esta isla ─────────────────────────────────────────

func _world():
	return get_node_or_null("/root/Main/WorldGenerator")

## Se llama cuando el mundo está generado (Main). En una partida cargada, después
## se pisan los dueños con lo guardado.
func build(camp: Vector3) -> void:
	var w = _world()
	if w == null: return
	var center: Vector3 = w._center
	# Muestras de tierra en una grilla, y solo las UNIDAS al campamento (relleno desde
	# ahí): sin esto entraban las islas vecinas y los cayos como regiones de 1 ha.
	var cells := int(SAMPLE_REACH * 2.0 / SAMPLE_STEP) + 1
	var origin := Vector2(center.x - SAMPLE_REACH, center.z - SAMPLE_REACH)
	var is_land := PackedByteArray(); is_land.resize(cells * cells)
	var hgrid := PackedFloat32Array(); hgrid.resize(cells * cells)
	for iz in cells:
		for ix in cells:
			var px := origin.x + ix * SAMPLE_STEP
			var pz := origin.y + iz * SAMPLE_STEP
			var k := iz * cells + ix
			if not w.is_water_at(px, pz):
				var h: float = w.get_height(px, pz)
				if h > float(w.sea_level) + 0.4:
					is_land[k] = 1
					hgrid[k] = h
	var start_ix := clampi(int(round((camp.x - origin.x) / SAMPLE_STEP)), 0, cells - 1)
	var start_iz := clampi(int(round((camp.z - origin.y) / SAMPLE_STEP)), 0, cells - 1)
	var keep := flood_connected(is_land, cells, start_ix, start_iz)
	var land := PackedVector2Array()
	var hs := PackedFloat32Array()
	var heights: Array = []
	for k in keep:
		land.append(origin + Vector2(k % cells, k / cells) * SAMPLE_STEP)
		hs.append(hgrid[k])
		heights.append(hgrid[k])
	_seeds = pick_seeds(land, Vector2(camp.x, camp.z), MAX_REGIONS, MIN_SEED_DIST)
	# Vecinas de verdad: dos regiones son vecinas si dos celdas de tierra pegadas
	# caen una en cada una.
	_adj.clear()
	var region_of := {}
	for k in keep:
		region_of[k] = nearest(_seeds, origin + Vector2(k % cells, k / cells) * SAMPLE_STEP)
	for k in keep:
		var a_id: int = region_of[k]
		for nk in [k + 1, k + cells]:
			if region_of.has(nk) and int(region_of[nk]) != a_id:
				_link(a_id, int(region_of[nk]))
	# Estadísticas por región
	var n := _seeds.size()
	var sum_h := PackedFloat32Array(); sum_h.resize(n)
	var coast := PackedInt32Array(); coast.resize(n)
	var forest := PackedFloat32Array(); forest.resize(n)
	var count := PackedInt32Array(); count.resize(n)
	for i in land.size():
		var r := nearest(_seeds, land[i])
		count[r] += 1
		sum_h[r] += hs[i]
		var p: Vector2 = land[i]
		if w.is_water_at(p.x + 20, p.y) or w.is_water_at(p.x - 20, p.y) or w.is_water_at(p.x, p.y + 20) or w.is_water_at(p.x, p.y - 20):
			coast[r] += 1
		if w._forest_noise:
			forest[r] += maxf(w._forest_noise.get_noise_2d(p.x, p.y), 0.0)
	heights.sort()
	var high_h: float = float(heights[int(heights.size() * 0.7)]) if not heights.is_empty() else 5.0
	regions.clear()
	var used := {}
	for r in n:
		var c: int = maxi(count[r], 1)
		var stats := {"height_mean": sum_h[r] / c, "coast_share": float(coast[r]) / c, "forest_mean": forest[r] / c}
		var kind := classify(stats, high_h)
		var rname := region_name(kind, used)
		regions.append({"id": r, "name": rname, "kind": kind,
			"seed": _seeds[r], "owner": "player" if r == 0 else "libre", "area": count[r] * SAMPLE_STEP * SAMPLE_STEP})
	_ready_done = true
	owners_changed.emit()

# ── Consultas ───────────────────────────────────────────────────────────────

func region_at(pos: Vector3) -> int:
	return nearest(_seeds, Vector2(pos.x, pos.z))

func owner_at(pos: Vector3) -> String:
	var r := region_at(pos)
	return String(regions[r].owner) if r >= 0 and r < regions.size() else "player"

## ¿Se puede construir este tipo acá? (sin regiones armadas, como antes: sí)
static func can_build_at(btype: String, pos: Vector3) -> bool:
	if current == null or not current._ready_done: return true
	if btype in FREE_BUILD_TYPES: return true
	return current.owner_at(pos) == "player"

func owned_count() -> int:
	return regions.filter(func(r): return r.owner == "player").size()

var _adj: Dictionary = {}     ## id → [ids vecinas] (frontera compartida)

func _link(a: int, b: int) -> void:
	if not _adj.has(a): _adj[a] = []
	if not _adj.has(b): _adj[b] = []
	if not b in _adj[a]: _adj[a].append(b)
	if not a in _adj[b]: _adj[b].append(a)

func neighbors(id: int) -> Array:
	return _adj.get(id, [])

## ¿Toca alguna región de ese dueño? (comparten frontera en tierra)
func adjacent_to(id: int, owner: String) -> bool:
	for n in neighbors(id):
		if String(regions[n].owner) == owner: return true
	return false

## ¿Toca alguna región de Salmar?
func adjacent_to_player(id: int) -> bool:
	return adjacent_to(id, "player")

func owned_by(owner: String) -> Array:
	return regions.filter(func(r): return String(r.owner) == owner).map(func(r): return int(r.id))

# ── Reclamar e influencia ───────────────────────────────────────────────────

func claim(id: int) -> String:
	if id < 0 or id >= regions.size(): return "No existe."
	var r: Dictionary = regions[id]
	var prob := claim_problem(String(r.owner), influence, adjacent_to_player(id))
	if prob != "": return prob
	if String(r.owner) == "rival":
		return "Reclamar tierras de un señor es la guerra (todavía no)."
	influence -= claim_cost(String(r.owner))
	r.owner = "player"
	owners_changed.emit()
	Chronicle.write("region", "Salmar reclamó %s." % String(r.name))
	if _gm: _gm.game_notification.emit("Salmar reclamó %s: ya se puede construir ahí." % String(r.name), "success")
	return ""

## Premios por hitos (como en Manor Lords: nivel del pueblo y campamentos limpiados).
const BONUS := {"nivel": 40.0, "faro": 20.0, "campamento": 30.0}

static func reward(kind: String, why: String) -> void:
	if current: current.add_influence(float(BONUS.get(kind, 0.0)), why)

func add_influence(amount: float, why: String = "") -> void:
	influence += amount
	if _gm and why != "":
		_gm.game_notification.emit("Influencia +%d: %s" % [int(amount), why], "info")

func _on_day(_d: int) -> void:
	var tier: int = SettlementTiers.current.tier if SettlementTiers.current else 0
	var ls := get_tree().get_first_node_in_group("lighthouse_system") if is_inside_tree() else null
	var lit: int = int(ls.lit_count()) if ls and ls.has_method("lit_count") else 0
	influence += daily_influence(tier, lit, owned_count())

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var owners := {}
	for r in regions: owners[str(r.id)] = r.owner
	return {"influence": influence, "owners": owners}

func deserialize(d: Dictionary) -> void:
	influence = float(d.get("influence", 0.0))
	var owners: Dictionary = d.get("owners", {})
	for r in regions:
		if owners.has(str(r.id)): r.owner = String(owners[str(r.id)])
	owners_changed.emit()
