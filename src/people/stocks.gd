class_name Stocks
extends RefCounted
## Lo que hay en el campamento (pasos 8.1 y 9.1 de docs/ALDEANOS.md; datos con su guardado,
## sección "provisiones"): las pilas, con lo que tiene cada una contado. Las de comida (lo
## salvado del naufragio y las bayas) y las de lo cosechado (troncos, piedras).
##   - La ración se RESERVA al decidir comer: así dos que salen a la vez no van por la misma.
##   - Se SACA de la pila al llegar (Stocks.take); la persona la lleva en la mano (Person.carry)
##     hasta comerla.
##   - Si se interrumpe yendo, la reserva se suelta; si se interrumpe con la ración en la mano,
##     vuelve a la pila (put_back). Nada se crea ni se pierde: lo que hay + lo que está en las
##     manos + lo comido + lo podrido = lo del principio + lo cosechado (las pruebas lo cuentan).
## Las reservas no se guardan: al cargar nadie tiene; quien iba a una pila agarra al llegar si
## queda (Stocks.take sin reserva).
## El piso de la receta (8-dic, `keep_of`): en la pila propia de un corral, lo que pide una tanda de su receta (la leche
## del queso) no lo come ni se lo lleva nadie más que su obra; lo de más, sí. Todo lo que elige (free_of, pile_of,
## available, free_by_kind, free_all) ya lo descuenta; lo que se pudre, no (se corta igual).

signal changed(pile: int)          ## una pila cambió de tamaño (para dibujarla)

## [{tipo, uso: Vector3, centro: Vector3, n: int, inicial: int, lleno: int}] en el orden de
## CampPlanner (el índice es su id). `uso`: donde se para quien agarra o deja; `centro`: la pila
## (hacia donde mira); `lleno`: con cuánto se ve entera.
var piles: Array = []
var eaten := {}                    ## tipo → raciones comidas desde el arranque
var produced := {}                 ## tipo → lo que se cosechó y llegó a las pilas
var used := {}                     ## tipo → lo que se gastó haciendo otra cosa (el tronco que se partió en leña)
var works_lost := {}               ## tipo → de lo de `used`, lo que se perdió al demoler (el libro ya lo contó al entrar a la obra)
var spoiled := {}                  ## tipo → raciones que se pudrieron (paso 11c)
var spoiled_items := {}            ## tipo → lo que se pudrió que no es comida (las gavillas): aparte, para no tocar la cuenta de la comida
var seeds := {}                    ## cultivo → semilla (la siembra): las del naufragio y lo que la granja aparta de cada cosecha
var gear_stash := {}               ## 7-dic (Archery): los arcos y las flechas del naufragio que todavía están en los baúles
var held_back := {}                ## 10-dic (FoodReserve.held): tipo → lo que la gente no come ni el mercader lleva (con molino, todo el grano; si no, el de los animales); lo pone Main cada hora, no se guarda
var feed_back := {}                ## 10-dic (FoodReserve.feed): tipo → el invierno de los animales de corral, que tampoco muele el molino
var _rot_news := {}                ## tipo → las que se pudrieron desde el último aviso (se guarda: el aviso de esa noche las cuenta)
## tipo → lo que volvió de una mano sin ninguna pila abierta de su tipo (la del único gallinero, demolido: fase 5 de
## Gemini, 8-dic; antes caía en la pila 0 y los huevos se volvían galletas). Se guarda y entra en la primera pila de
## su tipo que se abra (add_pile, take_loose_into).
var loose := {}
var _held := {}                    ## persona → pila reservada
var _held_n := {}                  ## persona → cuántas reservó ahí (varias con la carretilla, 10·2; si no, 1)
var _reserved: Array[int] = []     ## pila → cuántas reservadas
## Lo que ya viene en camino a una obra con tope (id → n; main lo ata a Sites.store_coming): con eso, el que
## cosecha no llena el lugar que un almacenero ya reservó (5.36, el revisor).
var coming_of: Callable = Callable()
## Las obras cuyas pilas no reciben lo que deja cualquiera (id → true; main lo ata a los puestos del mercado, 5.51): esas
## las llena su mercader. Una pila con "cerrada" (la de ropa de un puesto que dejó de ser de paños) no recibe nada.
var drop_skip: Callable = Callable()
## (obra, tipo) → true si esa obra no quiere recibir ese tipo (lo que el jugador apagó en un almacén, la tanda de
## almacenes): no se deja ahí salvo que no haya otra pila de ese tipo (nada se pierde). Se saca como siempre.
var drop_refuse: Callable = Callable()
## Llegó algo a una pila (pila, tipo, n): lo que cuenta la producción de cada puesto (SiteOutput, 10-dic). Solo lo que
## llega por deposit_at / deposit; lo que vuelve (put_back, deposit_or_loose) o se carga de una partida, no.
var on_stored: Callable = Callable()

## Arma las pilas del campamento (CampPlanner.plan(...).pilas), llenas.
func setup(camp_piles: Array) -> void:
	piles.clear()
	_held.clear()
	_held_n.clear()
	_reserved.clear()
	eaten.clear()
	produced.clear()
	used.clear()
	works_lost.clear()
	spoiled.clear()
	spoiled_items.clear()
	_rot_news.clear()
	loose.clear()
	seeds = PeopleBalance.SEEDS_START.duplicate()
	gear_stash = PeopleBalance.SHIPWRECK_GEAR.duplicate()
	for c in camp_piles:
		var kind: String = c.tipo
		var info: Dictionary = catalog(kind)
		var full: int = int(info.get("inicial", 0))
		var xf: Transform3D = c.get("xf", Transform3D(Basis(), c.uso))
		piles.append({"tipo": kind, "uso": c.uso, "centro": xf.origin, "n": full, "inicial": full, "lleno": maxi(full, int(info.get("lleno", 1)))})
		_reserved.append(0)

## Los arcos y las flechas del naufragio (7-dic, Archery): a la cabaña del cazador `site_id`, a sus pilas, si todavía
## están en los baúles. Devuelve si los dejó.
func deliver_gear(site_id: int) -> bool:
	var given := false
	for kind in gear_stash:
		var n := int(gear_stash[kind])
		if n <= 0: continue
		for i in piles.size():
			if int(piles[i].get("obra", -1)) == site_id and String(piles[i].tipo) == kind:
				deposit_at(i, kind, n)
				harvested(kind, n)
				gear_stash[kind] = 0
				given = true
				break
	return given

## Lo que se sabe de un tipo (PeopleBalance.FOODS o ITEMS); {} si no existe.
static func catalog(kind: String) -> Dictionary:
	return PeopleBalance.FOODS.get(kind, PeopleBalance.ITEMS.get(kind, {}))

static func is_food(kind: String) -> bool:
	return PeopleBalance.FOODS.has(kind)

## Las raciones de una pila que nadie reservó y que se pueden sacar: sin el piso de la receta de su obra (`keep_of`).
## `owner`: la obra para cuya receta se pregunta (la cabrera que va a buscar la leche de SU corral): para ella no hay piso.
func free_of(pile: int, owner: int = -1) -> int:
	return maxi(_loose(pile) - keep_of(pile, owner), 0)

## Lo que nadie reservó, contando el piso (puro con los datos): lo que se pudre (el piso también se corta: guardarlo no
## lo conserva) y lo que saca el que lo reservó.
func _loose(pile: int) -> int:
	if pile < 0 or pile >= piles.size(): return 0
	return maxi(int(piles[pile].n) - _reserved[pile], 0)

## El piso de una pila (8-dic, decisión del usuario: "que la gente no saque de la pila del corral lo que necesita la
## receta, como ya se hace con la leña de los puestos"): en la pila propia de un corral, lo que pide una tanda de su
## receta (la leche del queso: Livestock.recipe_floor) queda para la receta; nadie lo come ni se lo lleva. Lo que pasa
## de ahí, sí. Para la obra dueña (`owner`), no hay piso: es su receta. Se pone al armar la pila (add_pile) y no se guarda.
func keep_of(pile: int, owner: int = -1) -> int:
	if pile < 0 or pile >= piles.size(): return 0
	if owner >= 0 and int(piles[pile].get("obra", -1)) == owner: return 0
	return int(piles[pile].get("piso", 0))

## Los tipos de comida que tienen raciones libres para comer (sin la reserva: held_back). `famine`: con la reserva
## también (el que tiene hambre fuerte y no tiene otra cosa: en el hambre se comía el grano de la siembra y de los
## animales; el revisor del 10-dic: si no, se moría de hambre al lado del grano).
func available(famine: bool = false) -> Array:
	var out: Array = []
	var fbk := free_by_kind(famine)
	for i in piles.size():
		var k := String(piles[i].tipo)
		if is_food(k) and int(fbk.get(k, 0)) > 0 and not k in out: out.append(k)
	return out

## Lo libre de `kind` en todas sus pilas, menos la reserva de la aldea (held_back): lo que se puede comer, llevar al
## mercado o trillar (FoodReserve). Los corrales no lo miran: sacan de la reserva.
func spare(kind: String) -> int:
	return maxi(free_total(kind) - int(held_back.get(kind, 0)), 0)

## Lo libre de `kind` que puede usar un taller: sin lo de los animales para el invierno (feed_back). El molino.
func craft_spare(kind: String) -> int:
	return maxi(free_total(kind) - int(feed_back.get(kind, 0)), 0)

## Lo libre de `kind` en todas sus pilas, sin ninguna reserva.
func free_total(kind: String) -> int:
	var n := 0
	for i in piles.size(): if String(piles[i].tipo) == kind: n += free_of(i)
	return n

## Cualquier cosa → libres (todas sus pilas): lo que se puede llevar a una obra. `owner`: como en free_of (lo que ve
## un taller para su receta, con su propio piso: la ficha del corral de cabras).
func free_all(owner: int = -1) -> Dictionary:
	var out := {}
	for i in piles.size(): out[piles[i].tipo] = int(out.get(piles[i].tipo, 0)) + free_of(i, owner)
	return out

## Comida → raciones libres para comer (todas sus pilas, menos la reserva: held_back; con `famine`, con ella).
func free_by_kind(famine: bool = false) -> Dictionary:
	var out := {}
	for i in piles.size():
		if is_food(piles[i].tipo): out[piles[i].tipo] = int(out.get(piles[i].tipo, 0)) + free_of(i)
	if famine: return out
	for k in held_back:
		if out.has(k): out[k] = maxi(int(out[k]) - int(held_back[k]), 0)
	return out

## La pila con raciones libres de `kind` más cerca de `from` (-1 si no hay). `owner`: como en free_of (sin el piso de
## la receta de esa obra).
func pile_of(kind: String, from: Vector3, owner: int = -1) -> int:
	var best := -1
	var best_d := INF
	for i in piles.size():
		if piles[i].tipo != kind or free_of(i, owner) <= 0: continue
		var d: float = from.distance_to(piles[i].uso)
		if d < best_d:
			best_d = d
			best = i
	return best

## Reserva una ración de `pile` para `who` (suelta la que tuviera). false si no queda libre.
## Reserva `n` de `pile` para `who` (las que haya libres, hasta `n`; con la carretilla, varias: si no,
## el segundo que llegaba a una pila corta volvía de un viaje "carga 4" con uno solo, el revisor).
## Sin mirar el piso (8-dic): quien reserva ya eligió con free_of/pile_of, y la cabrera reserva la tanda de SU corral.
func reserve(pile: int, who: int, n: int = 1) -> bool:
	release(who)
	var k := mini(maxi(n, 1), _loose(pile))
	if k <= 0: return false
	_held[who] = pile
	_held_n[who] = k
	_reserved[pile] += k
	return true

func release(who: int) -> void:
	if not _held.has(who): return
	var pile: int = _held[who]
	var k: int = int(_held_n.get(who, 1))
	_held.erase(who)
	_held_n.erase(who)
	if pile >= 0 and pile < _reserved.size(): _reserved[pile] = maxi(_reserved[pile] - k, 0)

func reserved_by(who: int) -> int:
	return _held.get(who, -1)

## `who` saca una ración de `pile` (la suya si la reservó ahí; si no, una libre). Devuelve el
## tipo, o "" si no quedaba.
func take(pile: int, who: int) -> String:
	if pile < 0 or pile >= piles.size(): return ""
	if _held.get(who, -1) == pile:
		release(who)
	elif free_of(pile) <= 0:
		return ""
	if int(piles[pile].n) <= 0: return ""
	piles[pile].n = int(piles[pile].n) - 1
	changed.emit(pile)
	return piles[pile].tipo

## Saca hasta `n` de `pile` (lo reservado se suelta al sacar la primera y entra en las siguientes).
## Devuelve cuántas sacó (0 si nada). Lo reservado sale aunque esté en el piso (la tanda de la cabrera); lo de más (comer
## hasta llenarse, la carga de la despensa), solo de lo libre arriba del piso (8-dic).
func take_n(pile: int, who: int, n: int) -> int:
	var held := int(_held_n.get(who, 0)) if int(_held.get(who, -1)) == pile else 0
	if take(pile, who) == "": return 0
	var got := 1
	while got < n and ((got < held and _loose(pile) > 0) or free_of(pile) > 0) and int(piles[pile].n) > 0:
		piles[pile].n = int(piles[pile].n) - 1
		got += 1
	if got > 1: changed.emit(pile)
	return got

## Algo se hizo con otra cosa (paso 11a: un tronco partido en tres atados de leña): lo que se
## gastó va a `used` y lo que salió a `produced` (la conservación cierra con las dos).
func converted(from_kind: String, n_from: int, to_kind: String, n_to: int) -> void:
	if n_from > 0: used[from_kind] = int(used.get(from_kind, 0)) + n_from
	harvested(to_kind, n_to)

## Lo que estaba en la mano vuelve a una pila de su tipo: la más cerca de `near` si se sabe dónde
## está (si no, la primera de su tipo). Nada se pierde. Antes volvía siempre a la primera: la leña que no
## entraba en una casa saltaba al campamento. Sin ninguna pila abierta de su tipo, a `loose` (nunca a otra pila:
## los huevos del gallinero demolido se volvían galletas, fase 5 de Gemini).
func put_back(kind: String, n: int = 1, near: Vector3 = Vector3.INF) -> void:
	if kind == "" or n <= 0: return
	var to := drop_pile(kind, near) if near != Vector3.INF else -1
	if to < 0: to = pile_for(kind)
	if to < 0:
		keep_loose(kind, n)
		return
	piles[to].n = int(piles[to].n) + n
	changed.emit(to)

## Lo que no tiene pila de su tipo donde ir, aparte (ver `loose`). Lo que no está en el catálogo, no.
func keep_loose(kind: String, n: int) -> void:
	if n <= 0 or catalog(kind).is_empty(): return
	loose[kind] = int(loose.get(kind, 0)) + n

## Deposita en la pila más cerca de `at`; si no queda ninguna abierta de ese tipo, lo guarda en `loose`
## para no perder material (obras canceladas y piedra devuelta por caminos: fases 5 y 7 de Gemini).
func deposit_or_loose(kind: String, n: int, at: Vector3) -> void:
	if n <= 0: return
	if not deposit_at(drop_pile(kind, at), kind, n, false): keep_loose(kind, n)   # vuelve, no se hizo: no cuenta como producción (SiteOutput)

## Se abrió (o se reabrió) la pila `i`: lo suelto de su tipo entra ahí.
func take_loose_into(i: int) -> void:
	if i < 0 or i >= piles.size() or bool(piles[i].get("cerrada", false)): return
	var kind := String(piles[i].tipo)
	var n := int(loose.get(kind, 0))
	if n <= 0: return
	loose.erase(kind)
	piles[i].n = int(piles[i].n) + n
	changed.emit(i)

## Una pila nueva (las de un depósito terminado: paso 9.2). Devuelve su índice. `roof`: bajo techo
## (las del granero, 10c): se pudre a HOME_ROT, como la despensa.
## `cap`: el tope de lo que guarda la obra entera (el almacén y el granero, 5.35; 0 = sin tope): con la obra
## llena, nadie deja más en sus pilas si hay otra pila del mismo tipo (drop_pile).
## `keep`: el piso de la receta (keep_of; la leche del corral de cabras: Livestock.recipe_floor).
func add_pile(kind: String, xf: Transform3D, use: Vector3, owner: int = -1, roof: bool = false, cap: int = 0, keep: int = 0) -> int:
	var info: Dictionary = catalog(kind)
	piles.append({"tipo": kind, "uso": use, "centro": xf.origin, "n": 0, "inicial": 0, "lleno": maxi(int(info.get("lleno", 1)), 1), "xf": xf, "obra": owner, "techo": roof, "tope": maxi(cap, 0), "piso": maxi(keep, 0)})
	_reserved.append(0)
	changed.emit(piles.size() - 1)
	take_loose_into(piles.size() - 1)
	return piles.size() - 1

## La pila de `kind` más cerca de `near`, aunque esté vacía (adonde se lleva lo cosechado). No la de un
## almacén o granero lleno (5.35: antes el que cosechaba al lado del granero lo pasaba del tope), salvo
## que no haya otra pila de ese tipo: nada se pierde. `cap` falso: sin mirar el tope (el que ya llegó deja
## donde está parado; si se llenó mientras caminaba, se pasa un poco en vez de aparecer en otra pila lejos).
func drop_pile(kind: String, near: Vector3, cap: bool = true) -> int:
	var best := -1
	var best_d := INF
	var any := -1
	var any_d := INF
	var stall := -1   # la de un puesto, solo si no hay otra de ese tipo (nada se pierde)
	var stall_d := INF
	var skip := {}
	for i in piles.size():
		if piles[i].tipo != kind or bool(piles[i].get("cerrada", false)): continue
		var d: float = near.distance_squared_to(piles[i].uso)
		var owner := int(piles[i].get("obra", -1))
		if owner >= 0 and drop_refuse.is_valid() and bool(drop_refuse.call(owner, kind)):   # lo apagado en un almacén (la tanda de almacenes): solo si no hay otra
			if d < stall_d:
				stall_d = d
				stall = i
			continue
		if owner >= 0 and drop_skip.is_valid():
			if not skip.has(owner): skip[owner] = bool(drop_skip.call(owner))
			if skip[owner]:
				if d < stall_d:
					stall_d = d
					stall = i
				continue
		if d < any_d:
			any_d = d
			any = i
		if d < best_d and (not cap or int(piles[i].get("tope", 0)) <= 0 or not owner_full(owner)):   # solo las del almacén y el granero tienen tope
			best_d = d
			best = i
	return best if best >= 0 else (any if any >= 0 else stall)

## El tope de las pilas de la obra `owner` (la tanda de almacenes: el granero o el almacén que se mejoró). El tope
## viaja en cada pila (add_pile) y no se guarda: al cargar lo pone de nuevo quien las arma.
func set_owner_cap(owner: int, cap: int) -> void:
	for p in piles:
		if int(p.get("obra", -1)) == owner: p["tope"] = maxi(cap, 0)

## ¿La obra `owner` tiene tope (el almacén o el granero) y ya lo llenó, contando lo que viene en camino? (5.35)
func owner_full(owner: int) -> bool:
	if owner < 0: return false
	var cap := 0
	var n := 0
	for p in piles:
		if int(p.get("obra", -1)) != owner: continue
		cap = maxi(cap, int(p.get("tope", 0)))
		n += int(p.n)
	if cap > 0 and coming_of.is_valid(): n += int(coming_of.call(owner))
	return cap > 0 and n >= cap

## La pila donde se deja `kind` (-1 si no hay ninguna de ese tipo).
func pile_for(kind: String) -> int:
	for i in piles.size():
		if piles[i].tipo == kind and not bool(piles[i].get("cerrada", false)): return i
	return -1

## Se cosechó algo (paso 9.1): entra en la cuenta de lo producido en el momento de cosecharlo
## (después viaja en la mano hasta la pila: así la cuenta cierra aunque interrumpan al que lo lleva).
func harvested(kind: String, n: int) -> void:
	if n > 0: produced[kind] = int(produced.get(kind, 0)) + n

## Llega lo que traía a una pila en particular (la más cerca, si es de su tipo). `counts` falso: no es algo que se
## hizo, es algo que se mueve (lo devuelto de una obra cancelada o de una demolida): no cuenta para on_stored.
func deposit_at(pile: int, kind: String, n: int, counts := true) -> bool:
	if pile >= 0 and pile < piles.size() and piles[pile].tipo == kind and n > 0 and bool(piles[pile].get("cerrada", false)):   # el que traía ropa a un puesto que cambió de rubro (5.51)
		var to := drop_pile(kind, piles[pile].uso, false)   # la más cerca de ahí, que no sea de un puesto ni cerrada (el revisor: la primera podía ser la de otro puesto)
		return deposit_at(to, kind, n, counts) if to >= 0 and to != pile else deposit(kind, n, counts)
	if pile < 0 or pile >= piles.size() or piles[pile].tipo != kind or n <= 0: return deposit(kind, n, counts)
	piles[pile].n = int(piles[pile].n) + n
	changed.emit(pile)
	if counts and on_stored.is_valid(): on_stored.call(pile, kind, n)
	return true

## Llega lo que traía a su pila.
func deposit(kind: String, n: int, counts := true) -> bool:
	var to := pile_for(kind)
	if to < 0 or n <= 0: return false
	piles[to].n = int(piles[to].n) + n
	changed.emit(to)
	if counts and on_stored.is_valid(): on_stored.call(to, kind, n)
	return true

## Cuánto hay de un tipo en las pilas (sin lo suelto, `loose`: de ahí nadie lo saca).
func amount(kind: String) -> int:
	var n := 0
	for p in piles:
		if p.tipo == kind: n += int(p.n)
	return n

## Se comió una ración (lleva la cuenta para el balance).
func mark_eaten(kind: String) -> void:
	eaten[kind] = int(eaten.get(kind, 0)) + 1

## Las raciones de comida que hay (lo salvado y las bayas; no los troncos ni las piedras).
func total() -> int:
	var n := 0
	for p in piles:
		if is_food(p.tipo): n += int(p.n)
	return n

## La comida que se cosechó (bayas): para la cuenta de la conservación.
func produced_food() -> int:
	var n := 0
	for k in produced:
		if is_food(k): n += int(produced[k])
	for k in used:   # lo que se volvió otra comida no es comida nueva (11e: el pescado fresco que se sala)
		if is_food(k): n -= int(used[k])
	return n

## La semilla de un cultivo (la siembra).
func seed_of(crop: String) -> float:
	return float(seeds.get(crop, 0.0))

## Se siembra: gasta semilla (lo que haya, sin bajar de 0). Devuelve lo que se gastó.
func take_seed(crop: String, n: float) -> float:
	var got := minf(maxf(n, 0.0), seed_of(crop))
	seeds[crop] = seed_of(crop) - got
	return got

## La granja aparta semilla de la cosecha.
func add_seed(crop: String, n: float) -> void:
	if PeopleBalance.CROPS.has(crop) and n > 0.0: seeds[crop] = seed_of(crop) + n

## Se gastó `n` de `kind` sin que salga otra cosa a una pila (11e: la sal que se guarda en el saladero).
func consumed(kind: String, n: int) -> void:
	if n > 0: used[kind] = int(used.get(kind, 0)) + n

## Lo que se perdió al demoler una obra (DEMOLISH_REFUND < 1): gastado como siempre, y anotado aparte para que el libro
## de cuentas no lo cuente dos veces (ya lo contó cuando entró a la obra: Sites.works_in).
func consumed_in_works(kind: String, n: int) -> void:
	if n <= 0: return
	consumed(kind, n)
	works_lost[kind] = int(works_lost.get(kind, 0)) + n

func initial_total() -> int:
	var n := 0
	for p in piles: n += int(p.inicial)
	return n

func eaten_total() -> int:
	var n := 0
	for k in eaten: n += int(eaten[k])
	return n

# ── Lo que se pudre (paso 11c) ───────────────────────────────────────────────

## Pasan `hours` con este aire y esta lluvia: cada pila de comida pierde lo que le toca
## (PeopleBalance.rot_per_day). Se lleva la cuenta en fracciones por pila (`podre`) y se saca de a
## una ración entera, siempre de las libres: lo que alguien reservó no se pudre en el camino.
func rot(hours: float, air_c: float, wet: float = 0.0) -> void:
	if hours <= 0.0: return
	for i in piles.size():
		var pile: Dictionary = piles[i]
		if not is_food(pile.tipo) and not catalog(pile.tipo).has("vida"): continue   # las gavillas también (la siembra)
		var free := _loose(i)   # el piso de la receta también se pudre (8-dic): guardarlo para el queso no lo conserva
		if free <= 0:
			pile["podre"] = minf(float(pile.get("podre", 0.0)), 0.999)   # nada que se pudra ahora: no junta
			continue
		var under := PeopleBalance.HOME_ROT if pile.get("techo", false) else 1.0   # el granero (10c): bajo techo, como la despensa
		var acc: float = float(pile.get("podre", 0.0)) + PeopleBalance.rot_per_day(pile.tipo, free, air_c, 0.0 if pile.get("techo", false) else wet) * under * hours / 24.0
		var gone := 0
		while acc >= 1.0 and _loose(i) > 0:
			acc -= 1.0
			pile.n = int(pile.n) - 1
			gone += 1
		pile["podre"] = minf(acc, 0.999)
		if gone > 0:
			if is_food(pile.tipo): spoiled[pile.tipo] = int(spoiled.get(pile.tipo, 0)) + gone
			else: spoiled_items[pile.tipo] = int(spoiled_items.get(pile.tipo, 0)) + gone
			_rot_news[pile.tipo] = int(_rot_news.get(pile.tipo, 0)) + gone
			changed.emit(i)

## Cuántas raciones de esta pila se pudren por día con este aire (para los paneles).
func rot_rate(pile: int, air_c: float, wet: float = 0.0) -> float:
	if pile < 0 or pile >= piles.size(): return 0.0
	if piles[pile].get("techo", false): return PeopleBalance.rot_per_day(piles[pile].tipo, _loose(pile), air_c, 0.0) * PeopleBalance.HOME_ROT
	return PeopleBalance.rot_per_day(piles[pile].tipo, _loose(pile), air_c, wet)

## Las de todas las pilas, por día.
func rot_rate_all(air_c: float, wet: float = 0.0) -> float:
	var r := 0.0
	for i in piles.size(): r += rot_rate(i, air_c, wet)
	return r

## Pasan `hours` a la intemperie con este `wet` (0 … 1: lo mayor entre lo que llueve, lo mojado y lo que nieva): lo
## que no aguanta el agua (PeopleBalance.EXPOSED) se arruina en las pilas SIN techo, de a uno entero y de lo libre,
## como lo que se pudre. Lleva la cuenta en `podre` (rot no lo usa en lo que no tiene `vida`, y ya se guarda); lo
## perdido va a `spoiled_items` (el libro lo cuenta como podrido) y a `mojadas` de la pila, para el aviso del día.
## En seco no pasa nada (10-dic, decisión del usuario).
func expose(hours: float, wet: float) -> void:
	if hours <= 0.0 or wet <= 0.0: return
	for i in piles.size():
		var pile: Dictionary = piles[i]
		if bool(pile.get("techo", false)) or not PeopleBalance.is_exposed(String(pile.tipo)): continue
		var free := _loose(i)
		if free <= 0:
			pile["podre"] = minf(float(pile.get("podre", 0.0)), 0.999)
			continue
		var acc: float = float(pile.get("podre", 0.0)) + PeopleBalance.exposed_per_day(String(pile.tipo), free, wet) * hours / 24.0
		var gone := 0
		while acc >= 1.0 and _loose(i) > 0:
			acc -= 1.0
			pile.n = int(pile.n) - 1
			gone += 1
		pile["podre"] = minf(acc, 0.999)
		if gone > 0:
			spoiled_items[pile.tipo] = int(spoiled_items.get(pile.tipo, 0)) + gone
			pile["mojadas"] = int(pile.get("mojadas", 0)) + gone
			changed.emit(i)

## Cuántas de esta pila se arruinan por día a la intemperie con este `wet` (para los paneles; 0 bajo techo).
func expose_rate(pile: int, wet: float) -> float:
	if pile < 0 or pile >= piles.size() or bool(piles[pile].get("techo", false)): return 0.0
	return PeopleBalance.exposed_per_day(String(piles[pile].tipo), _loose(pile), wet)

## Lo que se arruinó a la intemperie desde la última vez que se preguntó, por pila: [[tipo, n, obra], …] (una entrada
## por pila: el aviso sale una vez por pila y por día como mucho). Lo vacía.
func take_wet_news() -> Array:
	var out: Array = []
	for p in piles:
		var n := int(p.get("mojadas", 0))
		if n <= 0: continue
		out.append([String(p.tipo), n, int(p.get("obra", -1))])
		p.erase("mojadas")
	return out

## El aviso de lo que se arruinó a la intemperie (puro): "Se mojaron 3 tablones a la intemperie: un almacén los
## guarda." `shelter`: el edificio con techo que lo guarda ("almacén"); "" si ninguno lo guarda todavía (no se promete).
## Dónde se guarda bajo techo lo que se mojó, para el aviso (puro): el almacén, el granero o nada. Las hierbas de la
## curandera no las mueve nadie (son insumo de su taller: Storage), así que no se promete el granero (H16-10, 10-dic).
static func wet_shelter(kind: String) -> String:
	if kind == "hierbas": return ""
	if Sites.BUILDINGS.almacen.get("almacena", []).has(kind): return "almacén"
	if Sites.BUILDINGS.granero.get("almacena", []).has(kind): return "granero"
	return ""

static func wet_words(kind: String, n: int, shelter: String = "") -> String:
	if n <= 0: return ""
	var text := "Se %s %s a la intemperie" % ["mojó" if n == 1 else "mojaron", count_words(kind, n)]
	if shelter == "": return text + "."
	var fem := String(catalog(kind).get("uno", "")).begins_with("una ")
	return text + ": un %s %s%s guarda." % [shelter, "la" if fem else "lo", "" if n == 1 else "s"]

## Lo que se pudrió desde la última vez que se preguntó (para el aviso del día); lo vacía.
func take_rot_news() -> Dictionary:
	var out := _rot_news.duplicate()
	_rot_news.clear()
	return out

## Se pudrió comida fuera de las pilas (la despensa de una casa, 10a): cuenta igual.
func spoil_elsewhere(kind: String, n: int) -> void:
	if n <= 0: return
	spoiled[kind] = int(spoiled.get(kind, 0)) + n
	_rot_news[kind] = int(_rot_news.get(kind, 0)) + n

func spoiled_total() -> int:
	var n := 0
	for k in spoiled: n += int(spoiled[k])
	return n

## Cómo se dice una cantidad de algo (puro): "un pescado", "5 pescados frescos", "3 troncos".
static func count_words(kind: String, n: int) -> String:
	var info: Dictionary = catalog(kind)
	if n == 1: return String(info.get("uno", "1 " + String(info.get("nombre", kind))))
	return "%d %s" % [n, String(info.get("varios", info.get("nombre", kind)))]

## El aviso de lo que se pudrió (puro): "Se pudrieron 5 pescados frescos y 2 bayas." ("" si nada).
static func rot_words(news: Dictionary) -> String:
	var parts: PackedStringArray = []
	var n := 0
	for k in news:
		if int(news[k]) <= 0: continue
		n += int(news[k])
		parts.append(count_words(k, int(news[k])))
	if parts.is_empty(): return ""
	var list := parts[0] if parts.size() == 1 else ", ".join(parts.slice(0, parts.size() - 1)) + " y " + parts[parts.size() - 1]
	return "Se %s %s." % ["pudrió" if n == 1 else "pudrieron", list]

## El aviso para los que no tienen casa (puro, 10a): la comida guardada es de cada casa, así que
## con las pilas por acabarse los de las carpas pasan hambre aunque las despensas estén llenas.
static func camp_warning(days_piles: float, campers: int, stored: int) -> String:
	if campers <= 0 or days_piles >= 1.5 or stored <= 0: return ""
	return "Las pilas se están acabando: %s al raso no %s de las despensas de las casas." % ["los %d que duermen" % campers if campers > 1 else "el que duerme", "comen" if campers > 1 else "come"]

## Para cuántos días alcanza lo que queda, con `people` personas (puro: comidas por día de las
## cuentas de PeopleBalance). `stored`: lo que hay en las despensas de las casas (10a).
func days_left(people: int, stored: int = 0) -> float:
	if people <= 0: return INF
	var per_day := PeopleBalance.SATIETY_PER_HOUR * 24.0 / 37.0   # una ración sacia ~37 en promedio
	return float(total() + stored) / (per_day * people)   # con la reserva: sin otra cosa, también se come (FoodReserve)

## El aviso del día (puro): "" si alcanza para más de tres días; si no, cuánto queda; y cuando
## se acaba, que se acabó (conseguir comida llega con el paso 9: recolectar, cazar, pescar).
func warning(people: int, stored: int = 0) -> String:
	if piles.is_empty() or people <= 0: return ""
	if total() + stored == 0: return "Se acabó lo que se salvó del naufragio: ya no queda nada para comer."
	var d := days_left(people, stored)
	if d >= 3.0: return ""
	return "Queda comida para %s: %d raciones." % ["menos de un día" if d < 1.0 else ("un día" if roundi(d) <= 1 else "unos %d días" % roundi(d)), total() + stored]   # no "unos 1 días" (10-dic)

# ── Guardar y cargar (sección "provisiones") ─────────────────────────────────

func save_state() -> Dictionary:
	return {"pilas": piles.map(func(p): return {"tipo": p.tipo, "n": p.n, "obra": p.get("obra", -1), "podre": snappedf(float(p.get("podre", 0.0)), 0.0001), "mojadas": int(p.get("mojadas", 0))}),
		"comido": eaten.duplicate(), "cosechado": produced.duplicate(), "usado": used.duplicate(), "perdido_obras": works_lost.duplicate(), "podrido": spoiled.duplicate(), "podrido_hoy": _rot_news.duplicate(),
		"semillas": seeds.duplicate(), "podrido_cosas": spoiled_items.duplicate(), "equipo_naufragio": gear_stash.duplicate(), "sueltos": loose.duplicate()}

func load_state(d: Dictionary) -> void:
	_held.clear()
	_held_n.clear()
	for i in _reserved.size(): _reserved[i] = 0
	var saved = d.get("pilas", [])
	if saved is Array:
		for i in saved.size():
			var sp = saved[i]
			if not sp is Dictionary: continue
			# Las del campamento van por su lugar en la lista; las de un depósito, por su obra (los
			# depósitos pueden terminarse en otro orden que el de la lista de obras)
			var owner := SaveGame.whole(sp, "obra", -1)
			var at := -1
			if owner < 0:
				at = i if i < piles.size() and int(piles[i].get("obra", -1)) < 0 else -1
			else:
				for j in piles.size():
					if int(piles[j].get("obra", -1)) == owner and piles[j].tipo == SaveGame.text(sp, "tipo"): at = j
			if at >= 0 and SaveGame.text(sp, "tipo") == piles[at].tipo:
				piles[at].n = clampi(SaveGame.whole(sp, "n", piles[at].n), 0, 100000)
				var acc = sp.get("podre", 0.0)
				piles[at]["podre"] = clampf(float(acc), 0.0, 0.999) if (acc is float or acc is int) else 0.0
				var wet_n := clampi(SaveGame.whole(sp, "mojadas", 0), 0, 100000)   # lo arruinado a la intemperie que el aviso del día todavía no dijo (10-dic)
				if wet_n > 0: piles[at]["mojadas"] = wet_n
				else: piles[at].erase("mojadas")
	eaten.clear()
	var e = d.get("comido", {})
	if e is Dictionary:
		for k in e:
			if PeopleBalance.FOODS.has(k): eaten[k] = maxi(int(e[k]), 0)
	produced.clear()
	var pr = d.get("cosechado", {})
	if pr is Dictionary:
		for k in pr:
			if not catalog(k).is_empty(): produced[k] = maxi(int(pr[k]), 0)
	spoiled_items.clear()
	var si = d.get("podrido_cosas", {})
	if si is Dictionary:
		for k in si:
			if PeopleBalance.ITEMS.has(k): spoiled_items[k] = maxi(int(si[k]), 0)
	gear_stash = PeopleBalance.SHIPWRECK_GEAR.duplicate()   # las partidas de antes de la arquería (7-dic) los tienen todavía en los baúles
	var gs = d.get("equipo_naufragio", null)
	if gs is Dictionary:
		for k in gear_stash: gear_stash[k] = maxi(int(gs.get(k, 0)), 0)
	if d.has("semillas"):   # las partidas de antes de la siembra arrancan con las del naufragio
		seeds.clear()
		var sd = d.get("semillas", {})
		if sd is Dictionary:
			for k in sd:
				if PeopleBalance.CROPS.has(k): seeds[k] = maxf(float(sd[k]), 0.0)
	used.clear()
	var us = d.get("usado", {})
	if us is Dictionary:
		for k in us:
			if not catalog(k).is_empty(): used[k] = maxi(int(us[k]), 0)
	works_lost.clear()
	var wl = d.get("perdido_obras", {})
	if wl is Dictionary:
		for k in wl:
			if not catalog(k).is_empty(): works_lost[k] = mini(maxi(int(wl[k]), 0), int(used.get(k, 0)))
	spoiled.clear()
	_rot_news.clear()
	var sp_ = d.get("podrido", {})
	if sp_ is Dictionary:
		for k in sp_:
			if PeopleBalance.FOODS.has(k): spoiled[k] = maxi(int(sp_[k]), 0)
	var today = d.get("podrido_hoy", {})
	if today is Dictionary:
		for k in today:
			if not catalog(k).is_empty(): _rot_news[k] = maxi(int(today[k]), 0)   # también las gavillas (fase 4 de Gemini, 8-dic)
	loose.clear()
	var lo = d.get("sueltos", {})
	if lo is Dictionary:
		for k in lo: keep_loose(String(k), clampi(SaveGame.whole(lo, String(k), 0), 0, 100000))
	for i in piles.size(): take_loose_into(i)   # con la obra de su tipo que la partida ya tenía
	for i in piles.size(): changed.emit(i)
