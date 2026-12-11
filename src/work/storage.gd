class_name Storage
extends RefCounted
## El almacén y el granero con su gente (docs/ALDEANOS.md 5.35; como Manor Lords, investigado en 5.34): cada
## uno guarda una lista de cosas (`almacena` en Sites.BUILDINGS) en una pila por cosa, hasta `tope` en total, y
## su gente sale a buscarlas a las pilas de los talleres y las trae: el que produce no deja su puesto. Puro con
## los datos (Stocks y Sites), para el Decider, la ficha y las pruebas.
##
## No se lleva:
##   - lo de otro almacén o granero (no se pasan cosas entre ellos: si no, iban y venían);
##   - lo que queda a menos de MIN_M de su pila (no vale el viaje);
##   - el insumo que tiene al lado un taller terminado que lo usa (a menos de INPUT_NEAR_M): la piel junto a la
##     curtiduría, la tela junto al sastre. Así no se deshace lo de poner cada taller junto a su insumo (5.28).
## Lo que ya viene en camino cuenta para el lugar que queda (Sites.store_coming), así dos no traen lo mismo.

const CAP: int = 200              ## lo que entra en cada uno si su edificio no dice otra cosa (Manor Lords: 250)
const MIN_M: float = 10.0         ## más cerca que esto de su pila, no se trae
## Más lejos que esto de su pila, tampoco: como en Manor Lords, el almacén se pone cerca de lo que se produce. La ficha
## de la obra lo dice. Lo que se pudre, PERISH_HAUL_M (la auditoría del 7-dic: la despensera iba con la carretilla al
## pescado de la costa, a 130 m, tardaba cinco horas, la sed le cortaba la vuelta y terminó con el hambre en 0); lo
## que dura, más: traer la leña de una leñera lejana cerca de las casas es para lo que está el almacén (con 80 m la
## panadería se quedó sin leña y el aserradero sin troncos). También es lo más lejos que un taller va a buscar lo
## que necesita (Decider.near_pile). PROPUESTOS
const HAUL_MAX_M: float = 130.0
const PERISH_HAUL_M: float = 80.0
## Lo del campamento (las pilas del naufragio) va a un almacén o granero que quede a menos de esto del campamento o
## de una casa, que es donde come la gente (en la mudanza, el granero de la aldea nueva trae las provisiones), y
## solo hasta CAMP_FILL de su tope: el resto queda para lo que se produce (la auditoría del 7-dic: el granero que
## se puso al lado de la recolectora se llenó con 196 galletas del campamento y no le entraba nada más). PROPUESTO
const CAMP_HAUL_M: float = 30.0
const HOME_NEAR_M: float = 45.0   ## o a menos de esto de una casa: el granero del barrio (la mudanza)
const CAMP_FILL: float = 0.75
const INPUT_NEAR_M: float = 30.0  ## el insumo a menos de esto de un taller que lo usa, se queda
const CARRY: int = 6              ## lo que lleva a mano el del almacén o el del granero (como el viaje al granero, 10c)
## Lo que se pudre en menos días que esto, afuera, se trae primero (la auditoría del cazador, 6-dic: la carne de la
## cabaña se pudrió de 24 a 6 mientras los despenseros traían galleta del campamento, que dura 240 días)
const PERISH_DAYS: float = 10.0
const PERISH_MIN: int = 3         ## con menos que esto en la pila, no vale apurarse

## La mejora del granero y el almacén (la tanda de almacenes, 10-dic; como el granero grande y el almacén grande de
## Manor Lords): se hace desde su ficha y el tope pasa de `tope` a BIG_CAP. El modelo es el mismo (el arte, pendiente).
## PROPUESTOS: los decide el usuario.
const BIG_CAP: int = 400
const UPGRADE_COST := {"granero": {"tablones": 6, "piedra": 4}, "almacen": {"tablones": 8, "piedra": 4}}
const UPGRADE_SECONDS: float = 80.0

## ¿Es un almacén o un granero? (cualquier estado; también el depósito con su gente, la tanda de almacenes)
static func is_store(s: Dictionary) -> bool:
	return not s.is_empty() and Sites.BUILDINGS.has(String(s.get("tipo", ""))) and Sites.BUILDINGS[s.tipo].has("almacena")

## Qué puede guardar (puro): toda su lista, prendido o no.
static func kinds_of(s: Dictionary) -> Array:
	return Sites.BUILDINGS[s.tipo].get("almacena", []) if is_store(s) else []

## ¿Guarda `kind` ahora? (puro; la tanda de almacenes, como las casillas de Manor Lords y Farthest Frontier): está
## en su lista y el jugador no lo apagó (`no_guarda` del lugar). Lo apagado no se trae ni se deja ahí; lo que ya
## estaba se queda y se saca como siempre.
static func accepts(s: Dictionary, kind: String) -> bool:
	return kind in kinds_of(s) and not (kind in (s.get("no_guarda", []) as Array))

## Lo que el jugador apagó (puro), en el orden de su lista.
static func off_kinds(s: Dictionary) -> Array:
	return kinds_of(s).filter(func(k): return not accepts(s, String(k)))

## Cuánto entra en total (puro). 0: sin tope (el depósito, como siempre). El granero y el almacén mejorados, BIG_CAP.
static func cap_of(s: Dictionary) -> int:
	if not is_store(s): return 0
	var base := int(Sites.BUILDINGS[s.tipo].get("tope", CAP))
	return BIG_CAP if base > 0 and is_big(s) else base

## ¿Se puede mejorar? (puro): el granero y el almacén, hasta grande.
static func can_grow(s: Dictionary) -> bool:
	return is_store(s) and UPGRADE_COST.has(String(s.tipo))

## ¿Ya está mejorado? (puro)
static func is_big(s: Dictionary) -> bool:
	return can_grow(s) and int(s.get("nivel", 1)) >= 2

## Hasta dónde va a buscar su gente (puro, la tanda de almacenes: el círculo de la ficha y de la herramienta de
## construir): [HAUL_MAX_M] y, el granero, también [PERISH_HAUL_M] (lo que se pudre, más cerca). [] si no es uno.
static func reach_of(tipo: String) -> Array:
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	if not info.has("almacena"): return []
	return [HAUL_MAX_M, PERISH_HAUL_M] if bool(info.get("granero", false)) else [HAUL_MAX_M]

## Los almacenes y graneros (de cualquier estado): id → true.
static func ids_of(sites: Sites) -> Dictionary:
	var out := {}
	if sites == null: return out
	for s in sites.sites:
		if is_store(s): out[int(s.id)] = true
	return out

## Las pilas del almacén `id`: tipo → índice.
static func piles_of(stocks: Stocks, id: int) -> Dictionary:
	var out := {}
	if stocks == null: return out
	for i in stocks.piles.size():
		if int(stocks.piles[i].get("obra", -1)) == id: out[String(stocks.piles[i].tipo)] = i
	return out

## Lo guardado en el almacén `id` (todas sus pilas).
static func stored(stocks: Stocks, id: int) -> int:
	var n := 0
	if stocks == null: return n
	for i in stocks.piles.size():
		if int(stocks.piles[i].get("obra", -1)) == id: n += int(stocks.piles[i].n)
	return n

## El lugar que le queda: el tope menos lo guardado y lo que ya viene en camino (de todas las cosas). Sin tope (el
## depósito), NO_CAP_ROOM.
const NO_CAP_ROOM: int = 1000000
static func room(s: Dictionary, stocks: Stocks, sites: Sites) -> int:
	if not is_store(s): return 0
	if cap_of(s) <= 0: return NO_CAP_ROOM
	return cap_of(s) - stored(stocks, int(s.id)) - (sites.store_coming(int(s.id)) if sites else 0)

## Dónde están los talleres terminados que usan cada cosa como insumo: tipo → [lugares]. La receta
## (`taller.de` y la leña del horno, `taller.con`), el curtidor (la piel) y el saladero (`sala`).
static func input_users(sites: Sites) -> Dictionary:
	var out := {}
	if sites == null: return out
	for s in sites.sites:
		if String(s.get("estado", "")) != "lista": continue
		for k in inputs_of(s):
			if not out.has(k): out[k] = []
			out[k].append(s.pos)
	return out

## Lo que usa como insumo un edificio (puro): sus recetas (la elegida en la ficha, 10-dic), la piel del curtidor, la leña
## de la carbonera, lo del saladero y (la tanda de almacenes) la gavilla de la granja, lo que comen los animales, las hierbas de la
## curandera, los troncos de la leñera y los arcos y las flechas del cazador y del vigía.
static func inputs_of(s: Dictionary) -> Array:
	var info: Dictionary = Sites.BUILDINGS.get(String(s.get("tipo", "")), {})
	var kinds: Array = []
	for rc in Crafts.chosen(s):   # las recetas que hace (el ahumadero: carne y pescado fresco; o la elegida en la ficha)
		kinds.append(String(rc.get("de", "")))
		kinds.append(String(rc.get("con", "")))
	if info.get("curte", false): kinds.append("piel")
	if info.get("carbonera", false): kinds.append("leña")   # la carbonera (7-dic): la leña de al lado es para el montículo
	if info.has("sala"):
		kinds.append(String(info.sala.get("de", "")))
		kinds.append(String(info.sala.get("con", "")))
	if info.get("granja", false): kinds.append("gavilla")
	if info.get("cura", false): kinds.append("hierbas")
	if info.get("secadero", false): kinds.append("pescado_fresco")   # 10-dic, Drying
	if info.has("convierte"): kinds.append(String((info.convierte as Dictionary).get("de", "")))
	if info.has("animales"): kinds.append(String((info.animales as Dictionary).get("come", "")))
	if info.get("caza", false) or info.get("vigia", false):
		kinds.append("arco")
		kinds.append("flechas")
	return kinds.filter(func(k): return String(k) != "")

## ¿Lo que está en `at` es el insumo de un taller de al lado? (puro)
static func next_to_user(at: Vector3, users: Array) -> bool:
	for u in users:
		if Vector2(at.x - (u as Vector3).x, at.z - (u as Vector3).z).length() < INPUT_NEAR_M: return true
	return false

## Qué tan apurado es traer la pila (puro): lo que se pudre rápido y está al aire primero, el que más rápido se
## pudre antes (pescado fresco 9, carne 8, bayas 5, pan 3); lo que dura, o ya está bajo techo, 0.
static func urgency(pile: Dictionary) -> float:
	if bool(pile.get("techo", false)): return 0.0
	var life := float(Stocks.catalog(String(pile.tipo)).get("vida", INF))
	return PERISH_DAYS + 1.0 - life if life <= PERISH_DAYS else 0.0

## El próximo viaje del que trabaja en el almacén `s`, o {} si no hay:
## {almacen, origen, destino, tipo, n, libres, lugar}. `load`: cuánto lleva (a mano o con la carretilla).
## Primero lo que se pudre
## (urgency, con al menos PERISH_MIN en la pila); después la pila más cargada (hasta lo que lleva: con dos
## llenas, la más cerca) y, si empatan, la más cerca.
static func next_haul(s: Dictionary, stocks: Stocks, sites: Sites, load: int = CARRY) -> Dictionary:
	if not is_store(s) or String(s.get("estado", "")) != "lista" or stocks == null: return {}
	var left := room(s, stocks, sites)
	if left <= 0: return {}
	var mine := piles_of(stocks, int(s.id))
	var stores := _not_from(sites)
	var users := input_users(sites)
	# Lo del campamento, hasta CAMP_FILL contando lo que ya viene en camino (fase 5 de Gemini, 8-dic: dos despenseros con
	# carretilla lo pasaban, 148 + 24 + 24 = 196 de 200)
	var camp_left := int(float(cap_of(s)) * CAMP_FILL) - stored(stocks, int(s.id)) - (sites.store_coming(int(s.id)) if sites else 0)
	var camp_ok := serves_people(s, stocks, sites) and camp_left > 0
	var best := {}
	var best_key := Vector3(-INF, -INF, 0.0)
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if _skip(s, pile, mine, stores, users, stocks) != "": continue
		if int(pile.get("obra", -1)) < 0 and not camp_ok: continue   # lo del campamento: solo cerca de donde se come, y hasta CAMP_FILL
		var free := stocks.free_of(i)
		if free <= 0: continue
		var kind := String(pile.tipo)
		var dst: Dictionary = stocks.piles[int(mine[kind])]
		var d := Vector2(pile.uso.x - dst.uso.x, pile.uso.z - dst.uso.z).length()
		var key := Vector3(urgency(pile) if free >= PERISH_MIN else 0.0, float(mini(free, load)), -d)
		if key.x < best_key.x or (key.x == best_key.x and (key.y < best_key.y or (key.y == best_key.y and key.z <= best_key.z))): continue
		best_key = key
		var top := mini(left, camp_left) if int(pile.get("obra", -1)) < 0 else left   # lo del campamento, hasta CAMP_FILL
		best = {"almacen": int(s.id), "origen": i, "destino": int(mine[kind]), "tipo": kind, "n": mini(mini(load, free), top), "libres": free, "lugar": top}
	return best

## Por qué la gente del almacén `s` no se llevaría la pila `i` ("" si se la lleva): la regla de next_haul, sin el
## tope. "no la guarda", "otro almacén" (no se pasan cosas entre ellos), "al lado"
## (a menos de MIN_M de su pila, salvo lo que se pudre al aire), "lejos" (a más de HAUL_MAX_M) o "insumo" (la usa
## un taller terminado a menos de INPUT_NEAR_M). Lo del campamento tiene además su regla (serves_people, CAMP_FILL). La ficha del
## taller lo dice con esto (5.36, el revisor: antes decía que se llevaban la piel que la curtiduría de al lado usa).
static func skip_why(s: Dictionary, stocks: Stocks, sites: Sites, i: int) -> String:
	if not is_store(s) or stocks == null or i < 0 or i >= stocks.piles.size(): return "no la guarda"
	return _skip(s, stocks.piles[i], piles_of(stocks, int(s.id)), _not_from(sites), input_users(sites), stocks)

## De dónde no se lleva nada (id → true): los otros almacenes y graneros, y los puestos del mercado (5.51: su ropa es
## para la gente). La misma lista para next_haul, skip_why y wait_why (fase 5 de Gemini, 8-dic: los dos avisos no
## sacaban los puestos y recomendaban otro almacén para la ropa del de paños).
static func _not_from(sites: Sites) -> Dictionary:
	var out := ids_of(sites)
	if sites:
		for x in sites.sites: if x.has("rubro"): out[int(x.id)] = true
	return out

static func _skip(store: Dictionary, pile: Dictionary, mine: Dictionary, stores: Dictionary, users: Dictionary, stocks: Stocks) -> String:
	var kind := String(pile.tipo)
	if not mine.has(kind): return "no la guarda"
	if not accepts(store, kind): return "apagado"   # el jugador lo apagó en la ficha (la tanda de almacenes)
	if stores.has(int(pile.get("obra", -1))): return "otro almacén"
	var dst: Dictionary = stocks.piles[int(mine[kind])]
	var d := Vector2(pile.uso.x - dst.uso.x, pile.uso.z - dst.uso.z).length()
	if d < MIN_M and urgency(pile) <= 0.0: return "al lado"   # lo que se pudre al aire, igual: bajo techo dura el doble (7-dic)
	if d > (PERISH_HAUL_M if urgency(pile) > 0.0 else HAUL_MAX_M) and int(pile.get("obra", -1)) >= 0: return "lejos"   # lo de una obra; las provisiones del campamento se mudan (la aldea nueva: sonda_mudanza)
	if next_to_user(pile.uso, users.get(kind, [])): return "insumo"
	return ""

## ¿El almacén `s` queda donde come la gente? A menos de CAMP_HAUL_M del campamento (sus pilas) o de HOME_NEAR_M de
## una casa terminada (puro con los datos): ahí sí vale traer lo del campamento.
static func serves_people(s: Dictionary, stocks: Stocks, sites: Sites) -> bool:
	for p in stocks.piles:
		if int(p.get("obra", -1)) < 0 and Vector2(p.uso.x - s.pos.x, p.uso.z - s.pos.z).length() <= CAMP_HAUL_M: return true
	if sites:
		for h in sites.sites:
			if Sites.is_home(h) and String(h.estado) == "lista" and Vector2(h.pos.x - s.pos.x, h.pos.z - s.pos.z).length() <= HOME_NEAR_M: return true
	return false

## Por qué no tiene qué hacer (puro con los datos): lleno, o nada que traer ("" si hay qué traer).
static func wait_why(s: Dictionary, stocks: Stocks, sites: Sites) -> String:
	if not is_store(s): return ""
	if room(s, stocks, sites) <= 0: return "está lleno (%d de %d)" % [stored(stocks, int(s.id)), cap_of(s)]
	if off_kinds(s).size() == kinds_of(s).size(): return "tiene todo apagado: prendé en la grilla lo que tiene que guardar"
	if not next_haul(s, stocks, sites).is_empty(): return ""
	var mine := piles_of(stocks, int(s.id))
	var stores := _not_from(sites)
	var users := input_users(sites)
	for i in stocks.piles.size():   # lo que traería, pero queda a más de HAUL_MAX_M (7-dic)
		if stocks.free_of(i) > 0 and _skip(s, stocks.piles[i], mine, stores, users, stocks) == "lejos":
			return "lo que hay queda lejos (a más de %d m, o %d lo que se pudre): hacé otro %s cerca de donde se produce" % [roundi(HAUL_MAX_M), roundi(PERISH_HAUL_M), _word(s)]
	return "no hay troncos ni piedra que traer de los puestos" if String(s.tipo) == "deposito" else "no hay nada que traer de los talleres"

static func _word(s: Dictionary) -> String:
	return String(Sites.BUILDINGS.get(String(s.get("tipo", "")), {}).get("nombre", "almacén"))

## Los avisos (puro, 5.35; los de la referencia de la interfaz): lleno, o sin su gente.
static func full_text(s: Dictionary) -> String:
	match String(s.get("tipo", "")):
		"almacen": return "El almacén está lleno: hacé otro."
		"deposito": return "El depósito está lleno: hacé otro."
	return "El granero está lleno: hacé otro."
static func no_keepers_text(s: Dictionary) -> String:
	match String(s.get("tipo", "")):
		"almacen": return "El almacén no tiene almaceneros: nadie trae nada de los talleres. Sumá gente con el +."
		"deposito": return "El depósito no tiene acopiadores: nadie trae los troncos ni la piedra de los puestos. Sumá gente con el +."
	return "El granero no tiene despenseros: nadie le trae comida. Sumá gente con el +."
