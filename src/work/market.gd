class_name Market
extends RefCounted
## El puesto de mercado (paso 10·4, como Farthest Frontier; decidido con el usuario el 4-dic,
## docs/ALDEANOS.md 5.13 y 5.18; referencia docs/referencias/fase10/logistica_3_mercado.jpg).
## El puesto es una despensa grande: guarda comida, leña y agua en su obra, como una casa
## (Sites.store_food/store_firewood/store_water con los topes de Sites.food_cap…), así cuenta en las
## raciones de la barra y la comida se pudre como en una despensa. Su mercader lo llena desde las
## pilas (parte a) y lo reparte a las casas de su radio (parte b).
##
## Puro con los datos (Sites, Stocks y los puntos de agua): lo usan el Decider y las pruebas.

## Dónde atiende el mercader, en coordenadas del puesto (+Z es el frente: el mostrador mira para ahí),
## y hacia dónde mira. Detrás del mostrador (que va adelante, en z 0,25 … 0,85: Sites "solido_c"),
## afuera de lo que se recorta de la malla (con SOLID_PAD), bajo el toldo.
const COUNTER := Vector3(0.0, 0.0, -0.5)
const LOOK := Vector3(0.0, 0.0, 2.5)
## Desde cuánto le falta sale a buscar (si no, iba y volvía por una ración).
const FOOD_TRIP_MIN: int = 3
const FIREWOOD_TRIP_MIN: int = 2
## Lo que deja en cada pila: el puesto no vacía el campamento (hasta el reparto de la parte b, lo que
## guarda no lo saca nadie; y la gente que todavía va sola a buscar tiene que encontrar). El revisor.
const PILE_FLOOR_FOOD: int = 6
const PILE_FLOOR_FIREWOOD: int = 6
## Lo que se pudre rápido no va al puesto (las bayas, el pescado fresco: como el granero, 10c).
const MIN_SHELF_DAYS: float = 10.0

## El reparto (10·4b, como Farthest Frontier): el puesto abastece las casas cuya puerta queda a menos de
## RADIUS m (propuesto, docs/ALDEANOS.md 5.18) y que no tienen otro puesto más cerca. Cuando una de esas
## casas queda con poco (las mismas marcas con que hoy sale uno de la casa a buscar), el mercader le lleva
## desde el puesto; y esa casa no manda a nadie a buscar mientras al puesto le quede.
const RADIUS: float = 30.0

static func is_stall(s: Dictionary) -> bool:
	return not s.is_empty() and String(s.get("estado", "")) == "lista" and bool(Sites.BUILDINGS[s.tipo].get("mercado", false))

static func counter_spot(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * COUNTER

static func look_point(s: Dictionary) -> Vector3:
	return s.pos + Basis(Vector3.UP, float(s.yaw)) * LOOK

## Lo que tiene el puesto (puro): {comida, leña, agua}.
static func have(s: Dictionary) -> Dictionary:
	return {"comida": Sites.pantry_total(s), "leña": int(floor(Sites.firewood_of(s))), "agua": Sites.water_of(s)}

## Lo que entra en el puesto (puro): {comida, leña, agua}.
static func caps(s: Dictionary) -> Dictionary:
	var t := String(s.tipo)
	return {"comida": Sites.food_cap(t), "leña": int(Sites.firewood_cap(t)), "agua": Sites.water_cap(t)}

## Lo que le falta, contando lo que ya viene en camino.
static func wants(s: Dictionary, sites: Sites) -> Dictionary:
	var id := int(s.id)
	var h := have(s)
	var c := caps(s)
	return {"comida": int(c.comida) - int(h.comida) - sites.food_coming(id), "leña": int(c["leña"]) - int(h["leña"]) - sites.firewood_coming(id),
		"agua": int(c.agua) - int(h.agua) - sites.water_coming(id)}

## Qué tan lleno se ve cada cosa (puro; panel 1 de la referencia): 0 nada, 1 casi vacío, 2 a medias, 3 lleno.
static func level(n: int, cap: int) -> int:
	if n <= 0 or cap <= 0: return 0
	var f := float(n) / float(cap)
	return 1 if f < 0.4 else (2 if f < 0.8 else 3)

## El próximo viaje del mercader para llenar el puesto (puro con los datos), o {} si no hay:
## {que: "comida"|"leña"|"agua", tipo, pila (o agua: el punto), n}. Primero lo que más le falta (en
## proporción); si eso queda lejos para la hora (`fits(desde) -> bool`), lo que sigue. La comida, la que
## menos tiene el puesto (food_choices: así las casas reciben variado), de la pila que da más por
## metro caminado (source_pile) que no sea de un granero, dejando PILE_FLOOR_FOOD en ella.
static func fill_job(s: Dictionary, sites: Sites, stocks: Stocks, water: Array, fits: Callable = Callable()) -> Dictionary:
	if not is_stall(s) or stocks == null: return {}
	var w := wants(s, sites)
	var c := caps(s)
	var order := ["comida", "leña", "agua"]
	order.sort_custom(func(a, b): return float(w[a]) / maxf(float(c[a]), 1.0) > float(w[b]) / maxf(float(c[b]), 1.0))
	var granaries := Granary.ids_of(sites)
	for k in order:
		var job := _job_for(String(k), s, w, stocks, water, granaries, fits)
		if not job.is_empty(): return job
	return {}

## El viaje para traer `k` (o {}). Con `fits`, solo uno que vuelva a tiempo: la comida prueba la que
## sigue en la lista (si no, un tipo escaso y lejos frenaba toda la comida a la tarde, con otra al lado:
## el revisor del pulido). Sin `fits` (wait_why), si hay de dónde traer.
static func _job_for(k: String, s: Dictionary, w: Dictionary, stocks: Stocks, water: Array, granaries: Dictionary, fits: Callable = Callable()) -> Dictionary:
	match k:
		"comida":
			if int(w.comida) < FOOD_TRIP_MIN: return {}
			var load := mini(PeopleBalance.MARKET_FOOD_CARRY, int(w.comida))
			for kind in food_choices(s, stocks, granaries):
				var pile := source_pile(stocks, kind, s.pos, PILE_FLOOR_FOOD, granaries, load, mini(FOOD_TRIP_MIN, load))
				if pile < 0 or (fits.is_valid() and not bool(fits.call(stocks.piles[pile].uso))): continue
				return {"que": "comida", "tipo": kind, "pila": pile, "n": mini(load, stocks.free_of(pile) - PILE_FLOOR_FOOD)}
			return {}
		"leña":
			if int(w["leña"]) < FIREWOOD_TRIP_MIN: return {}
			var load := mini(PeopleBalance.MARKET_FIREWOOD_CARRY, int(w["leña"]))
			var pile := source_pile(stocks, "leña", s.pos, PILE_FLOOR_FIREWOOD, granaries, load, mini(FIREWOOD_TRIP_MIN, load))
			if pile < 0 or (fits.is_valid() and not bool(fits.call(stocks.piles[pile].uso))): return {}
			return {"que": "leña", "tipo": "leña", "pila": pile, "n": mini(load, stocks.free_of(pile) - PILE_FLOOR_FIREWOOD)}
		"agua":
			if int(w.agua) < PeopleBalance.WATER_CARRY or water.is_empty(): return {}
			var spot: Dictionary = Decider.nearest_water(water, s.pos)
			if fits.is_valid() and not bool(fits.call(spot.uso)): return {}
			return {"que": "agua", "tipo": "agua", "agua": spot, "n": PeopleBalance.WATER_CARRY}
	return {}

## El puesto que abastece a una casa (puro con los datos): el terminado más cerca de su puerta, dentro
## de RADIUS, al que se llega (`now` >= 0: sin los que quedaron de lado); {} si ninguno.
static func stall_of_home(sites: Sites, home: Dictionary, now: float = -1.0) -> Dictionary:
	if sites == null or home.is_empty(): return {}
	var door := Sites.door_of(home)
	var best := {}
	var best_d := RADIUS
	for s in sites.sites:
		if not is_stall(s): continue
		if now >= 0.0 and sites.blocked(int(s.id), now): continue
		var d := Vector2(float(s.pos.x) - door.x, float(s.pos.z) - door.z).length()
		if d <= best_d:
			best_d = d
			best = s
	return best

## El aviso al terminar el puesto (puro, 10·4c; panel 5 de la referencia de la interfaz).
static func opened_text(homes: int) -> String:
	if homes <= 0: return "El puesto de mercado no tiene casas a menos de %d m: todavía no abastece a nadie." % int(RADIUS)
	return "El mercado abastece %s." % ("una casa" if homes == 1 else "%d casas" % homes)

## Lo que le falta al puesto y no hay en las pilas para traerle (puro con los datos): "comida", "leña" o
## "" si nada. Solo cuando le queda menos de la cuarta parte: es para avisar (10·4c).
static func short_of(s: Dictionary, sites: Sites, stocks: Stocks) -> String:
	if not is_stall(s) or stocks == null or sites == null or not staffed(sites, s) or homes_of(s, sites).is_empty(): return ""   # sin casas o sin mercader, no hay a quién repartir: no avisa
	var h := have(s)
	var c := caps(s)
	var granaries := Granary.ids_of(sites)
	if int(h["leña"]) * 4 < int(c["leña"]) and source_pile(stocks, "leña", s.pos, PILE_FLOOR_FIREWOOD, granaries, 1 << 20, 1) < 0: return "leña"
	if int(h.comida) * 4 < int(c.comida) and food_choices(s, stocks, granaries).is_empty(): return "comida"
	return ""

## El aviso de lo que le falta (puro).
static func short_text(what: String) -> String:
	return "Al puesto de mercado le falta %s: en las pilas no hay para llevarle." % what

## Las casas que quedarían en el radio de un puesto en `at` (puro con los datos): para el fantasma al
## ubicarlo (10·4c). Sin mirar si otro puesto les queda más cerca.
static func homes_near(sites: Sites, at: Vector3) -> Array:
	var out: Array = []
	if sites == null: return out
	for h in sites.sites:
		if not Sites.is_home(h): continue
		var door := Sites.door_of(h)
		if Vector2(at.x - door.x, at.z - door.z).length() <= RADIUS: out.append(h)
	return out

## Las casas que abastece un puesto (puro con los datos): terminadas y con este como su puesto.
static func homes_of(stall: Dictionary, sites: Sites, now: float = -1.0) -> Array:
	var out: Array = []
	if not is_stall(stall) or sites == null: return out
	for h in sites.sites:
		if not Sites.is_home(h): continue
		if int(stall_of_home(sites, h, now).get("id", -1)) == int(stall.id): out.append(h)
	return out

## ¿El puesto de la casa le cubre `what` ("comida", "leña" o "agua")? (puro con los datos) Sí si tiene
## puesto y al puesto le queda de eso: entonces la casa no manda a nadie a buscarlo.
static func covers(sites: Sites, home: Dictionary, what: String, now: float = -1.0) -> bool:
	var s := stall_of_home(sites, home, now)
	if s.is_empty() or not staffed(sites, s): return false   # sin mercader que reparta no cubre a nadie (el revisor)
	match what:
		"comida": return not sites.pantry_free_all(int(s.id)).is_empty()
		"leña": return Sites.firewood_of(s) >= 1.0
		"agua": return sites.water_free(int(s.id)) > 0
	return false

## ¿Tiene el puesto un mercader que pueda trabajar? (lo pone PeopleSim en `Sites.staffed`; si no se sabe, sí)
static func staffed(sites: Sites, s: Dictionary) -> bool:
	return not (sites.staffed is Dictionary) or int((sites.staffed as Dictionary).get(int(s.id), 0)) > 0

## El próximo reparto del mercader (puro con los datos), o {}: {casa, que, tipo, n}. Entre las casas que
## abastece (con gente), lo que más falta en proporción entre lo que está bajo la marca de la casa
## (HOME_FOOD_LOW, FIREWOOD_LOW, HOME_WATER_LOW, contando lo que ya viene en camino) y el puesto tiene;
## la leña de una casa vacía va primero si hace frío (`air`: sin leña la casa no abriga). La comida, la que menos
## tiene la casa de lo que tiene el puesto (así come variado). Lleva un canasto, un atado o un balde.
static func delivery_job(stall: Dictionary, sites: Sites, now: float = -1.0, air: float = 15.0) -> Dictionary:
	if not is_stall(stall) or sites == null: return {}
	var sid := int(stall.id)
	var food_free := sites.pantry_free_all(sid)
	var food_total := 0
	for k in food_free: food_total += int(food_free[k])
	var wood := int(floor(Sites.firewood_of(stall)))
	var water := sites.water_free(sid)
	var best := {}
	var best_need := 0.0
	for h in homes_of(stall, sites, now):
		var hid := int(h.id)
		if not sites.lived(hid): continue
		var cands: Array = []
		var f := Sites.pantry_total(h) + sites.food_coming(hid)
		var room := Sites.food_cap_of(h)   # la casa que crece guarda más y repone antes (5.23)
		if f <= Sites.food_low_of(h) and food_total > 0:
			var kind := Decider.pantry_pick(sites.pantry_with_coming(hid), food_free)
			if kind != "":
				var n := mini(mini(PeopleBalance.MARKET_FOOD_CARRY, room - f), int(food_free[kind]))
				cands.append(["comida", kind, n, 1.0 - float(f) / float(room)])
		var w := Sites.firewood_of(h) + float(sites.firewood_coming(hid))
		if w <= PeopleBalance.FIREWOOD_LOW and wood > 0:
			var n := mini(mini(PeopleBalance.MARKET_FIREWOOD_CARRY, int(floor(PeopleBalance.HOME_FIREWOOD - w))), wood)
			# Con frío la leña pesa entera y la casa vacía va primero; templado (la casa casi no quema) pesa la
			# mitad: no le gana a una casa con hambre (el revisor)
			var cold := air < PeopleBalance.HOME_COLD_C
			cands.append(["leña", "leña", n, (1.0 - w / PeopleBalance.HOME_FIREWOOD) * (1.0 if cold else 0.5) + (0.5 if cold and w <= 0.0 else 0.0)])
		var a := Sites.water_of(h) + sites.water_coming(hid)
		if a <= PeopleBalance.HOME_WATER_LOW and water > 0:
			var n := mini(mini(PeopleBalance.WATER_CARRY, PeopleBalance.HOME_WATER - a), water)
			cands.append(["agua", "agua", n, 1.0 - float(a) / float(PeopleBalance.HOME_WATER)])
		for c in cands:
			if int(c[2]) <= 0: continue
			if float(c[3]) > best_need:
				best_need = float(c[3])
				best = {"casa": hid, "que": String(c[0]), "tipo": String(c[1]), "n": int(c[2])}
	return best

## De qué pila se trae `kind` al puesto en `at` (-1 si no hay): de las que no son de un granero y
## tienen más de `floor` libres (se lleva lo que sobra arriba de eso, hasta `want`, y por lo menos
## `least`), la que menos se camina por cosa traída (la distancia sobre lo que da). La más cerca a secas
## mandaba a buscar una sola ración a la pila de al lado con otra llena a cinco metros (el pulido).
static func source_pile(stocks: Stocks, kind: String, at: Vector3, floor: int, granaries: Dictionary, want: int = 1 << 20, least: int = 1) -> int:
	var best := -1
	var best_cost := INF
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if pile.tipo != kind or granaries.has(int(pile.get("obra", -1))): continue
		var n := mini(stocks.free_of(i) - floor, want)
		if n < maxi(least, 1): continue
		var cost: float = at.distance_to(pile.uso) / float(n)
		if cost < best_cost:
			best_cost = cost
			best = i
	return best

## Qué comida llevar, en orden (puro): de las que duran (MIN_SHELF_DAYS o más) y tienen una pila que no
## es de un granero con un viaje (FOOD_TRIP_MIN) libre por encima de PILE_FLOOR_FOOD, sin las que quedan
## más de HOME_EAT_SLACK m más lejos que la más cerca (como la despensa de la casa: Decider.pantry_pick),
## primero la que menos tiene el puesto (así las casas reciben variado) y, si empatan, la que más sobra.
## (Antes: la que más sobraba menos 3 por cada una del puesto; con 200 galletas y 20 quesos no traía
## queso nunca. Y el mínimo de un viaje se pedía a la suma de las pilas: salían viajes de una ración.)
static func food_choices(s: Dictionary, stocks: Stocks, granaries: Dictionary = {}) -> Array:
	var mine: Dictionary = Sites.pantry_of(s)
	var spare := {}   # tipo → lo que sobra en todas sus pilas
	var near := {}    # tipo → la distancia a su pila más cerca que da un viaje
	var lasts := {}   # tipo → ¿es comida que dura? (se mira una vez por tipo, no por pila)
	for i in stocks.piles.size():
		var extra := stocks.free_of(i) - PILE_FLOOR_FOOD
		if extra <= 0: continue
		var pile: Dictionary = stocks.piles[i]
		var kind: String = pile.tipo
		if not lasts.has(kind): lasts[kind] = Stocks.is_food(kind) and float(PeopleBalance.FOODS[kind].get("vida", 999.0)) >= MIN_SHELF_DAYS
		if not lasts[kind] or granaries.has(int(pile.get("obra", -1))): continue
		spare[kind] = int(spare.get(kind, 0)) + extra
		if extra >= FOOD_TRIP_MIN:
			var d: float = Vector2(pile.uso.x - s.pos.x, pile.uso.z - s.pos.z).length()
			if d < float(near.get(kind, INF)): near[kind] = d
	var closest := INF
	for k in near: closest = minf(closest, float(near[k]))
	var out: Array = []
	for k in near:
		if float(near[k]) <= closest + PeopleBalance.HOME_EAT_SLACK: out.append(String(k))
	out.sort_custom(func(a, b):
		var ha := int(mine.get(a, 0))
		var hb := int(mine.get(b, 0))
		if ha != hb: return ha < hb
		if int(spare[a]) != int(spare[b]): return int(spare[a]) > int(spare[b])
		return a < b)
	return out

## La primera de food_choices ("" si no hay ninguna).
static func food_to_bring(s: Dictionary, stocks: Stocks, granaries: Dictionary = {}) -> String:
	var l := food_choices(s, stocks, granaries)
	return String(l[0]) if not l.is_empty() else ""

## El puesto más cerca de `from` que guarda comida que nadie fue a buscar (o {}): de ahí come quien
## no encuentra comida libre en ninguna pila (el pulido del mercado: hasta el reparto, la parte b, lo
## del puesto no lo comía nadie, y con las pilas vacías la gente pasaba hambre al lado del puesto lleno).
## No uno al que no se llega (Sites.blocked a la hora `now`; el revisor: se lo vaciaba desde lejos).
static func stall_to_eat(sites: Sites, from: Vector3, now: float = 0.0) -> Dictionary:
	var best := {}
	var best_d := INF
	for s in sites.sites:
		if not is_stall(s) or sites.blocked(int(s.id), now) or sites.pantry_free_all(int(s.id)).is_empty(): continue
		var d: float = Vector2(s.pos.x - from.x, s.pos.z - from.z).length()
		if d < best_d:
			best_d = d
			best = s
	return best

## Dónde se para quien viene a buscar algo al puesto (puro): adelante del mostrador, afuera de lo que
## se recorta de la malla y debajo de la caída del toldo, y un paso más atrás si ya hay alguien.
const FRONT := [Vector3(0.0, 0.0, 1.5), Vector3(-0.6, 0.0, 1.5), Vector3(0.6, 0.0, 1.5), Vector3(-0.35, 0.0, 2.2), Vector3(0.35, 0.0, 2.2)]
static func front_spots(s: Dictionary) -> Array:
	var out: Array = []
	for v in FRONT: out.append(s.pos + Basis(Vector3.UP, float(s.yaw)) * v)
	return out

## Por qué el mercader espera en su puesto (puro), para el plan y el panel. `fits` como en fill_job.
static func wait_why(s: Dictionary, sites: Sites, stocks: Stocks, water: Array, fits: Callable = Callable()) -> String:
	var w := wants(s, sites)
	if int(w.comida) < FOOD_TRIP_MIN and int(w["leña"]) < FIREWOOD_TRIP_MIN and int(w.agua) < PeopleBalance.WATER_CARRY: return "el puesto está lleno"
	var granaries := Granary.ids_of(sites) if sites else {}
	var missing: Array = []
	var far := false
	for k in ["comida", "leña", "agua"]:
		var needs: bool = int(w[k]) >= {"comida": FOOD_TRIP_MIN, "leña": FIREWOOD_TRIP_MIN, "agua": PeopleBalance.WATER_CARRY}[k]
		if not needs: continue
		var job := _job_for(k, s, w, stocks, water, granaries) if stocks else {}
		if job.is_empty(): missing.append(k)
		else: far = true
	if far: return "ya es tarde para ir a buscar"
	if missing.is_empty(): return "el puesto está casi lleno"
	return "no hay %s para traer" % " ni ".join(missing)
