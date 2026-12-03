class_name Decider
extends RefCounted
## Qué hace una persona cuando termina lo que estaba haciendo (puro, con tests; ver
## docs/ALDEANOS.md, 3.3). Puntúa cada opción, se queda con la mejor y arma su plan. Guarda
## el porqué (las opciones con su puntaje) para la carta del aldeano.
##
## Las opciones (paso 8.1), cada una con su curva:
##   - comer, tomar agua: suben con el hambre y la sed (y a la hora de comer dan ganas);
##   - dormir: de noche, en su carpa (el noctámbulo se acuesta tarde); de día solo agotado;
##   - cosechar lo que marcó el jugador (paso 9.1): talar, picar o juntar bayas, y traerlo a su
##     pila. Lo hacen los peones (adultos y ancianos sin puesto), de día;
##   - las obras que puso el jugador (paso 9.2): llevarles material de las pilas y, con todo
##     entregado, levantarlas. Van primero que cosechar (sin material no se termina nada);
##   - su puesto (paso 9.3): quien trabaja en un edificio de oficio (leñador, recolectora) junta
##     lo de la zona de su edificio y lo deja en su pila; no hace trabajos de peón. Si en su zona
##     no queda nada, espera en su puesto y lo dice (lo más criticado de Farthest Frontier es la
##     gente que no trabaja sin que el juego diga por qué);
##   - esperar en el campamento: lo que hace quien no tiene nada que hacer.
## Como en Manor Lords y Farthest Frontier, la gente sola solo cuida lo suyo (comer, tomar,
## dormir). Lo demás lo MANDA EL JUGADOR (obras, marcas, puestos: paso 9): nadie pasea ni
## deambula por su cuenta (el paseo del 7.1 se sacó el 3-dic, a pedido del usuario).
## Lo urgente gana solo por su puntaje: con mucha hambre o sed nada lo supera. Lo que no se
## puede (no queda comida, no hay carpa ni agua) no entra.
const OPTION_NAMES := {"comer": "comer", "beber": "tomar agua", "dormir": "dormir", "cosechar": "cosechar lo marcado",
	"acarrear": "llevar material a una obra", "construir": "construir una obra", "campamento": "esperar en el campamento",
	"oficio": "trabajar en su puesto", "puesto": "esperar en su puesto: no queda nada en su zona",
	"abrigarse": "calentarse adentro"}
const JOB_SCORE: float = 0.6       ## su puesto: antes que los trabajos de peón, después del hambre o la sed fuertes
const JOB_IDLE_SCORE: float = 0.42 ## sin nada en su zona: espera en su puesto (no se va a hacer de peón)
const HAUL_SCORE: float = 0.56     ## llevar material: un poco antes que cosechar
const BUILD_SCORE: float = 0.57    ## construir lo que ya tiene todo: antes que llevar más
const HARVEST_SCORE: float = 0.55  ## cosechar: por encima de esperar, por debajo del hambre o la sed fuertes

## {plan, why, reserve}. `ctx`: {hour, camp, from (dónde está), taken (los lugares de los
## demás: donde están parados o adonde van), stocks (las pilas), water ([{uso, mira, nombre}]:
## el pozo y los lagos), tent (la entrada de su carpa), harvest (lo marcado para cosechar),
## day}. `reserve_node`: lo marcado que hay que reservarle (-1 si nada). `reserve`: la pila de la que hay que reservarle una ración (-1 si
## ninguna). El azar es el de la persona (se guarda).
static func choose(p: Person, ctx: Dictionary) -> Dictionary:
	var hour: float = ctx.get("hour", 12.0)
	var night := GameClock.is_night_hour(hour)
	var camp: Vector3 = ctx.get("camp", Vector3.ZERO)
	var from: Vector3 = ctx.get("from", camp)
	var taken: Array = ctx.get("taken", [])
	var stocks: Stocks = ctx.get("stocks")
	var water: Array = ctx.get("water", [])
	var tent: Vector3 = ctx.get("tent", Vector3.INF)
	var food := Needs.preferred_food(p.meals, stocks.available(), stocks.free_by_kind()) if stocks else ""
	var scores := {
		"campamento": 0.25 if night else 0.4,
		"comer": eat_score(p, hour) if food != "" else 0.0,
		"beber": drink_score(p, hour) if not water.is_empty() else 0.0,
		"dormir": sleep_score(p, hour) if tent != Vector3.INF else 0.0,
		"abrigarse": warm_score(p) if tent != Vector3.INF else 0.0,
	}
	var harvest: Harvest = ctx.get("harvest")
	var day: int = ctx.get("day", 1)
	var now: float = ctx.get("now", 0.0)   # horas de juego: lo que no se alcanza queda de lado un rato
	var node := -1
	var laborer := not night and p.stage(float(day)) != "nino"   # los que trabajan: adultos y ancianos, de día
	var job_site: Dictionary = ctx.get("job", {})   # su puesto (un edificio de oficio terminado), o nada
	var peon := laborer and job_site.is_empty()       # los peones: los que trabajan y no tienen puesto
	var job_node := -1
	if laborer and not job_site.is_empty() and harvest and stocks:
		var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
		job_node = harvest.nearest_in(Sites.zone_center(job_site), float(info.zona), String(info.cosecha), from, day, now)
		scores["oficio" if job_node >= 0 else "puesto"] = JOB_SCORE if job_node >= 0 else JOB_IDLE_SCORE
	if harvest and stocks and peon and harvest.has_work(day, now):
		node = harvest.nearest_free(from, day, now)
		if node >= 0: scores["cosechar"] = HARVEST_SCORE
	var sites: Sites = ctx.get("sites")
	var haul: Array = []
	var site_build := -1
	if sites and stocks and peon:
		haul = sites.next_haul(from, stocks.free_all(), now)
		if not haul.is_empty(): scores["acarrear"] = HAUL_SCORE + 0.03 * float(sites.get_site(haul[0]).get("prioridad", 0))
		site_build = sites.next_build(from, now)
		if site_build >= 0: scores["construir"] = BUILD_SCORE + 0.03 * float(sites.get_site(site_build).get("prioridad", 0))
	var best := _best(scores, p.rng)
	var plan: Array = []
	var reserve := -1
	var reserve_node := -1
	var reserve_haul: Array = []
	var reserve_build := -1
	var reserve_job := false
	match best:
		"oficio":   # su puesto: lo más cerca de su zona, y a la pila de su edificio
			reserve_node = job_node
			reserve_job = true
			var info: Dictionary = Sites.BUILDINGS[job_site.tipo]
			var n: Dictionary = harvest.nodes[job_node]
			var h: Dictionary = PeopleBalance.HARVEST[n.tipo]
			var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile(h.da, job_site.pos), 0)]
			var item: String = Stocks.catalog(h.da).get("nombre", h.da)
			plan = [Plan.go_to(harvest.stand_point(job_node, from), "va a trabajar de " + Jobs.title(job_site.tipo, p.sex)),
				Plan.work(job_node, h.s, h.anim, n.get("c", n.pos), h.que, int(job_site.id)),
				Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva " + item + " " + Sites.named(job_site.tipo, "a")),
				Plan.drop(pile.centro, "deja " + item + " en la pila")]
		"puesto":   # en su zona no queda nada: espera en la puerta de su edificio
			var stay := p.rng.randf_range(20.0, 40.0)
			plan = [Plan.go_to(free_spot(_spots_around(sites, int(job_site.id), from, p.rng), taken), "va a su puesto"),
				Plan.wait(stay, "espera en su puesto: no queda nada en su zona")]
		"campamento":   # sin nada que hacer: espera en el claro. De noche, un rato corto (una hora de noche son 9 s y no 20)
			var stay := p.rng.randf_range(5.0, 10.0) if night else p.rng.randf_range(20.0, 45.0)
			plan = [Plan.go_to(free_spot(camp_spots(camp, p.rng), taken), "va al campamento"), Plan.wait(stay, "espera en el campamento")]
		"comer":
			reserve = stocks.pile_of(food, from)
			var pile: Dictionary = stocks.piles[reserve]
			var name: String = PeopleBalance.FOODS[food].nombre
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + name),
				Plan.take(reserve, pile.centro, "agarra " + name),
				Plan.go_to(free_spot(camp_spots(camp, p.rng), taken), "se sienta a comer"),
				Plan.eat("come " + name)]
		"beber":
			var w: Dictionary = nearest_water(water, from)
			var spots: Array = beside(w.uso, w.mira)
			if String(w.get("nombre", "")) == "del pozo":
				spots = around(w.mira, maxf(Vector2(w.uso.x - w.mira.x, w.uso.z - w.mira.z).length(), 1.1), w.uso, 8)
			plan = [Plan.go_to(free_spot(spots, taken), "va a tomar agua " + String(w.nombre)),
				Plan.drink(w.mira, "toma agua " + String(w.nombre))]
		"dormir":
			var bed: String = ctx.get("bed", "su carpa")
			plan = [Plan.go_to(tent, "va a " + bed), Plan.sleep("duerme en " + bed)]
		"abrigarse":   # con frío: a su choza o a su carpa, hasta entrar en calor (paso 8.2)
			var bed: String = ctx.get("bed", "su carpa")
			plan = [Plan.go_to(tent, "tiene frío: va a " + bed), Plan.warm_up(PeopleBalance.WARM_UP_MAX_S, "se calienta en " + bed)]
		"cosechar":
			reserve_node = node
			var n: Dictionary = harvest.nodes[node]
			var h: Dictionary = PeopleBalance.HARVEST[n.tipo]
			var pile: Dictionary = stocks.piles[maxi(stocks.drop_pile(h.da, n.pos), 0)]   # la más cerca de lo cosechado (un depósito junto al bosque)
			var item: String = Stocks.catalog(h.da).get("nombre", h.da)
			plan = [Plan.go_to(harvest.stand_point(node, from), "va a cosechar"),
				Plan.work(node, h.s, h.anim, n.get("c", n.pos), h.que),
				Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "lleva " + item + " a la pila"),
				Plan.drop(pile.centro, "deja " + item + " en la pila")]
		"acarrear":
			var kind: String = haul[1]
			reserve = stocks.pile_of(kind, from)
			reserve_haul = haul
			var pile: Dictionary = stocks.piles[reserve]
			var site: Dictionary = sites.get_site(haul[0])
			var item: String = Stocks.catalog(kind).get("nombre", kind)
			var bname: String = Sites.named(site.tipo)
			plan = [Plan.go_to(free_spot(beside(pile.uso, pile.centro), taken), "va a buscar " + item + " para " + bname),
				Plan.take(reserve, pile.centro, "agarra " + item),
				Plan.go_to(free_spot(_spots_around(sites, haul[0], pile.uso, p.rng), taken), "lleva " + item + " " + Sites.named(site.tipo, "a")),
				Plan.hand_over(haul[0], site.pos, "deja " + item + " en " + bname)]
		"construir":
			reserve_build = site_build
			var site: Dictionary = sites.get_site(site_build)
			plan = [Plan.go_to(free_spot(_spots_around(sites, site_build, from, p.rng), taken), "va a construir"),
				Plan.build(site_build, Sites.BUILD_CHUNK, site.pos, "construye " + Sites.named(site.tipo))]
	return {"plan": plan, "why": ranked(scores), "reserve": reserve, "reserve_node": reserve_node, "reserve_haul": reserve_haul, "reserve_build": reserve_build, "reserve_job": reserve_job}

## Lugares al borde de una obra, del lado de `from` y un poco corridos (así dos que llegan
## juntos no quedan uno encima del otro: free_spot elige el libre).
static func _spots_around(sites: Sites, id: int, from: Vector3, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for k in 5: out.append(sites.stand_point(id, from + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))))
	return out

## Las ganas de calentarse (puro): nada abrigado; sube con el frío. Con 30 de calor ya le gana
## a su puesto (0,6); helado, casi a todo.
static func warm_score(p: Person) -> float:
	var w := Needs.value(p, Needs.WARMTH)
	if w >= PeopleBalance.FIND_WARMTH: return 0.0
	return 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55

## Las ganas de comer (puro): nada lleno; sube con el hambre; a la hora de comer, más. De
## noche, solo si es tanta que lo despertaría (si no, a dormir y se come de mañana).
static func eat_score(p: Person, hour: float) -> float:
	var s := Needs.value(p, Needs.SATIETY)
	if GameClock.is_night_hour(hour) and s >= PeopleBalance.WAKE_THIRST: return 0.0
	var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
	var v := 0.0
	if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
	if s < start + 15.0 and is_meal_hour(hour): v += 0.3
	return v

## Las ganas de tomar agua (puro): un poco por encima de las de comer (la sed aprieta antes);
## antes de acostarse, un trago aunque no apriete. De noche, como comer: solo si despertaría.
static func drink_score(p: Person, hour: float = 12.0) -> float:
	var h := Needs.value(p, Needs.THIRST)
	if GameClock.is_night_hour(hour) and h >= PeopleBalance.WAKE_THIRST: return 0.0
	var v := 0.0
	if h < 70.0: v = 0.18 + 0.9 * clampf((70.0 - h) / 55.0, 0.0, 1.0)
	if h < 80.0 and hour >= PeopleBalance.EVENING[0] and hour < PeopleBalance.EVENING[1]: v += 0.3
	return v

## Las ganas de dormir (puro): desde la hora de acostarse (con la última luz; el noctámbulo a
## las 22) hasta el alba, a la carpa; de día, solo agotado. Nunca si ya está para levantarse
## (`rested`): la MISMA regla que lo despierta, así no se acuesta y se levanta en el acto (al
## madrugador le pasaba entre las 5 y las 6, la sonda del 2-dic).
static func sleep_score(p: Person, hour: float) -> float:
	if rested(p, hour): return 0.0
	var r := Needs.value(p, Needs.REST)
	var bed := PeopleBalance.BEDTIME_LATE if "noctambulo" in p.traits else PeopleBalance.BEDTIME
	if hour >= bed or hour < GameClock.DAWN: return 0.95 if r < 98.0 else 0.4
	if GameClock.is_night_hour(hour): return 0.2   # el noctámbulo, antes de su hora
	return 0.85 if r < 15.0 else 0.0

## ¿Ya está para levantarse? (puro) De día y descansado; el madrugador, desde una hora antes del
## alba y con un poco menos.
static func rested(p: Person, hour: float) -> bool:
	var early := "madrugador" in p.traits
	var day := not GameClock.is_night_hour(hour) or (early and hour >= GameClock.DAWN - 1.0 and hour < 12.0)
	return day and Needs.value(p, Needs.REST) >= PeopleBalance.WAKE_REST * (0.9 if early else 1.0)

## ¿Se despierta? (puro) Con sed o hambre fuerte (si hay con qué), o ya descansado (`rested`).
static func wakes(p: Person, hour: float, food: bool, water: bool) -> bool:
	if water and Needs.value(p, Needs.THIRST) < PeopleBalance.WAKE_THIRST: return true
	if food and Needs.value(p, Needs.SATIETY) < PeopleBalance.WAKE_THIRST: return true
	return rested(p, hour)

static func is_meal_hour(hour: float) -> bool:
	for m in PeopleBalance.MEAL_HOURS:
		if hour >= m[0] and hour < m[1]: return true
	return false

## Lugares para quedarse en el campamento (en ronda, alrededor del claro del medio).
static func camp_spots(camp: Vector3, rng: RandomNumberGenerator) -> Array:
	var cands: Array = []
	for k in 6:
		var a := rng.randf() * TAU
		var r := PeopleBalance.CAMP_NIGHT_RING * rng.randf_range(0.6, 1.25)
		cands.append(camp + Vector3(cos(a), 0.0, sin(a)) * r)
	return cands

## Al lado de un lugar de uso (la pila, el pozo): el lugar mismo, a los costados y un paso más
## atrás, mirando a `look`; así si hay alguien se pone al lado y no encima. Nunca más de 0,9 m
## de costado: las pilas están a 2,3 m una de otra y más se metía en la de al lado.
static func beside(use: Vector3, look: Vector3) -> Array:
	var d := Vector3(use.x - look.x, 0.0, use.z - look.z)
	var away := d.normalized() if d.length() > 0.01 else Vector3.BACK
	var side := Vector3(-away.z, 0.0, away.x)
	# Dos filas (pulido del 3-dic): a la hora de comer van varios juntos a la misma pila, y con
	# cinco lugares el sexto quedaba encima de otro
	var out: Array = [use]
	for k in [1, -1, 2, -2]: out.append(use + side * (0.8 * k))
	for k in [0.5, -0.5, 1.5, -1.5]: out.append(use + away * 1.1 + side * (1.0 * k))
	return out

## Lugares en ronda alrededor de `center`, a `r` m, empezando por el lado de `first` y
## abriéndose hacia los dos costados (puro). El pozo: a la mañana van varios juntos y con un
## solo lado se encimaban; en ronda caben ocho (a 1,9 m, a 1,45 m uno de otro).
static func around(center: Vector3, r: float, first: Vector3, n: int) -> Array:
	var a0 := atan2(first.z - center.z, first.x - center.x)
	var step := TAU / float(n)
	var out: Array = []
	for k in n:
		var j := (k + 1) / 2 * (1 if k % 2 == 1 else -1)
		var a := a0 + step * float(j)
		out.append(Vector3(center.x + cos(a) * r, first.y, center.z + sin(a) * r))
	return out

## El agua más cerca (el pozo cuenta un poco más cerca: es lo de siempre).
static func nearest_water(water: Array, from: Vector3) -> Dictionary:
	var best: Dictionary = water[0]
	var best_d := INF
	for w in water:
		var d: float = from.distance_to(w.uso) * (0.85 if String(w.get("nombre", "")) == "del pozo" else 1.0)
		if d < best_d:
			best_d = d
			best = w
	return best

## El primer lugar de `cands` sin nadie a menos de PERSONAL_SPACE (puro); si todos están
## ocupados, el más libre. Así nadie se para metido en otro.
static func free_spot(cands: Array, taken: Array) -> Vector3:
	var best: Vector3 = cands[0]
	var best_gap := -1.0
	for c in cands:
		var gap := INF
		for o in taken:
			gap = minf(gap, Vector2((c as Vector3).x - (o as Vector3).x, (c as Vector3).z - (o as Vector3).z).length())
		if gap >= PeopleBalance.PERSONAL_SPACE: return c
		if gap > best_gap:
			best_gap = gap
			best = c
	return best

## Las opciones de mayor a menor puntaje, como [[opción, puntaje], …].
static func ranked(scores: Dictionary) -> Array:
	var out: Array = []
	for k in scores: out.append([k, snappedf(float(scores[k]), 0.01)])
	out.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[0] < b[0]))
	return out

## La de mayor puntaje; un empate lo decide el azar de la persona (así la partida se repite).
static func _best(scores: Dictionary, rng: RandomNumberGenerator) -> String:
	var top := -INF
	var tied: Array = []
	var keys := scores.keys()
	keys.sort()
	for k in keys:
		var v: float = scores[k]
		if v > top + 0.0001:
			top = v
			tied = [k]
		elif absf(v - top) <= 0.0001:
			tied.append(k)
	return tied[0] if tied.size() == 1 else tied[rng.randi() % tied.size()]
