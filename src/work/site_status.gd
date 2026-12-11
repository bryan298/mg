class_name SiteStatus
extends RefCounted
## El cartel de estado sobre cada edificio con un problema (10-dic, pedido del usuario: "como los carteles sobre los
## edificios de Manor Lords"). Uno solo a la vez, por prioridad: lleno, no llegan, sin gente, sin insumo y parado por
## su meta. Esto es lo puro (con pruebas): junta los hechos de un edificio y elige el estado; lo dibuja SitesView y lo
## recalcula Main de hora en hora.

const FULL := "lleno"             ## su pila llena (Decider.full_output) o el almacén o el granero lleno (Storage)
const BLOCKED := "no_llegan"      ## quedó de lado: encerrado o del otro lado del agua (Sites.blocked)
const NO_WORKERS := "sin_gente"   ## tiene puestos y nadie trabaja ahí
const NO_INPUT := "sin_insumo"    ## un taller que espera lo que necesita (Crafts.wait_why: "no hay …")
const STOPPED := "parado"         ## parado por su meta (Sites.stopped, 10·1)
const ORDER := [FULL, BLOCKED, NO_WORKERS, NO_INPUT, STOPPED]   ## la prioridad: el primero que toca es el que se ve

## El número de cada estado en el shader del medallón (status_mark.gdshader: INSTANCE_CUSTOM.x).
const KIND := {FULL: 0, BLOCKED: 1, NO_WORKERS: 2, NO_INPUT: 3, STOPPED: 4}

## El ícono de cada uno (Toolbar.ICONS o una ruta entera). "no llegan" y "sin insumo" son PROVISORIOS: no hay uno que
## lo diga (el usuario hace las referencias).
const ICON := {FULL: "res://assets/ui/icons/resources/icon_barrow_full_resource.png",
	BLOCKED: "res://assets/ui/icons/resources/icon_warning_resource.png",       # provisorio
	NO_WORKERS: "res://assets/ui/hud/icon_population.png",
	NO_INPUT: "res://assets/ui/icons/resources/icon_sack_resource.png",         # provisorio
	STOPPED: "res://assets/ui/icons/resources/icon_limit_stop_resource.png"}

## Lo que dice cada uno, en palabras, para la ficha (words: el almacén o el granero lleno lo dice distinto).
const TEXT := {FULL: "Su pila está llena: espera que se la lleven", BLOCKED: "No llegan: está encerrado o del otro lado del agua",
	NO_WORKERS: "Nadie trabaja ahí", NO_INPUT: "No tiene lo que necesita para trabajar", STOPPED: "Parado: llegó a su meta"}

## El estado que se ve (puro): el primero de ORDER que toca, o "". `facts`: {lista, demuele, lleno, no_llegan, puestos,
## gente, sin_insumo, parado} (lo que falta cuenta como falso o 0). Una obra que no está terminada solo muestra "no
## llegan"; una que se demuele, nada (lleva su propio medallón).
## El cartel en palabras para la ficha de `s` (puro; "" sin cartel). Lleno: el puesto espera que se la lleven; el almacén
## o el granero, nadie se lo lleva (el revisor: el texto del puesto mentía para ellos).
static func words(state: String, s: Dictionary) -> String:
	if state == "": return ""
	if state == FULL and Storage.is_store(s): return "Lleno: hacé otro o mejoralo"
	return String(TEXT.get(state, ""))

static func pick(facts: Dictionary) -> String:
	if bool(facts.get("demuele", false)): return ""
	if not bool(facts.get("lista", false)): return BLOCKED if bool(facts.get("no_llegan", false)) else ""
	if bool(facts.get("lleno", false)): return FULL
	if bool(facts.get("no_llegan", false)): return BLOCKED
	if int(facts.get("puestos", 0)) > 0 and int(facts.get("gente", 0)) <= 0: return NO_WORKERS
	if bool(facts.get("sin_insumo", false)): return NO_INPUT
	if bool(facts.get("parado", false)): return STOPPED
	return ""

## Los hechos de un edificio, mirados ahora (puro con lo que se le pasa). `workers`: cuántos tienen ahí su puesto
## (Person.job); `now_h`: las horas de juego de PeopleSim.now_hours (lo que usa Sites.blocked).
static func facts_of(s: Dictionary, stocks: Stocks, sites: Sites, workers: int, now_h: float) -> Dictionary:
	var tipo := String(s.get("tipo", ""))
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	var id := int(s.get("id", -1))
	var done := String(s.get("estado", "")) == "lista"
	var full := false
	if done and stocks:
		full = not Decider.full_output(stocks, s).is_empty()
		if not full and Storage.is_store(s) and Storage.cap_of(s) > 0: full = Storage.stored(stocks, id) >= Storage.cap_of(s)   # el depósito no tiene tope: nunca lleno (el revisor: 0 >= 0)
	# El depósito sin acopiadores no es un problema: lo cosechado le llega solo (main._check_stores tampoco avisa)
	var posts := 0 if tipo == "deposito" else int(info.get("puestos", 0))
	return {"lista": done, "demuele": Sites.demolishing(s), "lleno": full, "no_llegan": sites != null and sites.blocked(id, now_h),
		"puestos": posts, "gente": workers, "sin_insumo": done and missing_input(s, stocks, sites), "parado": Sites.stopped(s)}

## ¿Es un taller que espera lo que necesita? (puro con las pilas) Lo que dice Crafts.wait_why con "no hay …": lo que
## pide la receta no está en ninguna pila, o no hay leña para el horno. Con varias recetas (el ahumadero), solo si a
## TODAS les falta (Crafts.combined_why). Lo que hay pero queda tan lejos que no lo van a buscar (Decider.far_input_why)
## también: el taller espera igual, y la ficha dice por qué.
## Con la receta elegida en la ficha (Crafts.chosen; el revisor: miraba todas y el ahumadero de pescado sin pescado, con
## carne, no salía "sin insumo").
static func missing_input(s: Dictionary, stocks: Stocks, sites: Sites = null) -> bool:
	if stocks == null: return false
	var tipo := String(s.get("tipo", ""))
	if Livestock.is_pen(tipo): return pen_missing(s, stocks, GameClock.season_of(Clock.day))
	if bool(Sites.BUILDINGS.get(tipo, {}).get("nasa", false)):   # la nasa (10-dic): rota y sin lino en ninguna pila
		return Traps.broken(s) and stocks.pile_of("lino", s.get("pos", Vector3.ZERO)) < 0
	if bool(Sites.BUILDINGS.get(tipo, {}).get("secadero", false)):   # el secadero (10-dic): cargando y sin pescado fresco en ninguna pila
		return Drying.phase(s) == "cargando" and stocks.pile_of("pescado_fresco", s.get("pos", Vector3.ZERO)) < 0
	if not Crafts.is_craft(tipo): return false
	var whys: Array = []
	for rc in Crafts.chosen(s):
		var why := String(Decider.craft_try(rc, s, stocks, Callable(), sites).why)
		if why == "": return false
		whys.append(why)
	var why := Crafts.combined_why(whys)
	return why.begins_with("no hay ") or why == Decider.far_input_why()

## El estado de cada edificio (id → estado, solo los que tienen uno). `people`: todas las personas (Person.job).
static func all(sites: Sites, stocks: Stocks, people: Array, now_h: float) -> Dictionary:
	var out := {}
	if sites == null: return out
	var by_job := {}
	for p in people:
		if int(p.job) >= 0: by_job[int(p.job)] = int(by_job.get(int(p.job), 0)) + 1
	for s in sites.sites:
		var st := pick(facts_of(s, stocks, sites, int(by_job.get(int(s.id), 0)), now_h))
		if st != "": out[int(s.id)] = st
	return out

## Lo que le falta a un corral para trabajar (puro; H16-07 de la fase 16 de Gemini, 10-dic): no lo que dan sus animales
## (la leche del queso se junta de a poco: antes el corral sano marcaba "sin insumo" casi todo el año), sino lo que se
## trae de afuera: la sal de su receta, y en otoño e invierno la comida del comedero si ya no tiene.
static func pen_missing(s: Dictionary, stocks: Stocks, season: int) -> bool:
	var tipo := String(s.get("tipo", ""))
	if Livestock.count(s) <= 0: return false   # sin animales, el cartel no es de insumo
	for rc in Crafts.chosen(s):
		var con := String((rc as Dictionary).get("con", ""))
		if con != "" and stocks.pile_of(con, s.get("pos", Vector3.ZERO)) < 0: return true
	var eats := String(Livestock.info(tipo).get("come", ""))
	if season >= 2 and eats != "" and float(s.get("comedero", 0.0)) < 1.0 and stocks.pile_of(eats, s.get("pos", Vector3.ZERO)) < 0: return true
	return false
