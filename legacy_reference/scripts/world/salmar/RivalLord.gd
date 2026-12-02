class_name RivalLord
extends Node3D
## Los del Segundo Barco (SALMAR_GUERRA.md, fase 3). De los tres barcos del Éxodo,
## el segundo también llegó, a la otra punta de la isla. Arman su aldea con los mismos
## edificios que Salmar, crecen con su economía y, más adelante, reclutan y reclaman.
##
## Reglas puras (GUT): `pop_cap`, `next_build`, `daily_income`, `tier_of`, `day`,
## `ring_slots`. La parte de escena elige el asiento, ubica cada edificio en tierra
## pareja de su región y lo dibuja con BuildingVisuals.

signal grew(btype: String)

static var current: RivalLord = null

const FACTION := "Los del Segundo Barco"
const LORD := "Bermudo, capitán del segundo barco"
const COLOR := Color(0.45, 0.12, 0.13)       ## granate: su estandarte, su región y sus soldados (Salmar va de glasto)
const MIN_DIST := 170.0                       ## metros mínimos entre los dos campamentos
const START_BUILT := {"camp": 1, "hut": 1}
const START_POP := 9
const START_WEALTH := 25.0
const ANNOUNCE_DAY := 2                       ## el humo se ve al segundo día

## Riqueza que cuesta cada edificio (su "madera y piedra", en una sola cifra).
const COST := {"hut": 14, "house": 30, "lumberjack": 22, "farm": 26, "well": 12, "storehouse": 34,
	"granary": 30, "barracks": 55, "watchtower": 40, "blacksmith": 50}
## El orden en que crece una aldea sensata: techo, leña, comida, agua, depósito, y
## recién después cuartel y torres.
const ORDER := ["hut", "lumberjack", "farm", "hut", "well", "storehouse", "farm", "house", "barracks",
	"hut", "farm", "house", "watchtower", "granary", "house", "blacksmith", "house", "farm", "house", "watchtower"]
const MAX_BUILDINGS := 24
const REGION_BUILDINGS := 6        ## cada región extra deja levantar 6 edificios más
## Influencia (como la de Salmar, IslandRegions): la suya rinde un cuarto más, porque
## su señor es de los que se expanden (era "expansion" 0,8 en la isla 1).
const EXPANSION := 1.25
const START_INFLUENCE := 20.0
const TIER_BONUS := 40.0           ## al subir de nivel, como Salmar
const HOUSING := {"camp": 6, "hut": 3, "house": 5}
## Sus compañías: más chicas que las de Salmar (su aldea es de 10 a 30 personas).
const KINDS := {
	"lanceros": {"size": 6, "weapon": "spear", "armor": "leather"},
	"arqueros": {"size": 5, "weapon": "bow", "armor": "none"},
	"espadachines": {"size": 4, "weapon": "sword", "armor": "chainmail"},
}
const RECRUIT_ORDER := ["lanceros", "arqueros", "lanceros", "espadachines", "arqueros", "lanceros"]
const SOLDIER_SHARE := 0.35        ## nunca más de un tercio largo de su gente en armas
const SOLDIER_COST := 5.0          ## riqueza por soldado (equipo)
const VISIBLE_VILLAGERS := 7       ## aldeanos que se ven caminando (el resto, en sus casas)
const NAMES_M := ["Bermudo", "Fruela", "Nuño", "Ordoño", "Sancho", "Vela", "Gonzalo", "Ramiro", "Munio", "Tello", "Froila", "Sisnando", "Pelayo", "Ansur", "Gutier", "Diego"]
const NAMES_F := ["Urraca", "Elvira", "Toda", "Goto", "Sancha", "Mumadona", "Jimena", "Aldonza", "Teresa", "Onneca"]

## Afuera (más lejos del centro): lo que necesita lugar o mira al bosque.
const OUTER := ["farm", "lumberjack", "watchtower"]
## Exigencias para el asiento, de la mejor a la más floja: [alcance, desnivel máximo,
## metros sobre el mar, sin agua a menos de]. La arena de la playa llega a ~2 m.
const SEAT_LEVELS := [[7.0, 1.4, 2.5, 30.0], [6.0, 1.9, 2.0, 18.0], [5.0, 2.6, 1.6, 10.0]]
const SLOT_ABOVE_SEA := 1.6      ## cada edificio
const SLOT_DROP := 2.2           ## desnivel que aguanta un edificio en 7 m (un campo, más)
const RING_FIRST := 13.0
const RING_STEP := 9.0
const RING_COUNT := 9
const RING_GAP := 10.0
const POST_REACH := 32.0         ## alrededor de un puesto se edifica hasta esta distancia
const MIN_CAPACITY := 18         ## lugares parejos que pide para fundar en una región

var active := false
var region_id := -1
var seat := Vector3.ZERO
var eco := {}                 ## {day, pop, wealth, built: {tipo: n}}
var buildings: Array = []     ## [{type, pos: Vector3}]
var announced := false
var at_war := false            ## fase 4: en guerra sus soldados son "enemy_soldiers"
var outposts: Array = []       ## Vector3: el puesto (torre y estandarte) de cada región que reclamó
var _post_flags: Array = []
var _units: Array = []
var _gm: Node = null
var _visuals: Array = []
var _banner: Node3D = null

func _ready() -> void:
	current = self
	add_to_group("rival_lord")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(_on_day)

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

static func new_eco() -> Dictionary:
	return {"day": 0, "pop": START_POP, "wealth": START_WEALTH, "built": START_BUILT.duplicate(), "blocked": {}, "companies": [],
		"influence": START_INFLUENCE, "tier_seen": 0, "owned": 1, "skip": []}

static func total_built(built: Dictionary) -> int:
	var n := 0
	for k in built: n += int(built[k])
	return n

## Cuánta gente entra bajo techo.
static func pop_cap(built: Dictionary) -> int:
	var cap := 0
	for k in HOUSING: cap += int(built.get(k, 0)) * int(HOUSING[k])
	return cap

## Qué construye después: con la gente al tope, primero techo; si no, el siguiente
## del ORDER que todavía falta; terminado el orden, casas y campos hasta el tope.
## `blocked`: tipos que hace poco no encontraron lugar parejo (se saltean unos días
## para que la aldea no se quede trabada esperando un lugar que no hay).
static func next_build(built: Dictionary, pop: int, blocked: Dictionary = {}, cap: int = MAX_BUILDINGS) -> String:
	var total := total_built(built)
	if total >= cap: return ""
	if pop >= pop_cap(built):
		var roof := "house" if int(built.get("hut", 0)) >= 3 else "hut"
		if not blocked.has(roof): return roof
		var other := "hut" if roof == "house" else "house"
		if not blocked.has(other): return other
	var seen := {}
	for t in ORDER:
		seen[t] = int(seen.get(t, 0)) + 1
		if int(built.get(t, 0)) < int(seen[t]) and not blocked.has(t): return t
	for t in ["house", "farm", "hut"]:
		if not blocked.has(t): return t
	return ""

## Un tipo que no encontró lugar queda salteado BLOCK_DAYS días.
const BLOCK_DAYS := 6

static func unblock(e: Dictionary) -> void:
	var bl: Dictionary = e.get("blocked", {})
	for t in bl.keys():
		if int(bl[t]) <= int(e.day): bl.erase(t)

static func daily_income(built: Dictionary, pop: int) -> float:
	return 3.0 + 2.0 * int(built.get("lumberjack", 0)) + 3.0 * int(built.get("farm", 0)) \
		+ 1.0 * int(built.get("storehouse", 0)) + 0.3 * pop

## La gente crece si hay techo y comida (cada campo da para 7, el granero para 3).
static func food_ok(built: Dictionary, pop: int) -> bool:
	return 8 + 7 * int(built.get("farm", 0)) + 3 * int(built.get("granary", 0)) > pop

## Nivel de su aldea, con la misma idea que el de Salmar: gente y edificios.
static func tier_of(built: Dictionary, pop: int) -> int:
	var n := total_built(built)
	if n >= 14 and pop >= 26: return 2
	if n >= 7 and pop >= 14: return 1
	return 0

## Lo que se sabe de su aldea, para el panel de regiones.
static func summary(e: Dictionary) -> String:
	var built: Dictionary = e.get("built", {})
	var t := tier_of(built, int(e.get("pop", 0)))
	var lvl: String = ["campamento", "aldea", "villa"][clampi(t, 0, 2)]
	var extra := ""
	var sold := soldiers_in(e.get("companies", []))
	if sold > 0: extra = ", %d en armas" % sold
	elif int(built.get("barracks", 0)) > 0: extra = ", con cuartel"
	var owned := int(e.get("owned", 1))
	if owned > 1: extra += ", %d regiones" % owned
	return "Su %s: %d habitantes, %d edificios%s." % [lvl, int(e.get("pop", 0)), total_built(built), extra]

static func soldiers_in(companies: Array) -> int:
	var n := 0
	for c in companies: n += int(c.size)
	return n

## Cuántos pueden estar en armas: 12 por cuartel y no más de un tercio largo de su gente.
static func soldier_cap(built: Dictionary, pop: int) -> int:
	return mini(12 * int(built.get("barracks", 0)), int(floor(pop * SOLDIER_SHARE)))

## Qué recluta hoy: primero completa una compañía con bajas; si no, la siguiente del
## orden (espadachines solo con herrería). Devuelve "" o la clase, sin tocar nada.
static func next_recruit(built: Dictionary, pop: int, companies: Array) -> String:
	var cap := soldier_cap(built, pop)
	var have := soldiers_in(companies)
	if have >= cap: return ""
	for c in companies:
		if int(c.size) < int(KINDS[c.kind].size): return "refuerzo"
	var seen := {}
	for k in RECRUIT_ORDER:
		seen[k] = int(seen.get(k, 0)) + 1
		var formed := companies.filter(func(c): return c.kind == k).size()
		if formed >= int(seen[k]): continue
		if k == "espadachines" and int(built.get("blacksmith", 0)) <= 0: continue
		if have + int(KINDS[k].size) > cap: return ""
		return k
	return ""

## Recluta (o refuerza) si alcanza la riqueza. Devuelve lo que hizo, o "".
static func recruit(e: Dictionary) -> String:
	if not e.has("companies"): e.companies = []
	var what := next_recruit(e.built, int(e.pop), e.companies)
	if what == "": return ""
	if what == "refuerzo":
		if float(e.wealth) < SOLDIER_COST: return ""
		for c in e.companies:
			if int(c.size) < int(KINDS[c.kind].size):
				c.size = int(c.size) + 1
				e.wealth = float(e.wealth) - SOLDIER_COST
				return "refuerzo"
		return ""
	var size: int = int(KINDS[what].size)
	if float(e.wealth) < SOLDIER_COST * size: return ""
	e.wealth = float(e.wealth) - SOLDIER_COST * size
	e.companies.append({"kind": what, "size": size})
	return what

## Cuántos edificios entran con tantas regiones.
static func max_buildings(owned: int) -> int:
	return MAX_BUILDINGS + REGION_BUILDINGS * maxi(owned - 1, 0)

static func influence_per_day(tier: int, owned: int) -> float:
	return IslandRegions.daily_influence(tier, 0, owned) * EXPANSION

## Cuántas regiones puede sostener: hace falta gente para poblar cada una (1, más 1
## por cada 12 personas por encima de 10). Sin este freno, en una semilla se quedó
## con toda la isla antes del día 56 y Salmar no alcanzaba a reclamar la primera.
static func region_allowance(pop: int) -> int:
	return 1 + maxi(0, int((pop - 10) / 12))

## Qué región reclama: una libre que toque alguna suya (y que no haya descartado por
## no tener tierra pareja); la más cercana a su fogón, para crecer pegados.
static func pick_claim(regions: Array, adj: Dictionary, seat2: Vector2, skip: Array = []) -> int:
	var best := -1
	var best_d := INF
	for r in regions:
		var id := int(r.id)
		if String(r.owner) != "libre" or id in skip: continue
		var touches := false
		for n in adj.get(id, []):
			if int(n) >= 0 and int(n) < regions.size() and String(regions[int(n)].owner) == "rival":
				touches = true; break
		if not touches: continue
		var d: float = Vector2(r.seed).distance_to(seat2)
		if d < best_d:
			best = id; best_d = d
	return best

## Un día de su economía. Devuelve el tipo que construyó hoy, o "".
static func day(e: Dictionary) -> String:
	e.day = int(e.day) + 1
	var built: Dictionary = e.built
	var pop := int(e.pop)
	e.wealth = float(e.wealth) + daily_income(built, pop)
	if pop < pop_cap(built) and food_ok(built, pop) and int(e.day) % 2 == 0:
		e.pop = pop + 1
	if not e.has("blocked"): e.blocked = {}
	unblock(e)
	# Influencia del día y bono por subir de nivel.
	var owned := int(e.get("owned", 1))
	var tier := tier_of(built, int(e.pop))
	e.influence = float(e.get("influence", START_INFLUENCE)) + influence_per_day(tier, owned)
	if tier > int(e.get("tier_seen", 0)):
		e.influence = float(e.influence) + TIER_BONUS * (tier - int(e.get("tier_seen", 0)))
		e.tier_seen = tier
	var t := next_build(built, int(e.pop), e.blocked, max_buildings(owned))
	if t != "" and float(e.wealth) >= float(COST.get(t, 30)):
		e.wealth = float(e.wealth) - float(COST.get(t, 30))
		built[t] = int(built.get(t, 0)) + 1
		return t
	return ""

## Lugares para edificar alrededor del asiento: anillos cada 9 m (de 13 a 85 m), con
## un lugar cada ~10 m de arco y cada anillo corrido medio paso (las casas no quedan
## en fila). Con cinco anillos ralos, en tierra ondulada se quedaba sin lugar.
static func ring_slots(center: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for ri in RING_COUNT:
		var r: float = RING_FIRST + RING_STEP * ri
		var n: int = maxi(6, int(TAU * r / RING_GAP))
		for i in n:
			var a := TAU * (float(i) + 0.5 * ri) / float(n)
			out.append(center + Vector2(cos(a), sin(a)) * r)
	return out

## Cuántos lugares parejos de su región hay alrededor de un asiento (para elegir una
## región donde de verdad entre una aldea: una franja de costa dejaba 4 edificios).
func capacity(center: Vector2, only_region: int) -> int:
	var n := 0
	for p in ring_slots(center):
		if _site_ok(p, 3.5, SLOT_DROP, SLOT_ABOVE_SEA, only_region): n += 1
	return n

# ── Escena: asiento, edificios, estandarte ──────────────────────────────────

func _world():
	return get_node_or_null("/root/Main/WorldGenerator")

## Tierra pareja, fuera del agua, por encima de la playa y dentro de su región.
## `only_region` >= 0: dentro de esa región (al fundar o al plantar un puesto); si no,
## en cualquier región suya.
func _site_ok(p: Vector2, reach: float, max_drop: float, min_above_sea: float = SLOT_ABOVE_SEA, only_region: int = -1) -> bool:
	var w = _world()
	var reg := IslandRegions.current
	if w == null or reg == null: return false
	var rid := reg.region_at(Vector3(p.x, 0, p.y))
	if only_region >= 0:
		if rid != only_region: return false
	elif rid < 0 or rid >= reg.regions.size() or String(reg.regions[rid].owner) != "rival":
		return false
	var lo := INF
	var hi := -INF
	for o in [Vector2.ZERO, Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
		var q: Vector2 = p + o
		if w.is_water_at(q.x, q.y): return false
		var h: float = w.get_height(q.x, q.y)
		if h < float(w.sea_level) + min_above_sea: return false
		lo = minf(lo, h); hi = maxf(hi, h)
	return hi - lo <= max_drop

## Se llama al final de Main._ready (con el pasto ya puesto): funda la aldea si todavía
## no existe y hay lugar, y despeja árboles y matas debajo de cada edificio.
func ensure_founded() -> void:
	if not active:
		var why := found()
		if why != "": print("[Rival] no se fundó: ", why)
	_clear_ground_all()

## Orden de las regiones candidatas [distancia, id, vecina de Salmar]: primero las que
## no tocan a Salmar, y entre ellas la más lejana.
static func seat_order(a: Array, b: Array) -> bool:
	if bool(a[2]) != bool(b[2]): return not bool(a[2])
	return float(a[0]) > float(b[0])

## Funda la aldea en una región libre a más de MIN_DIST del campamento de Salmar,
## con tierra pareja: mejor si no toca a Salmar; si todas tocan, la más lejana. Devuelve "" o por qué no se pudo.
func found() -> String:
	var w = _world()
	var reg := IslandRegions.current
	if w == null or reg == null: return "sin mundo o sin regiones"
	if reg.regions.size() < 4: return "pocas regiones (%d)" % reg.regions.size()
	# En la isla de antes (partidas guardadas a escala 1) no entra otra aldea.
	var scale: float = float(w.get("home_island_scale")) if "home_island_scale" in w else 1.0
	if scale < 1.5: return "isla chica (escala %.1f)" % scale
	# La región 0 es la del campamento (su semilla es el campamento: IslandRegions.build).
	var own := 0
	var camp2 := Vector2(reg.regions[own].seed)
	var cands: Array = []
	for r in reg.regions:
		var id := int(r.id)
		if String(r.owner) != "libre": continue
		var d: float = Vector2(r.seed).distance_to(camp2)
		if d >= MIN_DIST: cands.append([d, id, id in reg.neighbors(own)])
	if cands.is_empty(): return "ninguna región libre a %d m del campamento" % int(MIN_DIST)
	cands.sort_custom(seat_order)
	# Primero la mejor tierra en cualquier candidata; si ninguna la tiene, se afloja.
	# Y donde entre una aldea: la primera candidata con MIN_CAPACITY lugares parejos; si
	# ninguna llega, la de más lugares.
	var s := Vector2.INF
	var best_cap := -1
	var best_id := -1
	var best_s := Vector2.INF
	for lvl in SEAT_LEVELS:
		for c in cands:
			var rid := int(c[1])
			var at := _find_seat(Vector2(reg.regions[rid].seed), lvl, rid)
			if at == Vector2.INF: continue
			var cap := capacity(at, rid)
			if cap > best_cap:
				best_cap = cap; best_id = rid; best_s = at
			if cap >= MIN_CAPACITY: break
		if best_cap >= MIN_CAPACITY: break
	region_id = best_id
	s = best_s
	if s == Vector2.INF:
		region_id = -1
		return "sin tierra pareja en %d regiones candidatas" % cands.size()
	print("[Rival] se asienta en la región %d con %d lugares parejos" % [region_id, best_cap])
	seat = Vector3(s.x, w.get_height(s.x, s.y), s.y)
	reg.regions[region_id].owner = "rival"
	reg.owners_changed.emit()
	active = true
	eco = new_eco()
	buildings.clear()
	for t in ["camp", "hut"]:
		_place(t)
	sync_units()
	Chronicle.write("guerra", "%s plantó su campamento en %s." % [FACTION, String(reg.regions[region_id].name)])
	return ""

## El lugar más parejo cerca de la semilla de la región (hasta 90 m), lejos del agua
## y por encima de la playa: arena no, que ahí no se planta una aldea.
func _find_seat(seed2: Vector2, lvl: Array, only_region: int = -1) -> Vector2:
	for r in [0.0, 10.0, 20.0, 30.0, 40.0, 50.0, 60.0, 75.0, 90.0]:
		var steps := 1 if r == 0.0 else 12
		for i in steps:
			var a := TAU * float(i) / float(steps)
			var p: Vector2 = seed2 + Vector2(cos(a), sin(a)) * float(r)
			if _site_ok(p, float(lvl[0]), float(lvl[1]), float(lvl[2]), only_region) and not _near_water(p, float(lvl[3])): return p
	return Vector2.INF

func _near_water(p: Vector2, dist: float) -> bool:
	var w = _world()
	for i in 8:
		var a := TAU * float(i) / 8.0
		var q := p + Vector2(cos(a), sin(a)) * dist
		if w.is_water_at(q.x, q.y): return true
	return false

## Un lugar libre para este tipo: los de afuera prueban primero el anillo exterior.
func _free_slot(btype: String) -> Vector3:
	var w = _world()
	if btype == "camp": return seat
	# Alrededor del fogón y, en sus otras regiones, alrededor de cada puesto (los dos
	# primeros anillos). Lo de afuera (campos, leñadores, torres) prueba primero los
	# puestos: así la aldea crece en sus tierras nuevas.
	var slots: Array = Array(ring_slots(Vector2(seat.x, seat.z)))
	var post_slots: Array = []
	for o in outposts:
		for q in ring_slots(Vector2(o.x, o.z)):
			if q.distance_to(Vector2(o.x, o.z)) <= POST_REACH: post_slots.append(q)
	var order: Array = slots + post_slots
	if btype in OUTER:
		var rev: Array = slots.duplicate()
		rev.reverse()             # del anillo de afuera hacia adentro
		order = post_slots + rev
	for p in order:
		var taken := false
		for b in buildings:
			# Cada uno con su huella: un depósito y una casa piden más lugar que dos chozas.
			if Vector2(b.pos.x, b.pos.z).distance_to(p) < clear_radius(String(b.type)) + clear_radius(btype) + 1.5:
				taken = true; break
		if taken: continue
		if _site_ok(p, 3.5, SLOT_DROP if btype != "farm" else SLOT_DROP + 0.6):
			return Vector3(p.x, w.get_height(p.x, p.y), p.y)
	return Vector3.INF

func _place(btype: String) -> bool:
	var p := _free_slot(btype)
	if p == Vector3.INF: return false
	buildings.append({"type": btype, "pos": p})
	_draw(btype, p)
	return true

func _draw(btype: String, p: Vector3) -> void:
	var data: Dictionary = BuildingData3D.get_building(btype)
	var v := BuildingVisuals.create_building_visual(btype, p, data)
	v.name = "Rival_%s_%d" % [btype, _visuals.size()]
	# Mirando al centro de su aldea.
	var to := Vector2(seat.x - p.x, seat.z - p.z)
	if to.length() > 0.5: v.rotation.y = atan2(to.x, to.y)
	add_child(v)
	_visuals.append(v)
	var tm = get_node_or_null("/root/Main/TreeManager")
	if tm and tm.has_method("clear_area"):
		tm.clear_area(p, float(clear_radius(btype)))
	if btype == "camp": _draw_banner()

static func clear_radius(btype: String) -> float:
	return {"camp": 6.0, "hut": 3.0, "house": 4.0, "storehouse": 5.0, "granary": 4.5, "farm": 5.0,
		"barracks": 5.0, "watchtower": 3.0, "lumberjack": 3.5, "well": 2.5, "blacksmith": 4.0}.get(btype, 3.5)

func _clear_ground_all() -> void:
	var gd = get_node_or_null("/root/Main/WorldGenerator/GroundDetail")
	var tm = get_node_or_null("/root/Main/TreeManager")
	for b in buildings:
		var r: float = clear_radius(String(b.type))
		if tm and tm.has_method("clear_area"): tm.clear_area(b.pos, r)
		if gd and gd.has_method("clear_area"): gd.clear_area(b.pos, r + 1.0)
	_clear_muster()

func _draw_banner() -> void:
	if _banner and is_instance_valid(_banner): _banner.queue_free()
	_banner = Node3D.new()
	_banner.name = "EstandarteRival"
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.07; cyl.bottom_radius = 0.09; cyl.height = 5.0
	pole.mesh = cyl; pole.position.y = 2.5
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.22, 0.15, 0.08)
	pole.material_override = pm
	_banner.add_child(pole)
	var cloth := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(1.4, 1.9)
	cloth.mesh = q; cloth.position = Vector3(0.74, 3.9, 0)
	var cm := StandardMaterial3D.new(); cm.albedo_color = COLOR; cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = cm
	_banner.add_child(cloth)
	add_child(_banner)
	_banner.global_position = seat + Vector3(3.5, 0, 3.5)

# ── Su gente en el mundo ────────────────────────────────────────────────────

## Hacia dónde mira su ejército: hacia el campamento de Salmar.
func _front() -> Vector2:
	var reg := IslandRegions.current
	if reg == null or reg.regions.is_empty(): return Vector2(0, 1)
	var to := Vector2(reg.regions[0].seed) - Vector2(seat.x, seat.z)
	return to.normalized() if to.length() > 1.0 else Vector2(0, 1)

## La explanada donde forman: afuera del último anillo de casas, del lado de Salmar,
## en tierra firme y sin edificios a menos de 8 m. Se recalcula si una obra nueva
## cae encima.
var _muster_pos := Vector3.INF

func muster() -> Vector3:
	if _muster_pos != Vector3.INF and _clear_of_buildings(Vector2(_muster_pos.x, _muster_pos.z), 9.0):
		return _muster_pos
	var w = _world()
	var f := _front()
	var reach := 20.0
	for b in buildings:
		reach = maxf(reach, Vector2(b.pos.x - seat.x, b.pos.z - seat.z).length())
	for extra in [12.0, 18.0, 8.0, 26.0]:
		for ang in [0.0, 0.45, -0.45, 0.9, -0.9]:
			var p: Vector2 = Vector2(seat.x, seat.z) + f.rotated(ang) * (reach + float(extra))
			if w and not w.is_water_at(p.x, p.y) and _clear_of_buildings(p, 9.0):
				_muster_pos = Vector3(p.x, w.get_height(p.x, p.y), p.y)
				_clear_muster()
				return _muster_pos
	var q: Vector2 = Vector2(seat.x, seat.z) + f * (reach + 12.0)
	_muster_pos = Vector3(q.x, w.get_height(q.x, q.y) if w else seat.y, q.y)
	_clear_muster()
	return _muster_pos

## Un campo de armas: sin árboles ni matas (si no, la formación quedaba en el bosque).
const MUSTER_CLEAR := 20.0

func _clear_muster() -> void:
	if _muster_pos == Vector3.INF: return
	var tm = get_node_or_null("/root/Main/TreeManager")
	var gd = get_node_or_null("/root/Main/WorldGenerator/GroundDetail")
	if tm and tm.has_method("clear_area"): tm.clear_area(_muster_pos, MUSTER_CLEAR)
	if gd and gd.has_method("clear_area"): gd.clear_area(_muster_pos, MUSTER_CLEAR + 1.0)

func _clear_of_buildings(p: Vector2, r: float) -> bool:
	for b in buildings:
		if Vector2(b.pos.x, b.pos.z).distance_to(p) < r + clear_radius(String(b.type)): return false
	return true

## Dónde forma la compañía `i`: en la explanada, una al lado de la otra.
func company_banner(i: int) -> Vector3:
	var m := muster()
	var f := _front()
	var side := Vector2(-f.y, f.x)
	var n: int = maxi((eco.get("companies", []) as Array).size(), 1)
	var p: Vector2 = Vector2(m.x, m.z) + side * (float(i) - float(n - 1) / 2.0) * 9.0
	var w = _world()
	return Vector3(p.x, w.get_height(p.x, p.y) if w else m.y, p.y)

var _flags: Array = []

## Un estandarte granate por compañía, donde forma (como los de Salmar).
func _company_flag(i: int, at: Vector3) -> void:
	while _flags.size() <= i:
		var node := Node3D.new()
		node.name = "EstandarteCompaniaRival%d" % _flags.size()
		var pole := MeshInstance3D.new()
		var cyl := CylinderMesh.new(); cyl.top_radius = 0.05; cyl.bottom_radius = 0.06; cyl.height = 3.2
		pole.mesh = cyl; pole.position.y = 1.6
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.22, 0.15, 0.08)
		pole.material_override = pm
		node.add_child(pole)
		var cloth := MeshInstance3D.new()
		var q := QuadMesh.new(); q.size = Vector2(0.9, 1.2)
		cloth.mesh = q; cloth.position = Vector3(0.48, 2.5, 0)
		var cm := StandardMaterial3D.new(); cm.albedo_color = COLOR; cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.material_override = cm
		node.add_child(cloth)
		add_child(node)
		_flags.append(node)
	# Detrás de la primera fila, para no taparla.
	var f := _front()
	(_flags[i] as Node3D).global_position = at - Vector3(f.x, 0, f.y) * 2.5

## Que se vea lo que dicen los números: aldeanos caminando (hasta VISIBLE_VILLAGERS)
## y cada soldado en su lugar de la formación.
func sync_units() -> void:
	if not active: return
	_units = _units.filter(func(u): return is_instance_valid(u) and u.is_alive)
	var companies: Array = eco.get("companies", [])
	var want_v := clampi(int(eco.pop) - soldiers_in(companies), 0, VISIBLE_VILLAGERS)
	var have_v := _units.filter(func(u): return u.role == "aldeano")
	for i in range(have_v.size(), want_v):
		_spawn("aldeano", "", -1, seat + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))
	for i in range(want_v, have_v.size()):
		have_v[i].queue_free()
		_units.erase(have_v[i])
	var f := _front()
	for ci in companies.size():
		var c: Dictionary = companies[ci]
		var members := _units.filter(func(u): return u.role == "soldado" and int(u.get_meta("company", -1)) == ci)
		var banner := company_banner(ci)
		if int(c.size) > 0: _company_flag(ci, banner)
		var slots := Army.formation_slots(int(c.size), String(c.kind), "cerrada")
		for i in range(members.size(), int(c.size)):
			# Aparece en su lugar: al cargar la partida o al formarse, la compañía ya está en la explanada.
			var post := Army.slot_world(banner, f, slots[i])
			var u := _spawn("soldado", String(c.kind), ci, post)
			u.post = post
		# Reacomodar a todos en sus lugares (al formarse una compañía nueva al lado).
		var all := _units.filter(func(u): return u.role == "soldado" and int(u.get_meta("company", -1)) == ci)
		for i in all.size():
			all[i].post = Army.slot_world(banner, f, slots[mini(i, slots.size() - 1)])
			all[i].facing = f

func _spawn(role: String, kind: String, company: int, at: Vector3) -> RivalUnit:
	var u := RivalUnit.new()
	u.role = role
	u.kind = kind
	u.lord = self
	var female := role == "aldeano" and randf() < 0.45
	u.gender = "female" if female else "male"
	var pool: Array = NAMES_F if female else NAMES_M
	u.unit_name = "%s %d" % [pool[randi() % pool.size()], _units.size() + 1]
	u.post = seat
	if role == "soldado":
		var k: Dictionary = KINDS.get(kind, KINDS.lanceros)
		u.weapon = String(k.weapon)
		u.armor = String(k.armor)
		u.max_health = 70.0
		u.health = 70.0
		u.facing = _front()
		u.set_meta("company", company)
	u.position = at
	add_child(u)
	u.set_war(at_war)
	_units.append(u)
	return u

## Cayó uno de los suyos: un soldado deja su compañía un lugar más corta.
func on_unit_died(u: Node) -> void:
	_units.erase(u)
	if u.role == "soldado":
		var ci := int(u.get_meta("company", -1))
		var companies: Array = eco.get("companies", [])
		if ci >= 0 and ci < companies.size():
			companies[ci].size = maxi(int(companies[ci].size) - 1, 0)
		eco.pop = maxi(int(eco.pop) - 1, 0)

func set_war(on: bool) -> void:
	at_war = on
	for u in _units:
		if is_instance_valid(u): u.set_war(on)

func soldiers() -> Array:
	return _units.filter(func(u): return is_instance_valid(u) and u.is_alive and u.role == "soldado")

# ── Día a día ───────────────────────────────────────────────────────────────

func _on_day(_d: int) -> void:
	if not active: return
	var t := day(eco)
	if t != "":
		if _place(t):
			grew.emit(t)
			if t in HOUSING: eco.cramped = false
		else:
			# Sin lugar para techo: puede reclamar una región más para seguir creciendo.
			if t in HOUSING: eco.cramped = true
			# Sin lugar parejo para ese tipo: se devuelve la riqueza, no cuenta y se
			# saltea unos días (el resto del orden sigue).
			eco.built[t] = int(eco.built[t]) - 1
			eco.wealth = float(eco.wealth) + float(COST.get(t, 30))
			eco.blocked[t] = int(eco.day) + BLOCK_DAYS
	_try_claim()
	var r := recruit(eco)
	if r != "" and r != "refuerzo":
		Chronicle.write("guerra", "%s formaron una compañía de %s." % [FACTION, r])
	sync_units()
	if not announced and int(eco.day) >= ANNOUNCE_DAY:
		announced = true
		var reg := IslandRegions.current
		var where: String = String(reg.regions[region_id].name) if reg and region_id >= 0 and region_id < reg.regions.size() else "la otra punta de la isla"
		if _gm:
			_gm.game_notification.emit("Humo en %s: el segundo barco del Éxodo también llegó. %s arman su aldea (M para ver las regiones)." % [where, FACTION], "warning")
		Chronicle.write("guerra", "Se vio el humo de %s en %s." % [FACTION, where])

## Con influencia suficiente, reclama la región libre vecina más cercana y planta un
## puesto: una torre con su estandarte, en la tierra más pareja de la región.
func _try_claim() -> void:
	var reg := IslandRegions.current
	if reg == null or float(eco.get("influence", 0.0)) < float(IslandRegions.CLAIM_COST): return
	var extra := 1 if bool(eco.get("cramped", false)) else 0
	if int(eco.get("owned", 1)) >= region_allowance(int(eco.pop)) + extra: return
	if not eco.has("skip"): eco.skip = []
	var id := pick_claim(reg.regions, reg._adj, Vector2(seat.x, seat.z), eco.skip)
	if id < 0: return
	var spot := Vector2.INF
	for lvl in SEAT_LEVELS:
		spot = _find_seat(Vector2(reg.regions[id].seed), lvl, id)
		if spot != Vector2.INF: break
	if spot == Vector2.INF:
		eco.skip.append(id)      # sin tierra pareja: no vuelve a intentarlo cada día
		return
	eco.influence = float(eco.influence) - float(IslandRegions.CLAIM_COST)
	eco.owned = int(eco.get("owned", 1)) + 1
	reg.regions[id].owner = "rival"
	reg.owners_changed.emit()
	var w = _world()
	var p := Vector3(spot.x, w.get_height(spot.x, spot.y), spot.y)
	outposts.append(p)
	buildings.append({"type": "watchtower", "pos": p})
	eco.built["watchtower"] = int(eco.built.get("watchtower", 0)) + 1
	_draw("watchtower", p)
	_post_flag(p)
	var rname := String(reg.regions[id].name)
	var touches := reg.adjacent_to_player(id)
	if _gm:
		_gm.game_notification.emit("%s reclamaron %s%s." % [FACTION, rname, ": ya tocan las tierras de Salmar" if touches else ""], "warning")
	Chronicle.write("guerra", "%s reclamaron %s." % [FACTION, rname])

func _post_flag(p: Vector3) -> void:
	var node := Node3D.new()
	node.name = "EstandartePuesto%d" % _post_flags.size()
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.06; cyl.bottom_radius = 0.07; cyl.height = 4.2
	pole.mesh = cyl; pole.position.y = 2.1
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color(0.22, 0.15, 0.08)
	pole.material_override = pm
	node.add_child(pole)
	var cloth := MeshInstance3D.new()
	var q := QuadMesh.new(); q.size = Vector2(1.1, 1.5)
	cloth.mesh = q; cloth.position = Vector3(0.58, 3.3, 0)
	var cm := StandardMaterial3D.new(); cm.albedo_color = COLOR; cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = cm
	node.add_child(cloth)
	add_child(node)
	node.global_position = p + Vector3(3.0, 0, 2.5)
	var w = _world()
	if w: node.global_position.y = w.get_height(node.global_position.x, node.global_position.z)
	_post_flags.append(node)

func tier() -> int:
	return tier_of(eco.get("built", {}), int(eco.get("pop", 0))) if active else 0

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	var bl: Array = []
	for b in buildings: bl.append({"type": b.type, "pos": [b.pos.x, b.pos.y, b.pos.z]})
	return {"active": active, "region": region_id, "seat": [seat.x, seat.y, seat.z], "eco": eco,
		"buildings": bl, "announced": announced, "at_war": at_war,
		"outposts": outposts.map(func(o): return [o.x, o.y, o.z])}

func deserialize(d: Dictionary) -> void:
	for v in _visuals:
		if is_instance_valid(v): v.queue_free()
	_visuals.clear()
	for u in _units:
		if is_instance_valid(u): u.queue_free()
	_units.clear()
	for fl in _flags + _post_flags:
		if is_instance_valid(fl): fl.queue_free()
	_flags.clear()
	_post_flags.clear()
	outposts.clear()
	_muster_pos = Vector3.INF
	buildings.clear()
	active = bool(d.get("active", false))
	if not active: return
	region_id = int(d.get("region", -1))
	var s: Array = d.get("seat", [0, 0, 0])
	seat = Vector3(float(s[0]), float(s[1]), float(s[2]))
	eco = (d.get("eco", new_eco()) as Dictionary).duplicate(true)
	eco.day = int(eco.get("day", 0)); eco.pop = int(eco.get("pop", START_POP))
	var built := {}
	for k in (eco.get("built", {}) as Dictionary): built[k] = int(eco.built[k])
	eco.built = built
	var bl := {}
	for k in (eco.get("blocked", {}) as Dictionary): bl[k] = int(eco.blocked[k])
	eco.blocked = bl
	var comps: Array = []
	for c in eco.get("companies", []): comps.append({"kind": String(c.kind), "size": int(c.size)})
	eco.companies = comps
	at_war = bool(d.get("at_war", false))
	announced = bool(d.get("announced", false))
	eco.influence = float(eco.get("influence", START_INFLUENCE))
	eco.tier_seen = int(eco.get("tier_seen", 0))
	eco.owned = int(eco.get("owned", 1))
	eco.skip = (eco.get("skip", []) as Array).map(func(x): return int(x))
	eco.cramped = bool(eco.get("cramped", false))
	for o in d.get("outposts", []):
		outposts.append(Vector3(float(o[0]), float(o[1]), float(o[2])))
	for e in d.get("buildings", []):
		var p: Array = e.get("pos", [0, 0, 0])
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		buildings.append({"type": String(e.type), "pos": pos})
		_draw(String(e.type), pos)
	for o in outposts: _post_flag(o)
	var reg := IslandRegions.current
	if reg and region_id >= 0 and region_id < reg.regions.size():
		reg.regions[region_id].owner = "rival"
		reg.owners_changed.emit()
	sync_units()
