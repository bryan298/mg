class_name Crafts
extends RefCounted
## Los talleres (docs/ALDEANOS.md 5.23, pedido del usuario el 6-dic: "el pan, la ropa de lino, la casa que
## crece, el calzado, el aserradero, el horno de tejas y la cantera"). Como en Farthest Frontier y Manor
## Lords, cada taller convierte una cosa en otra con un trabajador: el molino el grano en harina, la
## panadería la harina en pan, el telar el lino en tela, la sastrería la tela en ropa, la zapatería la piel
## en zapatos, el aserradero el tronco en tablones y el horno la arcilla en tejas. La cantera y el
## barrero no piden nada: sacan piedra y arcilla. La receta es un dato del edificio (`Sites.BUILDINGS[tipo]
## .taller`: {de, n_de, a, n_a, s, que, va, con, n_con, fuego}); el ahumadero (7-dic) tiene dos (`recetas`: carne y
## pescado fresco; `taller` es la primera). Esto es lo puro (con pruebas): qué pide, qué da, por qué espera.

const FULL: int = 24     ## con esto en su pila, el taller para (como la meta de los otros oficios: no se hace de más)
const FUEL_CAP: int = 6  ## los atados de leña que entran en el fuego (los hornos de la panadería y de tejas, el fogón del ahumadero)
const FUEL_TRIP: int = 3 ## los que trae de una vez
const ROCKS_M: float = 35.0   ## la cantera va donde hay rocas a menos de esto (Farthest Frontier: sobre un yacimiento)
const SHORE_M: float = 22.0   ## el barrero, a menos de esto de la orilla de un lago (el barro está en el agua dulce)
## Por qué no hace queso el corral de cabras al que el jugador le eligió la leche (10-dic, Crafts.chosen)
const MILK_ONLY_WHY := "no hace queso: en su ficha está elegida la leche"

## La receta de un tipo de edificio ({} si no es taller). Con varias (`recetas`, el ahumadero), la primera.
static func recipe(tipo: String) -> Dictionary:
	return Sites.BUILDINGS.get(tipo, {}).get("taller", {})

## Todas sus recetas (puro, 7-dic): las de `recetas` (el ahumadero ahuma carne y pescado fresco, como en Farthest
## Frontier) o la única `taller`; [] si no es taller. Los demás talleres tienen una sola.
static func recipes(tipo: String) -> Array:
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	if info.has("recetas"): return info.recetas
	return [info.taller] if info.has("taller") else []

## Lo que el jugador puede elegir que haga un taller (puro; 10-dic, decisión del usuario): lo que sale de cada receta
## (`a`), si tiene dos o más (el ahumadero: carne o pescado ahumado; la arquería: flechas o arcos). El corral de cabras
## también: la leche sola (no hace queso) o el queso. [] si no hay qué elegir: ahí manda la única receta.
static func choices(tipo: String) -> Array:
	var rs := recipes(tipo)
	var out: Array = []
	if Livestock.is_pen(tipo) and rs.size() == 1:
		out.append(String(Livestock.info(tipo).get("da", "")))
	elif rs.size() < 2: return []
	for r in rs: out.append(String(r.get("a", "")))
	return out

## Las recetas que hace este taller (puro): las de lo elegido (`receta` del edificio: lo que sale); vacío o algo que
## ya no existe, todas (automático, como hasta el 10-dic). El corral de cabras con "leche": ninguna, solo ordeña.
static func chosen(site: Dictionary) -> Array:
	var tipo := String(site.get("tipo", ""))
	var want := String(site.get("receta", ""))
	var rs := recipes(tipo)
	if want == "" or not want in choices(tipo): return rs
	return rs.filter(func(r): return String(r.get("a", "")) == want)

## La receta de lo que trae en la mano (puro): la que pide `carry`; si ninguna, la primera.
static func recipe_for(tipo: String, carry: String) -> Dictionary:
	for r in recipes(tipo):
		if String(r.get("de", "")) != "" and String(r.de) == carry: return r
	return recipe(tipo)

## Por qué espera un taller con varias recetas cuando ninguna anda (puro): si a todas les falta lo que piden, las
## nombra juntas ("no hay carne ni pescado fresco en las pilas"); si no, la razón de la primera que no es eso.
static func combined_why(whys: Array) -> String:
	if whys.is_empty(): return ""
	var missing: Array = []
	for w in whys:
		var s := String(w)
		if s.begins_with("no hay ") and s.ends_with(" en las pilas"): missing.append(s.trim_prefix("no hay ").trim_suffix(" en las pilas"))
		else: return s
	return "no hay %s en las pilas" % " ni ".join(missing)

## ¿Es un taller?
static func is_craft(tipo: String) -> bool:
	return not recipe(tipo).is_empty()

## ¿Pide algo? (la cantera y el barrero, no)
static func needs_input(r: Dictionary) -> bool:
	return String(r.get("de", "")) != ""

## ¿Gasta leña? (el horno de la panadería y el de tejas)
static func needs_fuel(r: Dictionary) -> bool:
	return String(r.get("con", "")) != ""

## Lo que gasta adentro, en palabras (puro): "leña" (los hornos) o el nombre de otra cosa ("sal": la quesería, 7-dic).
static func fuel_word(r: Dictionary) -> String:
	var con := String(r.get("con", ""))
	return "leña" if con == "leña" else String(Stocks.catalog(con).get("nombre", con))

## Lo mismo con su artículo (puro): "la leña", "la sal", "el carbón" (7-dic: el horno de metales).
static func fuel_the(r: Dictionary) -> String:
	return ("el " if String(r.get("con", "")) in ["carbon", "lino"] else "la ") + fuel_word(r)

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
	if short_of_fuel(r, stored) and fuel_free <= 0: return "no hay %s para %s" % [fuel_word(r), String(r.get("fuego", "el horno"))]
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
