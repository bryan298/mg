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
