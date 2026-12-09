class_name ArrivalsRun
extends Node
## Los que llegan por mar, en el juego (paso 11.5·2; las reglas puras y lo que se guarda, en
## Arrivals): cada mañana mira si hay camas libres y comida; si toca, avisa que se ve un bote; al
## día siguiente el bote sale de mar adentro y llega a la playa más cerca del campamento; baja la
## familia y camina hasta la aldea. El bote queda varado en la arena.
##
## Se arma después de cargar la partida (main): los botes varados salen de lo cargado y lo que
## venía en camino llega a su hora. La revisión de las 9 la dispara `hour_changed`, que la carga
## no emite.

const CHECK_HOUR: int = 9     ## a qué hora se mira (el aviso, de día)
const WALK_FROM := 3.0        ## adónde caminan: a tantos metros del centro del campamento…
const SAFE_MARGIN := 14.0     ## el camino de la playa a la aldea pasa a más de esto de los lobos y los jabalíes
const WALK_TO := 6.0          ## … hasta tantos

var arrivals: Arrivals = null
var people: People = null
var people_sim: PeopleSim = null
var sites: Sites = null
var stocks: Stocks = null
var terrain: TerrainData = null

var boats_view: ArrivalBoatView = null
var _landing := {}            ## la playa (se busca hasta encontrarla; se revalida si cambia world_version)
var _landing_done := false
var _landing_ver: int = 0
var _retry_at := -INF         ## sin playa a la hora del bote: cuándo se vuelve a buscar (horas de juego)
const RETRY_H := 0.25         ## cada cuánto se vuelve a buscar la playa (buscarla prueba todas las playas)

func setup(p_arrivals: Arrivals, p_people: People, p_sim: PeopleSim, p_sites: Sites, p_stocks: Stocks, t: TerrainData) -> void:
	arrivals = p_arrivals
	people = p_people
	people_sim = p_sim
	sites = p_sites
	stocks = p_stocks
	terrain = t
	boats_view = ArrivalBoatView.new()
	boats_view.name = "Botes"
	boats_view.sea_y = t.sea_level
	add_child(boats_view)
	boats_view.landed.connect(_on_landed)
	for b in arrivals.boats: boats_view.place(b.pos, b.yaw)   # los que ya estaban en la arena
	Clock.hour_changed.connect(_on_hour)

## Las camas libres donde entra la familia junta (11.5·3: vive en una sola casa): las de la casa sin familia
## con más lugar, descontando los que hoy duermen al raso (fase 8 de Gemini: las camas libres de la casa de otra
## familia ni las de una casa en demolición sirven para alojar un bote nuevo ni solteros sin techo).
func free_beds() -> int:
	var res := {}
	var in_fam := Homes.family_members(people.all())
	var fam_houses := {}
	var homeless := 0
	for p in people.all():
		var hs := sites.get_site(p.home) if p.home >= 0 else {}
		if p.home >= 0 and Sites.is_home(hs) and not Sites.demolishing(hs):
			res[p.home] = int(res.get(p.home, 0)) + 1
			if in_fam.has(p.id): fam_houses[p.home] = true
		else:
			homeless += 1
	var open_free := 0
	var best := 0
	for s in sites.sites:
		if not Sites.is_home(s) or Sites.demolishing(s) or fam_houses.has(int(s.id)): continue
		var f := maxi(Sites.beds_of(s) - int(res.get(int(s.id), 0)), 0)
		open_free += f
		best = maxi(best, f)
	return maxi(0, mini(best, open_free - homeless))

## Para cuántos días alcanza la comida guardada (pilas y despensas) con `extra` personas más.
func food_days(extra: int) -> float:
	return stocks.days_left(people.count() + extra, sites.stored_food())

## La playa: baja, con mar abierto y adonde se llega caminando desde el campamento.
## Revalida cuando `people_sim.world_changed()` avisa que cambió la malla (una empalizada u obra nueva: fase 8 de Gemini).
func landing() -> Dictionary:
	var ver: int = people_sim.world_version if people_sim else 0
	if _landing_done and ver != _landing_ver:
		if _landing.is_empty() or not _reachable(_landing.beach):
			_landing = {}
			_landing_done = false
		else:
			_landing_ver = ver
	if not _landing_done:
		_landing = Arrivals.landing(terrain, people_sim.camp, _reachable)
		_landing_done = not _landing.is_empty()   # vacía se vuelve a buscar (la malla de caminos recién cargada todavía no llega)
		if _landing_done: _landing_ver = ver
	return _landing

func _reachable(beach: Vector3) -> bool:
	var path: PackedVector3Array = people_sim.query.call(people_sim.camp, beach)
	if path.is_empty(): return false
	var last := path[path.size() - 1]
	if Vector2(last.x - beach.x, last.z - beach.z).length() >= 3.0: return false
	# Ni por el territorio de los lobos ni por el revolcadero de un jabalí (con margen: el gruñido llega a 12 m)
	var run: WildlifeRun = people_sim.wildlife_run
	return run == null or not Arrivals.path_crosses(path, func(q: Vector3) -> bool: return run.danger_at(q, SAFE_MARGIN))

## La tirada de un día (sale de la semilla de la isla y del día: guardar y cargar no la repite).
static func day_rng(world_seed: int, day: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, "llegadas"])
	return rng

func _on_hour(h: int) -> void:
	if h == CHECK_HOUR and arrivals.pending.is_empty(): _maybe_announce()

## La revisión de la mañana: si toca, el aviso y lo que viene (con su semilla: la familia sale igual
## aunque se cargue la partida en el medio).
func _maybe_announce() -> void:
	var rng := day_rng(Game.seed, Clock.day)
	var roll := rng.randf()
	var beds := free_beds()
	var size := Arrivals.family_size(beds, rng.randf())
	var season_n := int(floor((Clock.day - 1) / float(GameClock.DAYS_PER_SEASON)))
	var mood := Mood.arrivals_factor(Mood.village(people.all(), float(Clock.day))) if people else 1.0   # el ánimo de la aldea (11.5·6)
	if not Arrivals.should_announce(Clock.day, season_n, arrivals.last_season, beds, food_days(size), roll, mood): return
	if landing().is_empty(): return
	arrivals.pending = {"day": Clock.day + 1, "size": size, "seed": rng.randi_range(1, 1 << 30)}
	arrivals.last_season = season_n
	Events.say(Arrivals.announce_text(size), "info")

## Cuando el bote sale de mar adentro (días de juego, con fracción): llega a la playa a ARRIVE_HOUR.
static func due_day(pending: Dictionary) -> float:
	return float(pending.day) + (Arrivals.ARRIVE_HOUR - Arrivals.SAIL_S / GameClock.SECONDS_PER_DAY_HOUR) / 24.0

## Cuánto navegó ya el bote a esta hora (s de juego, 0 … SAIL_S): al cargar una partida guardada con el bote en el
## agua, sigue de donde iba en vez de volver a zarpar (fase 4 de Gemini, 8-dic).
static func sailed_s(pending: Dictionary, now_day: float) -> float:
	return clampf((now_day - due_day(pending)) * 24.0 * GameClock.SECONDS_PER_DAY_HOUR, 0.0, Arrivals.SAIL_S)

func _process(_delta: float) -> void:
	if arrivals == null or arrivals.pending.is_empty() or boats_view.sailing() or not Clock.running: return
	if people_sim != null and not people_sim.running: return   # el mundo todavía carga: sin la malla no hay playa (fase 4 de Gemini, 8-dic)
	var now := float(Clock.day) + Clock.hour / 24.0
	if now < due_day(arrivals.pending): return
	if not _landing_done and now * 24.0 < _retry_at: return
	var l := landing()
	if l.is_empty():   # sin playa adonde se llegue (un lobo en el camino): la familia espera en el mar y se vuelve a buscar
		_retry_at = now * 24.0 + RETRY_H
		if now > due_day(arrivals.pending) + 1.0: arrivals.pending = {}   # un día entero sin poder bajar: se vuelven (como antes, pero no al primer intento)
		return
	var done := sailed_s(arrivals.pending, now)
	if done >= Arrivals.SAIL_S - 0.01: done = 0.0   # llega tarde (esperó la playa): navega entero
	var to := shore(l)
	var k := done / Arrivals.SAIL_S
	boats_view.sail((l.sea as Vector3).lerp(to, 1.0 - pow(1.0 - k, 2.0)), to, Arrivals.SAIL_S - done)   # de donde iba (el bote frena al llegar)

## Dónde queda el bote: un poco adentro del agua, frente a la arena.
func shore(l: Dictionary) -> Vector3:
	var b: Vector3 = l.beach
	var dir := (Vector3(l.sea.x, 0.0, l.sea.z) - Vector3(b.x, 0.0, b.z)).normalized()
	var p := b + dir * 1.6
	return Vector3(p.x, maxf(terrain.sea_level, terrain.ground_height(p.x, p.z)), p.z)

## Tocó la arena: el bote queda varado, baja la familia y camina hasta la aldea. La caminata va
## marcada ("llegada"): un puesto o una casa que les toquen enseguida no la cortan (PeopleSim).
func _on_landed() -> void:
	var l := landing()
	var v := arrivals.pending
	arrivals.pending = {}
	if l.is_empty() or v.is_empty(): return
	var at := shore(l)
	boats_view.place(at, float(l.yaw))
	arrivals.boats.append({"pos": at, "yaw": float(l.yaw)})
	var fam := people.add_family(int(v.size), int(v.seed), l.beach, terrain, float(Clock.day) + Clock.hour / 24.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(v.seed) + 11
	var names: Array = []
	for p in fam:
		names.append(p.name)
		var a := rng.randf() * TAU
		var walk := Plan.go_to(people_sim.camp + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(WALK_FROM, WALK_TO), "camina hasta la aldea")
		walk["llegada"] = true
		p.plan = [walk]
		p.step = 0
		p.step_t = 0.0
	people_sim.jobs_dirty = true
	people_sim.homes_dirty = true
	Events.say(Arrivals.arrive_text(names), "info")
