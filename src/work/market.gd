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
## y hacia dónde mira. Detrás del mostrador, afuera de lo que se recorta de la malla ("solido").
const COUNTER := Vector3(0.0, 0.0, -1.0)
const LOOK := Vector3(0.0, 0.0, 2.0)
## Desde cuánto le falta sale a buscar (si no, iba y volvía por una ración).
const FOOD_TRIP_MIN: int = 3
const FIREWOOD_TRIP_MIN: int = 2
## Lo que deja en cada pila: el puesto no vacía el campamento (hasta el reparto de la parte b, lo que
## guarda no lo saca nadie; y la gente que todavía va sola a buscar tiene que encontrar). El revisor.
const PILE_FLOOR_FOOD: int = 6
const PILE_FLOOR_FIREWOOD: int = 6
## Lo que se pudre rápido no va al puesto (las bayas, el pescado fresco: como el granero, 10c).
const MIN_SHELF_DAYS: float = 10.0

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
## proporción); si eso queda lejos para la hora (`fits(desde) -> bool`), lo que sigue. La comida, de la
## que más se puede traer (con algo menos si el puesto ya tiene de esa: así las casas reciben variado),
## de la pila más cerca que no sea de un granero y dejando PILE_FLOOR_FOOD en ella.
static func fill_job(s: Dictionary, sites: Sites, stocks: Stocks, water: Array, fits: Callable = Callable()) -> Dictionary:
	if not is_stall(s) or stocks == null: return {}
	var w := wants(s, sites)
	var c := caps(s)
	var order := ["comida", "leña", "agua"]
	order.sort_custom(func(a, b): return float(w[a]) / maxf(float(c[a]), 1.0) > float(w[b]) / maxf(float(c[b]), 1.0))
	var granaries := Granary.ids_of(sites)
	for k in order:
		var job := _job_for(String(k), s, w, stocks, water, granaries)
		if job.is_empty(): continue
		var src: Vector3 = job.agua.uso if job.que == "agua" else stocks.piles[int(job.pila)].uso
		if fits.is_valid() and not bool(fits.call(src)): continue
		return job
	return {}

static func _job_for(k: String, s: Dictionary, w: Dictionary, stocks: Stocks, water: Array, granaries: Dictionary) -> Dictionary:
	match k:
		"comida":
			if int(w.comida) < FOOD_TRIP_MIN: return {}
			var kind := food_to_bring(s, stocks, granaries)
			if kind == "": return {}
			var pile := source_pile(stocks, kind, s.pos, PILE_FLOOR_FOOD, granaries)
			if pile < 0: return {}
			return {"que": "comida", "tipo": kind, "pila": pile, "n": mini(mini(PeopleBalance.MARKET_FOOD_CARRY, int(w.comida)), stocks.free_of(pile) - PILE_FLOOR_FOOD)}
		"leña":
			if int(w["leña"]) < FIREWOOD_TRIP_MIN: return {}
			var pile := source_pile(stocks, "leña", s.pos, PILE_FLOOR_FIREWOOD, granaries)
			if pile < 0: return {}
			return {"que": "leña", "tipo": "leña", "pila": pile, "n": mini(mini(PeopleBalance.MARKET_FIREWOOD_CARRY, int(w["leña"])), stocks.free_of(pile) - PILE_FLOOR_FIREWOOD)}
		"agua":
			if int(w.agua) < PeopleBalance.WATER_CARRY or water.is_empty(): return {}
			return {"que": "agua", "tipo": "agua", "agua": Decider.nearest_water(water, s.pos), "n": PeopleBalance.WATER_CARRY}
	return {}

## De qué pila se trae `kind` al puesto en `at` (-1 si no hay): la más cerca que no sea de un granero
## y que tenga más de `floor` libres (lo que se lleva, de lo que sobra arriba de eso).
static func source_pile(stocks: Stocks, kind: String, at: Vector3, floor: int, granaries: Dictionary) -> int:
	var best := -1
	var best_d := INF
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if pile.tipo != kind or stocks.free_of(i) <= floor or granaries.has(int(pile.get("obra", -1))): continue
		var d: float = at.distance_to(pile.uso)
		if d < best_d:
			best_d = d
			best = i
	return best

## Qué comida llevar (puro): de las que duran (MIN_SHELF_DAYS o más), la que más se puede traer (lo
## libre por encima de PILE_FLOOR_FOOD en las pilas que no son de un granero), menos 3 por cada una
## que ya tiene el puesto ("" si no hay ninguna).
static func food_to_bring(s: Dictionary, stocks: Stocks, granaries: Dictionary = {}) -> String:
	var mine: Dictionary = Sites.pantry_of(s)
	var spare := {}
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		var kind: String = pile.tipo
		if not Stocks.is_food(kind) or float(PeopleBalance.FOODS[kind].get("vida", 999.0)) < MIN_SHELF_DAYS: continue
		if granaries.has(int(pile.get("obra", -1))): continue
		spare[kind] = int(spare.get(kind, 0)) + maxi(stocks.free_of(i) - PILE_FLOOR_FOOD, 0)
	var best := ""
	var best_score := -INF
	for k in spare:
		if int(spare[k]) <= 0: continue
		var score := float(spare[k]) - 3.0 * float(mine.get(k, 0))
		if score > best_score:
			best_score = score
			best = String(k)
	return best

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
