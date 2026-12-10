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
## Lo que se pudre rápido no va al puesto (las bayas, el pescado fresco: como el granero, 10c). Era 10: el pan (8 días)
## no entraba nunca y el puesto se llama "verduras y pan" (H16-03 de la fase 16 de Gemini, 10-dic). Con 8 entra solo el pan.
const MIN_SHELF_DAYS: float = 8.0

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
	return {"comida": Sites.pantry_total(s), "leña": int(floor(Sites.fuel_bundles(s))), "agua": Sites.water_of(s)}   # la leña: los bultos, atados y bolsas de carbón (7-dic)

## Lo que vende el puesto (puro): las claves de su rubro (el mercado por área, 5.51) o las tres del puesto suelto.
static func goods_of(s: Dictionary) -> Array:
	if s.has("rubro"): return Marketplace.RUBRO_GOODS.get(String(s.rubro), [])
	return ["comida", "leña", "agua"]

## Lo que entra en el puesto (puro): {comida, leña, agua}; lo que no es de su rubro, nada.
static func caps(s: Dictionary) -> Dictionary:
	var t := String(s.tipo)
	var g := goods_of(s)
	return {"comida": Sites.food_cap(t) if g.has("comida") else 0, "leña": int(Sites.firewood_cap(t)) if g.has("leña") else 0, "agua": Sites.water_cap(t) if g.has("agua") else 0}

## Las pilas de ropa del puesto de paños (5.51): tipo → índice en `stocks`. Sin las cerradas (las de un puesto que dejó
## de ser de paños: no reciben nada; `closed` para encontrarlas y reabrirlas si vuelve a serlo).
const CLOTHES_CAP: int = 6
const EMPTY_FIRST: float = 100000.0   ## en el reparto del área: la casa sin nada de eso (o sin leña con frío) va antes que la más cerca
static func clothes_piles(s: Dictionary, stocks: Stocks, closed: bool = false) -> Dictionary:
	var out := {}
	if stocks == null: return out
	for i in stocks.piles.size():
		if int(stocks.piles[i].get("obra", -1)) != int(s.id) or not Marketplace.CLOTHES.has(String(stocks.piles[i].tipo)): continue
		if bool(stocks.piles[i].get("cerrada", false)) and not closed: continue
		out[String(stocks.piles[i].tipo)] = i
	return out

## Lo que hay en la aldea de cada rubro (puro con las pilas; para repartir los puestos, 5.51): lo que un mercader
## puede sacar de las pilas que no son de un puesto (lo libre menos lo que se deja en cada pila: si no, una pila con lo
## justo pedía puestos que nunca se llenaban), más lo que ya tienen los puestos de cada rubro (si no, el de paños que se
## llevó toda la ropa dejaba al rubro en cero y lo cambiaban con la mercadería puesta: el revisor).
static func supply(stocks: Stocks, sites: Sites = null) -> Dictionary:
	var out := {"verduras": 0, "pescado": 0, "lena": 0, "panos": 0}
	if stocks == null: return out
	var stalls := {}
	if sites:
		for x in sites.sites: if x.has("rubro"): stalls[int(x.id)] = x
	var fbk := stocks.free_by_kind()   # sin la reserva de la aldea (FoodReserve, 10-dic): el grano del molino no va al puesto
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		var kind := String(pile.tipo)
		var owner := int(pile.get("obra", -1))
		if Stocks.is_food(kind) and int(fbk.get(kind, 0)) <= 0: continue
		if stalls.has(owner):   # la ropa del puesto de paños (la comida y la leña del puesto están en la obra: abajo)
			if Marketplace.CLOTHES.has(kind) and String(stalls[owner].rubro) == "panos" and not bool(pile.get("cerrada", false)): out["panos"] += int(pile.n)
			continue
		if Stocks.is_food(kind) and float(PeopleBalance.FOODS[kind].get("vida", 999.0)) >= MIN_SHELF_DAYS:
			var n := mini(maxi(stocks.free_of(i) - PILE_FLOOR_FOOD, 0), int(fbk[kind]))   # no más de lo que sobra de la reserva (el revisor)
			fbk[kind] = int(fbk[kind]) - n
			out["pescado" if Marketplace.MEAT_FISH.has(kind) else "verduras"] += n
		elif PeopleBalance.is_fuel(kind): out["lena"] += maxi(stocks.free_of(i) - PILE_FLOOR_FIREWOOD, 0)
		elif Marketplace.CLOTHES.has(kind): out["panos"] += maxi(stocks.free_of(i), 0)
	for id in stalls:   # lo que ya está en los mostradores
		var st: Dictionary = stalls[id]
		var pantry := Sites.pantry_of(st)
		for k in pantry: out["pescado" if Marketplace.MEAT_FISH.has(String(k)) else "verduras"] += int(pantry[k])
		out["lena"] += int(floor(Sites.fuel_bundles(st)))
	return out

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
## proporción); si no hay de dónde traerlo, lo que sigue. La comida, la que
## menos tiene el puesto (food_choices: así las casas reciben variado), de la pila que da más por
## metro caminado (source_pile) que no sea de un granero, dejando PILE_FLOOR_FOOD en ella.
static func fill_job(s: Dictionary, sites: Sites, stocks: Stocks, water: Array) -> Dictionary:
	if not is_stall(s) or stocks == null: return {}
	if String(s.get("cambia_a", "")) != "": return {}   # va a cambiar de rubro (5.51): reparte lo que le queda y no trae más
	if String(s.get("rubro", "")) == "panos": return clothes_job(s, sites, stocks)
	var w := wants(s, sites)
	var c := caps(s)
	var order: Array = goods_of(s).filter(func(k): return k != "ropa")
	order.sort_custom(func(a, b): return float(w[a]) / maxf(float(c[a]), 1.0) > float(w[b]) / maxf(float(c[b]), 1.0))
	var granaries := {}   # saca también del granero y del almacén, que es para lo que están (5.35, como Manor Lords): antes los evitaba
	for k in order:
		var job := _job_for(String(k), s, w, stocks, water, granaries)
		if not job.is_empty(): return job
	return {}

## El viaje para traer `k` (o {}), si hay de dónde: la comida prueba la que sigue en la lista.
static func _job_for(k: String, s: Dictionary, w: Dictionary, stocks: Stocks, water: Array, granaries: Dictionary) -> Dictionary:
	match k:
		"comida":
			if int(w.comida) < FOOD_TRIP_MIN: return {}
			var load := mini(PeopleBalance.MARKET_FOOD_CARRY, int(w.comida))
			for kind in food_choices(s, stocks, granaries):
				if s.has("rubro") and not Marketplace.food_of_rubro(String(kind), String(s.rubro)): continue   # el de pescado, pescado y carne; el de verduras, lo demás
				var pile := source_pile(stocks, kind, s.pos, PILE_FLOOR_FOOD, granaries, load, mini(FOOD_TRIP_MIN, load))
				if pile < 0: continue
				return {"que": "comida", "tipo": kind, "pila": pile, "n": mini(load, stocks.free_of(pile) - PILE_FLOOR_FOOD)}
			return {}
		"leña":
			if int(w["leña"]) < FIREWOOD_TRIP_MIN: return {}
			var load := mini(PeopleBalance.MARKET_FIREWOOD_CARRY, int(w["leña"]))
			var pile := fuel_source(stocks, s.pos, granaries, load, mini(FIREWOOD_TRIP_MIN, load))
			if pile < 0: return {}
			var kind := String(stocks.piles[pile].tipo)
			return {"que": "leña", "tipo": kind, "pila": pile, "n": mini(load, stocks.free_of(pile) - PILE_FLOOR_FIREWOOD)}
		"agua":
			if int(w.agua) < PeopleBalance.WATER_CARRY or water.is_empty(): return {}
			var spot: Dictionary = Decider.nearest_water(water, s.pos)
			return {"que": "agua", "tipo": "agua", "agua": spot, "n": PeopleBalance.WATER_CARRY}
	return {}

## El viaje del puesto de paños (5.51), o {}: {que: "ropa", tipo, pila, destino, n}. A la pila suya que tiene menos, de
## la pila de afuera (no de otro puesto) que da más por metro caminado.
static func clothes_job(s: Dictionary, sites: Sites, stocks: Stocks) -> Dictionary:
	var mine := clothes_piles(s, stocks)
	if mine.is_empty(): return {}
	var stalls := {}
	if sites:
		for x in sites.sites: if x.has("rubro"): stalls[int(x.id)] = true
	var order: Array = mine.keys()
	order.sort_custom(func(a, b): return int(stocks.piles[mine[a]].n) < int(stocks.piles[mine[b]].n))
	for kind in order:
		var room := CLOTHES_CAP - int(stocks.piles[mine[kind]].n)
		if room <= 0: continue
		var src := source_pile(stocks, String(kind), s.pos, 0, stalls, mini(room, PeopleBalance.MARKET_FOOD_CARRY), 1)
		if src < 0: continue
		return {"que": "ropa", "tipo": String(kind), "pila": src, "destino": int(mine[kind]), "n": mini(mini(room, PeopleBalance.MARKET_FOOD_CARRY), stocks.free_of(src))}
	return {}

## ¿El puesto `stall` llega a la puerta `door`? (puro con los datos) El de un mercado por área, a todas: como Manor Lords,
## no tiene rango, abastece a toda la aldea y a las más cerca primero (delivery_job; el usuario, 8-dic: un corte de 30 m
## contradecía la investigación, donde los 80 m de Manor Lords ordenan y no cortan). El suelto, a menos de RADIUS de él.
static func reaches(sites: Sites, stall: Dictionary, door: Vector3) -> bool:
	if stall.has("mercado_de"): return not sites.get_site(int(stall.mercado_de)).is_empty()
	return Vector2(float(stall.pos.x) - door.x, float(stall.pos.z) - door.z).length() <= RADIUS

## El puesto que abastece a una casa (puro con los datos): el terminado más cerca de su puerta, dentro
## de RADIUS, al que se llega (`now` >= 0: sin los que quedaron de lado); {} si ninguno.
static func stall_of_home(sites: Sites, home: Dictionary, now: float = -1.0) -> Dictionary:
	if sites == null or home.is_empty(): return {}
	var door := Sites.door_of(home)
	var best := {}
	var best_d := RADIUS
	for s in sites.sites:
		if not is_stall(s) or s.has("mercado_de"): continue   # los del mercado por área van por `reaches`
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
	var granaries := {}   # saca también del granero y del almacén, que es para lo que están (5.35, como Manor Lords): antes los evitaba
	if int(h["leña"]) * 4 < int(c["leña"]) and fuel_source(stocks, s.pos, granaries, 1 << 20, 1) < 0: return "leña"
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
	var market := sites.get_site(int(stall.get("mercado_de", -1))) if stall.has("mercado_de") else {}   # una vez, no por casa (el revisor)
	if stall.has("mercado_de") and market.is_empty(): return out
	for h in sites.sites:
		if not Sites.is_home(h): continue
		if not market.is_empty(): out.append(h)   # el mercado por área (5.51): todas, sin rango (como Manor Lords)
		elif int(stall_of_home(sites, h, now).get("id", -1)) == int(stall.id): out.append(h)
	return out

## Los puestos del mismo mercado y rubro que `stall` que pueden repartir (con mercader y algo de lo suyo; 5.51).
static func peers_of(stall: Dictionary, sites: Sites, now: float = -1.0) -> Array:
	if not stall.has("mercado_de"): return []
	var out: Array = []
	for x in sites.sites:
		if int(x.get("mercado_de", -1)) != int(stall.mercado_de) or int(x.id) == int(stall.id) or String(x.get("rubro", "")) != String(stall.rubro): continue
		if not is_stall(x) or not staffed(sites, x): continue   # el que va a cambiar, también: los demás le ceden sus casas más cerca (el revisor)
		if now >= 0.0 and sites.blocked(int(x.id), now): continue   # uno bloqueado no atiende (el revisor)
		if Sites.pantry_total(x) + int(floor(Sites.fuel_bundles(x))) + Sites.water_of(x) <= 0: continue
		out.append(x)
	return out

## ¿El puesto de la casa le cubre `what` ("comida", "leña" o "agua")? (puro con los datos) Sí si tiene
## puesto y al puesto le queda de eso: entonces la casa no manda a nadie a buscarlo.
## `have` y `low`: lo que la casa tiene y su marca. Al mercado por área, que no tiene rango y atiende primero a las de
## cerca, la casa lo espera solo mientras le quede AREA_WAIT de su marca; con menos, va ella (el asesor, 8-dic: sin
## rango, las casas lejos se quedaban cerca de cero esperándolo). Sin `have`, como antes.
const AREA_WAIT: float = 0.5
static func covers(sites: Sites, home: Dictionary, what: String, now: float = -1.0, have: float = INF, low: float = 0.0) -> bool:
	if sites == null: return false
	var door := Sites.door_of(home)
	var waits := have >= low * AREA_WAIT
	for m in sites.sites:   # el mercado por área (5.51): algún puesto de su rubro, con mercader, que llegue y le quede
		if not waits: break
		if not m.has("mercado_de") or not is_stall(m) or not goods_of(m).has(what) or not staffed(sites, m): continue
		if now >= 0.0 and sites.blocked(int(m.id), now): continue
		if reaches(sites, m, door) and _has(sites, m, what): return true
	var s := stall_of_home(sites, home, now)
	if s.is_empty() or not staffed(sites, s): return false   # sin mercader que reparta no cubre a nadie (el revisor)
	return _has(sites, s, what)

static func _has(sites: Sites, s: Dictionary, what: String) -> bool:
	match what:
		"comida": return not sites.pantry_free_all(int(s.id)).is_empty()
		"leña": return Sites.heat_of(s) >= 1.0   # leña o carbón (7-dic)
		"agua": return sites.water_free(int(s.id)) > 0
	return false

## ¿Tiene el puesto un mercader que pueda trabajar? (lo pone PeopleSim en `Sites.staffed`; si no se sabe, sí)
static func staffed(sites: Sites, s: Dictionary) -> bool:
	return not (sites.staffed is Dictionary) or int((sites.staffed as Dictionary).get(int(s.id), 0)) > 0

## El próximo reparto del mercader (puro con los datos), o {}: {casa, que, tipo, n}. El del mercado por área (5.51), a
## toda la aldea: primero la casa que se quedó sin nada de algo, después la más cerca. El suelto, entre las casas que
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
	# Lo que lleva a las casas, el carbón primero (7-dic): el mismo atado a la espalda lleva el doble de calor
	var fuel_kind := "carbon" if Sites.charcoal_of(stall) >= 1.0 else "leña"
	var g := goods_of(stall)
	if not g.has("comida"): food_total = 0   # cada puesto reparte solo lo de su rubro (5.51)
	var wood := int(floor(Sites.fuel_of(stall, fuel_kind))) if g.has("leña") else 0
	var water := sites.water_free(sid) if g.has("agua") else 0
	if food_total <= 0 and wood <= 0 and water <= 0: return {}   # nada que repartir: ni mira las casas (el revisor)
	# El que va a cambiar de rubro no cede casas: tiene que vaciarse (el revisor: si no era el más cerca de ninguna, no
	# repartía nada y el cambio no se concretaba)
	var peers := peers_of(stall, sites, now) if String(stall.get("cambia_a", "")) == "" else []
	var peer_has := {}   # lo que tiene cada par, una vez por llamada y no por casa (el revisor: 2 ms por llamada con 10 pares)
	for x in peers: peer_has[int(x.id)] = {"comida": _has(sites, x, "comida"), "leña": _has(sites, x, "leña"), "agua": _has(sites, x, "agua")}
	var best := {}
	var best_need := 0.0
	for h in homes_of(stall, sites, now):
		var hid := int(h.id)
		if not sites.lived(hid): continue
		# Cada casa, de cada cosa, del puesto más cerca de su rubro que la tenga (5.51; el revisor: cruzaba el mercado con
		# otro igual al lado; y después, el de al lado con solo agua le dejaba la casa sin comida)
		var closer: Array = []
		if not peers.is_empty():
			var door := Sites.door_of(h)
			var mine := Vector2(float(stall.pos.x) - door.x, float(stall.pos.z) - door.z).length()
			closer = peers.filter(func(x): return Vector2(float(x.pos.x) - door.x, float(x.pos.z) - door.z).length() < mine - 0.5)
		var theirs := func(what: String) -> bool: return closer.any(func(x): return bool(peer_has[int(x.id)][what]))
		var cands: Array = []
		var f := Sites.pantry_total(h) + sites.food_coming(hid)
		var room := Sites.food_room_of(h, sites.season)   # la casa que crece guarda más y repone antes (5.23); para el invierno, de más (5.30)
		if f <= Sites.food_low_for(h, sites.season) and food_total > 0 and not theirs.call("comida"):
			var kind := Decider.pantry_pick(sites.pantry_with_coming(hid), food_free)
			if kind != "":
				var n := mini(mini(PeopleBalance.MARKET_FOOD_CARRY, room - f), int(food_free[kind]))
				# La falta, contra la despensa de siempre: lo de más para el invierno va último (el revisor del 6-dic:
				# contra el tope de invierno, el agua le ganaba a la leña de una casa helada)
				cands.append(["comida", kind, n, maxf(1.0 - float(f) / float(Sites.food_cap_of(h)), 0.01), f <= 0])
		var w := Sites.heat_of(h) + sites.heat_coming(hid)   # el calor (7-dic: con carbón, cada bolsa vale CHARCOAL_HEAT)
		if w <= PeopleBalance.FIREWOOD_LOW and wood > 0 and not theirs.call("leña"):
			var w_room := int(floor(Sites.firewood_cap(String(h.get("tipo", ""))) - Sites.fuel_bundles(h))) - sites.firewood_coming(hid)   # el tope es de bultos
			var n := mini(mini(PeopleBalance.MARKET_FIREWOOD_CARRY, w_room), wood)
			# Con frío la leña pesa entera y la casa vacía va primero; templado (la casa casi no quema) pesa la
			# mitad: no le gana a una casa con hambre (el revisor)
			var cold := air < PeopleBalance.HOME_COLD_C
			cands.append(["leña", fuel_kind, n, (1.0 - w / PeopleBalance.HOME_FIREWOOD) * (1.0 if cold else 0.5) + (0.5 if cold and w <= 0.0 else 0.0), cold and w <= 0.0])
		var a := Sites.water_of(h) + sites.water_coming(hid)
		var a_room := Sites.water_room_of(h, sites.season)
		if a <= Sites.water_low_for(h, sites.season) and water > 0 and not theirs.call("agua"):
			var n := mini(mini(PeopleBalance.WATER_CARRY, a_room - a), water)
			cands.append(["agua", "agua", n, maxf(1.0 - float(a) / float(Sites.water_cap(String(h.get("tipo", "")))), 0.01), a <= 0])
		var far := Vector2(float(h.pos.x) - float(stall.pos.x), float(h.pos.z) - float(stall.pos.z)).length()
		for c in cands:
			if int(c[2]) <= 0: continue
			var need: float
			if stall.has("mercado_de"):   # el área (5.51, como Manor Lords): la más cerca primero; antes, la que se quedó sin nada
				need = (EMPTY_FIRST if bool(c[4]) else 0.0) - far + float(c[3]) * 0.001   # en la misma casa, lo que más le falta
			else: need = float(c[3]) - far * 0.0001   # el puesto suelto: la que más necesita y, a igual necesidad, la más cerca
			if best.is_empty() or need > best_need:
				best_need = need
				best = {"casa": hid, "que": String(c[0]), "tipo": String(c[1]), "n": int(c[2])}
	return best

## De qué pila se trae combustible al puesto en `at` (-1 si no hay; 7-dic): la de carbón, salvo que la de leña quede
## a menos de la mitad de camino (una bolsa calienta como CHARCOAL_HEAT atados: por metro caminado, rinde el doble).
static func fuel_source(stocks: Stocks, at: Vector3, granaries: Dictionary, want: int = 1 << 20, least: int = 1) -> int:
	var coal := source_pile(stocks, "carbon", at, PILE_FLOOR_FIREWOOD, granaries, want, least)
	var wood := source_pile(stocks, "leña", at, PILE_FLOOR_FIREWOOD, granaries, want, least)
	if coal < 0 or wood < 0: return coal if coal >= 0 else wood
	var dc := at.distance_to(stocks.piles[coal].uso)
	var dw := at.distance_to(stocks.piles[wood].uso)
	return coal if dc <= dw * PeopleBalance.CHARCOAL_HEAT else wood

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
	var fbk := stocks.free_by_kind()   # sin la reserva de la aldea (FoodReserve, 10-dic)
	for i in stocks.piles.size():
		var extra := stocks.free_of(i) - PILE_FLOOR_FOOD
		if extra <= 0: continue
		var pile: Dictionary = stocks.piles[i]
		var kind: String = pile.tipo
		if s.has("rubro") and not Marketplace.food_of_rubro(kind, String(s.rubro)): continue   # su rubro antes de mirar qué queda cerca (el revisor: el pescado lejos no se traía nunca)
		if not lasts.has(kind): lasts[kind] = Stocks.is_food(kind) and float(PeopleBalance.FOODS[kind].get("vida", 999.0)) >= MIN_SHELF_DAYS
		if not lasts[kind] or granaries.has(int(pile.get("obra", -1))): continue
		extra = mini(extra, int(fbk.get(kind, 0)))   # no más de lo que sobra de la reserva de la aldea (FoodReserve; el revisor: con la mitad reservada llevaba de más)
		if extra <= 0: continue
		fbk[kind] = int(fbk[kind]) - extra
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

## Por qué el mercader espera en su puesto (puro), para el plan y el panel.
static func wait_why(s: Dictionary, sites: Sites, stocks: Stocks, water: Array) -> String:
	if s.has("mercado_de") and String(s.get("rubro", "")) != "panos" and sites and not homes_of(s, sites).any(func(h): return sites.lived(int(h.id))):
		return "no hay casas con gente: no tiene a quién repartir"   # si no, decía "lleno"
	if String(s.get("rubro", "")) == "panos":
		if clothes_piles(s, stocks).values().all(func(i): return int(stocks.piles[i].n) >= CLOTHES_CAP): return "el puesto está lleno"
		return "no hay abrigos, túnicas ni zapatos para traer"
	var w := wants(s, sites)
	if int(w.comida) < FOOD_TRIP_MIN and int(w["leña"]) < FIREWOOD_TRIP_MIN and int(w.agua) < PeopleBalance.WATER_CARRY: return "el puesto está lleno"
	var granaries := {}   # como fill_job: también del granero y del almacén (5.35)
	var missing: Array = []
	for k in goods_of(s):
		if k == "ropa": continue
		var needs: bool = int(w[k]) >= {"comida": FOOD_TRIP_MIN, "leña": FIREWOOD_TRIP_MIN, "agua": PeopleBalance.WATER_CARRY}[k]
		if not needs: continue
		var job := _job_for(k, s, w, stocks, water, granaries) if stocks else {}
		if job.is_empty(): missing.append(k)
	if missing.is_empty(): return "el puesto está casi lleno"
	return "no hay %s para traer" % " ni ".join(missing)
