class_name FamiliesRun
extends Node
## Las parejas y los hijos, en el juego (paso 11.5·3; las reglas puras en Families): cada mañana a las
## 8, si dos adultos sin pareja tienen una casa con lugar para los dos, se juntan y viven ahí (a lo
## sumo una pareja por día); y cada pareja que vive junta, con una cama libre, comida y ánimo, puede
## tener un hijo. Lo que cambia queda en las personas (pareja, familia, padres, casa), que se guardan:
## acá no hay nada más que guardar. La tirada sale de la semilla de la isla y del día.

const CHECK_HOUR: int = 8

var people: People = null
var people_sim: PeopleSim = null
var sites: Sites = null
var stocks: Stocks = null
var terrain: TerrainData = null

signal couple(woman: int, man: int, home: int)
signal born(baby: int)

func setup(p_people: People, p_sim: PeopleSim, p_sites: Sites, p_stocks: Stocks, t: TerrainData) -> void:
	people = p_people
	people_sim = p_sim
	sites = p_sites
	stocks = p_stocks
	terrain = t
	Clock.hour_changed.connect(_on_hour)

static func day_rng(world_seed: int, day: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, "familias"])
	return rng

func _on_hour(h: int) -> void:
	if h != CHECK_HOUR: return
	var rng := day_rng(Game.seed, Clock.day)
	var day := float(Clock.day) + Clock.hour / 24.0
	morning(day, rng)

## La revisión de la mañana (separada de la hora para las pruebas y las sondas).
func morning(day: float, rng: RandomNumberGenerator) -> void:
	_births(day, rng)   # primero los hijos: la pareja de hoy todavía no tiene casa armada
	_pair(day)

## Cuántos viven en cada casa terminada (casa → personas).
func residents() -> Dictionary:
	var out := {}
	for p in people.all():
		if p.home >= 0: out[p.home] = int(out.get(p.home, 0)) + 1
	return out

## Los que esperan casa en la carpa, por familia (7-dic): cuántos son los de cada familia (los de una familia esperan
## una casa donde entren juntos; Homes.plan) y un 1 por cada uno que está solo.
func waiting_groups() -> Array:
	var by_family := {}
	var out: Array = []
	for p in people.all():
		if not Homes.home_of(p, sites).is_empty(): continue
		if p.family >= 0: by_family[p.family] = int(by_family.get(p.family, 0)) + 1
		else: out.append(1)
	return out + by_family.values()

## Las camas libres de cada casa terminada (para room_for_waiting y waiting_text, 7-dic).
func free_by_house() -> Array:
	var res := residents()
	var out: Array = []
	for s in sites.sites:
		if Sites.is_home(s) and not Sites.demolishing(s): out.append(Sites.beds_of(s) - int(res.get(int(s.id), 0)))
	return out

## El aviso de quienes duermen al raso sin casa disponible (fase 8 de Gemini): a diferencia de free_by_house(),
## excluye las casas que ya pertenecen a una familia (ni solteros ni otra familia pueden mudarse ahí en Homes.plan).
func waiting_notice() -> String:
	var has_home := false
	for s in sites.sites:
		if Sites.is_home(s) and not Sites.demolishing(s):
			has_home = true
			break
	if not has_home: return ""
	var res := residents()
	var in_fam := Homes.family_members(people.all())
	var fam_houses := {}
	for p in people.all():
		if in_fam.has(p.id) and p.home >= 0: fam_houses[p.home] = true
	var open_free: Array = []
	for s in sites.sites:
		if not Sites.is_home(s) or Sites.demolishing(s) or fam_houses.has(int(s.id)): continue
		open_free.append(Sites.beds_of(s) - int(res.get(int(s.id), 0)))
	return Families.waiting_text(open_free, waiting_groups())

## Las camas libres de una casa.
func free_beds(h: Dictionary, res: Dictionary = {}) -> int:
	if not Sites.is_home(h) or Sites.demolishing(h): return 0
	if res.is_empty(): res = residents()
	return Sites.beds_of(h) - int(res.get(int(h.id), 0))

## Una casa donde caben los dos y queda por lo menos una cama libre para un hijo (-1 si ninguna;
## como Banished: se juntan cuando hay una casa para ellos). Primero la de uno de ellos, si alcanza;
## si no, la más cerca de la de ella (o del campamento). Sin la cama de más, la pareja se quedaba en
## su casa llena y no tenía hijos nunca (la sonda: Leonor y Ciriaco, con otros dos en su choza).
func home_for(a: Person, b: Person, res: Dictionary = {}) -> int:
	if res.is_empty(): res = residents()
	var in_fam := Homes.family_members(people.all())
	var fam_houses := {}   # casas que ya son de otra familia (una casa, una familia: fase 8 de Gemini)
	for p in people.all():
		if p.id != a.id and p.id != b.id and in_fam.has(p.id) and p.home >= 0: fam_houses[p.home] = true
	var best := -1
	var best_d := INF
	var from: Vector3 = Sites.door_of(sites.get_site(a.home)) if a.home >= 0 and Sites.is_home(sites.get_site(a.home)) else people_sim.camp
	for h in sites.sites:
		if not Sites.is_home(h) or Sites.demolishing(h) or fam_houses.has(int(h.id)): continue
		var need := 2 - (1 if a.home == int(h.id) else 0) - (1 if b.home == int(h.id) else 0)
		if free_beds(h, res) < need + 1: continue
		var d := Vector2(h.pos.x - from.x, h.pos.z - from.z).length() - (1000.0 if need < 2 else 0.0)   # la de uno de ellos, primero
		if d < best_d:
			best_d = d
			best = int(h.id)
	return best

func _pair(day: float) -> void:
	# Los que ya tienen hijos en la isla no se vuelven a juntar (por ahora: sus hijos son de la otra
	# familia y quedarían aparte). Y solo los que pueden mudarse ahora (el que duerme adentro de su casa
	# no cambia de casa sin salir: la regla de Homes; el revisor).
	var adults: Array = people.all().filter(func(p): return not has_kids(p) and people_sim._movable(p))
	var res := residents()   # una vez por mañana: pick_couple prueba muchos pares (el revisor)
	var any_room := false
	for h in sites.sites:
		if free_beds(h, res) >= 1: any_room = true
	if not any_room: return
	var c := Families.pick_couple(adults, day, func(a, b): return home_for(a, b, res))
	if c.is_empty(): return
	var w: Person = c[0]
	var m: Person = c[1]
	var h: int = c[2]
	var fam := next_family()
	w.partner = m.id
	m.partner = w.id
	w.family = fam
	m.family = fam
	w.home = h
	m.home = h
	people_sim.homes_dirty = true
	couple.emit(w.id, m.id, h)
	Events.say(Families.couple_text(w.name.get_slice(" ", 0), m.name.get_slice(" ", 0), Sites.named(sites.get_site(h).tipo)), "info")

func has_kids(p: Person) -> bool:
	for q in people.all():
		if p.id in q.parents: return true
	return false

func next_family() -> int:
	var n := 0
	for p in people.all(): n = maxi(n, p.family + 1)
	return n

func _births(day: float, rng: RandomNumberGenerator) -> void:
	var res := residents()
	var stored := sites.stored_food() if sites else 0
	# Las camas libres de cada casa y los que esperan en la carpa: el que nace no les quita su casa (Families.room_for_waiting, 7-dic)
	var free_by := {}
	for s in sites.sites:
		if Sites.is_home(s): free_by[int(s.id)] = Sites.beds_of(s) - int(res.get(int(s.id), 0))
	var waiting := waiting_groups()
	for w in people.all():
		if w.sex != "f" or w.partner < 0: continue
		var m: Person = people.get_person(w.partner)
		if m == null: continue
		var h := sites.get_site(w.home)
		var kids := 0
		var last := -INF
		for q in people.all():
			if w.id in q.parents:
				if q.home == w.home: kids += 1
				last = maxf(last, q.born)
		var food := stocks.days_left(people.count() + 1, stored) if stocks else 0.0
		var roll := rng.randf()
		var room := true
		if not waiting.is_empty() and free_by.has(w.home):
			var after := free_by.duplicate()
			after[w.home] = int(after[w.home]) - 1
			room = Families.room_for_waiting(after.values(), waiting)
		if not Families.birth_today(w, m, day, w.home >= 0 and w.home == m.home and Sites.is_home(h), free_beds(h, res), kids, last, food, roll, room): continue
		var baby := people.add_baby(w, m, day, rng.randi_range(1, 1 << 30), Sites.door_of(h), terrain)
		res[w.home] = int(res.get(w.home, 0)) + 1
		if free_by.has(w.home): free_by[w.home] = int(free_by[w.home]) - 1
		people_sim.homes_dirty = true
		born.emit(baby.id)
		Events.say(Families.birth_text(baby.name, baby.sex, w.name.get_slice(" ", 0), m.name.get_slice(" ", 0)), "info")
