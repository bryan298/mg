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

## La receta de un tipo de edificio ({} si no es taller).
static func recipe(tipo: String) -> Dictionary:
	return Sites.BUILDINGS.get(tipo, {}).get("taller", {})

## ¿Es un taller?
static func is_craft(tipo: String) -> bool:
	return not recipe(tipo).is_empty()

## ¿Pide algo? (la cantera y el barrero, no)
static func needs_input(r: Dictionary) -> bool:
	return String(r.get("de", "")) != ""

## Por qué espera el que trabaja ahí (puro): "" si puede trabajar. `src_free`: lo que hay libre en la pila
## más cerca de lo que pide; `own`: lo que ya hay en la pila del taller.
static func wait_why(r: Dictionary, src_free: int, own: int) -> String:
	if r.is_empty(): return "no es un taller"
	if own >= FULL: return "su pila está llena (%d): espera que se lleven" % own
	if needs_input(r) and src_free < int(r.get("n_de", 1)):
		var de := String(r.de)
		var info: Dictionary = PeopleBalance.FOODS.get(de, PeopleBalance.ITEMS.get(de, {}))
		return "no hay %s en las pilas" % String(info.get("nombre", de))
	return ""

## Lo que da una tanda (puro): {kind: n} de lo que entra (vacío si no pide) y lo que sale.
static func batch(r: Dictionary) -> Dictionary:
	var out := {"sale": {String(r.get("a", "")): int(r.get("n_a", 1))}, "entra": {}}
	if needs_input(r): out.entra = {String(r.de): int(r.get("n_de", 1))}
	return out

## Todos los tipos de taller (en el orden del catálogo).
static func kinds() -> Array:
	return Sites.BUILDINGS.keys().filter(func(t): return is_craft(String(t)))
