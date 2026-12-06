class_name Crafts
extends RefCounted
## Los talleres (docs/ALDEANOS.md 5.23, pedido del usuario el 6-dic: "el pan, la ropa de lino, la casa que
## crece, el calzado, el aserradero, el horno de tejas y la cantera"). Como en Farthest Frontier y Manor
## Lords, cada taller convierte una cosa en otra con un trabajador: el molino el grano en harina, la
## panadería la harina en pan, el telar el lino en tela, la sastrería la tela en ropa, la zapatería la piel
## en zapatos, el aserradero el tronco en tablones y el horno la arcilla en tejas. La cantera y el
## barrero no piden nada: sacan piedra y arcilla. La receta es un dato del edificio (`Sites.BUILDINGS[tipo]
## .taller`: {de, n_de, a, n_a, s, que, va}); esto es lo puro (con pruebas): qué pide, qué da, por qué espera.

const FULL: int = 24     ## con esto en su pila, el taller para (como la meta de los otros oficios: no se hace de más)
const FUEL_CAP: int = 6  ## los atados de leña que entran en el horno (la panadería, el horno de tejas)
const FUEL_TRIP: int = 3 ## los que trae de una vez
const ROCKS_M: float = 35.0   ## la cantera va donde hay rocas a menos de esto (Farthest Frontier: sobre un yacimiento)
const SHORE_M: float = 22.0   ## el barrero, a menos de esto de la orilla de un lago (el barro está en el agua dulce)

## La receta de un tipo de edificio ({} si no es taller).
static func recipe(tipo: String) -> Dictionary:
	return Sites.BUILDINGS.get(tipo, {}).get("taller", {})

## ¿Es un taller?
static func is_craft(tipo: String) -> bool:
	return not recipe(tipo).is_empty()

## ¿Pide algo? (la cantera y el barrero, no)
static func needs_input(r: Dictionary) -> bool:
	return String(r.get("de", "")) != ""

## ¿Gasta leña? (el horno de la panadería y el de tejas)
static func needs_fuel(r: Dictionary) -> bool:
	return String(r.get("con", "")) != ""

## ¿Le falta leña adentro para la próxima tanda? (puro) `stored`: la que tiene guardada.
static func short_of_fuel(r: Dictionary, stored: int) -> bool:
	return needs_fuel(r) and stored < int(r.get("n_con", 1))

## Por qué espera el que trabaja ahí (puro): "" si puede trabajar. `src_free`: lo que hay libre en la pila
## más cerca de lo que pide; `own`: lo que ya hay en la pila del taller; `stored`: la leña guardada en el
## horno; `fuel_free`: la que hay libre en las pilas.
static func wait_why(r: Dictionary, src_free: int, own: int, stored: int = 0, fuel_free: int = 0) -> String:
	if r.is_empty(): return "no es un taller"
	if own >= FULL: return "su pila está llena (%d): espera que se lleven" % own
	if needs_input(r) and src_free < int(r.get("n_de", 1)):
		var de := String(r.de)
		var info: Dictionary = PeopleBalance.FOODS.get(de, PeopleBalance.ITEMS.get(de, {}))
		return "no hay %s en las pilas" % String(info.get("nombre", de))
	if short_of_fuel(r, stored) and fuel_free <= 0: return "no hay leña para el horno"
	return ""

## Por qué no se puede poner ahí (puro con lo que se le pasa): la cantera, sin rocas cerca; el barrero, lejos
## de un lago. `rocks`: cuántas rocas en pie hay a ROCKS_M; `shore`: si hay orilla de lago a SHORE_M.
static func place_why(tipo: String, rocks: int, shore: bool) -> String:
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	if bool(info.get("rocas", false)) and rocks <= 0: return "sin rocas cerca: la cantera va junto a las rocas"
	if bool(info.get("orilla", false)) and not shore: return "lejos del agua dulce: el barro está a la orilla de un lago"
	return ""

## Lo que da una tanda (puro): {kind: n} de lo que entra (vacío si no pide) y lo que sale.
static func batch(r: Dictionary) -> Dictionary:
	var out := {"sale": {String(r.get("a", "")): int(r.get("n_a", 1))}, "entra": {}}
	if needs_input(r): out.entra = {String(r.de): int(r.get("n_de", 1))}
	return out

## Todos los tipos de taller (en el orden del catálogo).
static func kinds() -> Array:
	return Sites.BUILDINGS.keys().filter(func(t): return is_craft(String(t)))
