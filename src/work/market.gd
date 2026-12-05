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
