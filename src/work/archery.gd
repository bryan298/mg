class_name Archery
extends RefCounted
## Los arcos y las flechas (7-dic, pedido del usuario; investigación en docs/investigacion/defensa_ff.md; referencia
## docs/referencias/defensa/arqueria_1.jpg). Como en Farthest Frontier: el flechero (acá, la arquería) los hace de
## madera (18 flechas por tronco, como el de Farthest Frontier desde la 0.7.6), y el cazador los va a buscar a una pila
## antes de salir: el arco (que se gasta) y unas 10 flechas (los jugadores de Farthest Frontier cuentan que llevan unas
## 10 y gastan unas 2 por presa). Cada tiro gasta una flecha. Sin arco, o sin flechas y sin de dónde sacar, no caza y
## dice por qué (lo cazado que espera lo trae igual: eso no pide tirar). Del naufragio vienen 2 arcos y 24 flechas
## (PeopleBalance.ITEMS: el primer cazador no espera). La torre de vigía usa los mismos. Los números son PROPUESTOS.
##
## Lo que lleva cada uno vive en la persona: `bow_shots` (los tiros que le quedan al arco; 0: no tiene) y `arrows`.

const BOW_SHOTS: int = 120      ## los tiros que aguanta un arco (en Farthest Frontier dura 11 años de juego: acá, por uso)
const QUIVER: int = 10          ## las flechas que lleva en el carcaj
const LOW: int = 2              ## con menos, va a buscar más antes de salir (lo que gasta en una presa)
## El arco que se devuelve (H16-01): con menos de esta parte de sus tiros está gastado y se tira (devolverlo a la pila
## era arreglarlo gratis: el que lo saca lo carga entero). PROPUESTO.
const RETURN_BOW_FROM: float = 0.5

## ¿Puede tirar? (con arco y alguna flecha)
static func armed(p) -> bool:
	return int(p.bow_shots) > 0 and int(p.arrows) > 0

## Lo que le falta antes de salir (puro): {arco: bool, flechas: cuántas va a buscar (0: ninguna)}.
static func needs(p) -> Dictionary:
	var arrows := int(p.arrows)
	return {"arco": int(p.bow_shots) <= 0, "flechas": (QUIVER - arrows) if arrows < LOW else 0}

## Tira una flecha (gasta la flecha y un tiro del arco). Devuelve si pudo; con el último tiro, el arco se rompe.
static func shoot(p) -> bool:
	if not armed(p): return false
	p.arrows = int(p.arrows) - 1
	p.bow_shots = int(p.bow_shots) - 1
	return true

## Qué le pasa (puro): "" si puede salir a cazar o ir a buscar lo que le falta; si no, por qué espera.
## `bow_free`/`arrows_free`: lo libre en la pila de arcos y de flechas más cerca.
static func wait_why(p, bow_free: int, arrows_free: int) -> String:
	var need := needs(p)
	if bool(need.arco) and bow_free <= 0: return "no tiene arco: los hace la arquería"
	if int(p.arrows) <= 0 and arrows_free <= 0: return "no le quedan flechas: las hace la arquería"
	return ""

## Lo que lleva, dicho (la ficha de la persona).
static func gear_text(p) -> String:
	if int(p.bow_shots) <= 0: return "Sin arco."
	return "Arco (le quedan %d tiros) y %d %s." % [int(p.bow_shots), int(p.arrows), "flecha" if int(p.arrows) == 1 else "flechas"]

## ¿Este puesto usa arco? El cazador y el vigía de la torre (H16-01, 10-dic).
static func uses_bow(tipo: String) -> bool:
	return tipo == "cazador" or bool(Sites.BUILDINGS.get(tipo, {}).get("vigia", false))

## Devuelve a las pilas el arco y las flechas de quien ya no los usa (H16-01 de la fase 16 de Gemini, 10-dic: el cazador
## que cambiaba de oficio o se moría se quedaba con el equipo y la cabaña sin arcos; en las cuatro aldeas, ni una presa
## en los años 2 y 3). Las flechas, todas; el arco, si le quedan RETURN_BOW_FROM de sus tiros. `near`: dónde dejarlos
## (la pila de su tipo más cerca: Stocks.put_back). Devuelve [arcos, flechas] devueltos.
static func return_gear(p, stocks, near: Vector3) -> Array:
	var bows := 0
	var arrows := int(p.arrows)
	if int(p.bow_shots) >= int(ceil(float(BOW_SHOTS) * RETURN_BOW_FROM)): bows = 1
	if stocks:
		if bows > 0: stocks.put_back("arco", 1, near)
		if arrows > 0: stocks.put_back("flechas", arrows, near)
	p.bow_shots = 0
	p.arrows = 0
	return [bows, arrows]
