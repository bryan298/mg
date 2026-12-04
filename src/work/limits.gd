class_name Limits
extends RefCounted
## Las metas por edificio (paso 10·1, como los límites de producción de Farthest Frontier; decidido
## con el usuario el 4-dic, docs/ALDEANOS.md 5.13 y 5.15): un edificio que produce para al llegar
## al máximo ("Parar en") y vuelve a trabajar cuando lo que hay baja del mínimo ("Volver bajo").
## Lo que cuenta es lo de su producto en toda la aldea: las pilas y las despensas de las casas.
## Mientras está parado, su gente espera en su puesto (como la leñera con su meta). Con "Parar y
## volver solo" apagado, trabaja siempre. Puro: Sites guarda el estado y lo revisa.

## Los que tienen meta: los oficios que juntan o hacen algo que se guarda. La leñera tiene la suya
## (Sites.firewood_goal, paso 11) y la granja sigue a la estación.
const KINDS := ["pescador", "recolectora", "salina", "saladero", "lenador"]
## Lo que se sugiere al prenderla: [parar en, volver bajo].
const DEFAULT := {"pescador": [40, 20], "recolectora": [40, 20], "salina": [30, 15], "saladero": [60, 30], "lenador": [40, 20]}
const STEP: int = 5       ## de a cuánto cambian − y +
const MAX: int = 400      ## el tope más alto que se puede pedir

static func has_limit(tipo: String) -> bool:
	return tipo in KINDS

## Lo que produce (lo que se cuenta): lo de su primera pila (Sites.BUILDINGS[...].pilas).
static func product_of(tipo: String) -> String:
	if not has_limit(tipo): return ""
	var piles: Array = Sites.BUILDINGS[tipo].get("pilas", [])
	return String(piles[0][0]) if not piles.is_empty() else ""

## La meta de un edificio (puro): {on, tope, minimo}; si no se fijó nada, apagada con lo sugerido.
static func of(s: Dictionary) -> Dictionary:
	var tipo := String(s.get("tipo", ""))
	var d: Array = DEFAULT.get(tipo, [40, 20])
	var lim: Dictionary = s.get("limite", {})
	return {"on": bool(lim.get("on", false)), "tope": int(lim.get("tope", d[0])), "minimo": int(lim.get("minimo", d[1]))}

## El par ordenado y dentro de lo posible (puro): el mínimo de 1 (con 0 no volvería nunca: no puede
## haber menos de nada; con 1, vuelve al vaciarse) y el tope por lo menos STEP más arriba (con un
## margen de 1, cada vecino que saca para su despensa lo hacía arrancar y parar: el revisor).
static func clamp_pair(tope: int, minimo: int) -> Array:
	var t := clampi(tope, 1 + STEP, MAX)
	return [t, clampi(minimo, 1, t - STEP)]

## ¿Queda parado? (puro) El que trabaja para al llegar al tope; el parado vuelve recién debajo del
## mínimo (el margen evita que arranque y pare con cada pescado: el "volver bajo" de Farthest Frontier).
static func stays_stopped(have: float, tope: int, minimo: int, stopped: bool) -> bool:
	if stopped: return have >= float(minimo)
	return have >= float(tope)

## Por qué espera su gente (el porqué de la carta del aldeano).
static func wait_why(have: float, lim: Dictionary, tipo: String) -> String:
	return "hay %d %s: para hasta que baje de %d" % [int(have), product_name(tipo), int(lim.minimo)]

## Los avisos (puro): cuando para y cuando vuelve.
static func stop_text(tipo: String, have: float) -> String:
	var who := Sites.named(tipo)
	return "%s%s paró: hay %d %s guardados." % [who.substr(0, 1).to_upper(), who.substr(1), int(have), product_name(tipo)]

## El producto dicho en plural ("pescados frescos", "troncos", "sacos de sal").
static func product_name(tipo: String) -> String:
	var kind := product_of(tipo)
	var c := Stocks.catalog(kind)
	return String(c.get("varios", c.get("nombre", kind)))
