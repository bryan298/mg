class_name FirstSteps
extends RefCounted
## ═══════════════════════════════════════════════════════════════════════════
##  Primeros pasos: la lista de metas del principio (como la de Manor Lords)
## ═══════════════════════════════════════════════════════════════════════════
##  Antes la única meta visible era el nivel siguiente, escondida en el cartel del
##  nombre de la aldea (SettlementTiers.next_goal). Para que una partida nueva se
##  pueda jugar sin manual, FirstStepsPanel muestra las próximas tres de esta lista
##  y tacha las cumplidas. Una meta cumplida queda cumplida (si después baja la
##  comida, no vuelve). Cuando están todas, el panel muestra la meta del nivel.
##  `done` es puro: recibe el estado y devuelve qué metas se cumplen hoy (con tests).
## ═══════════════════════════════════════════════════════════════════════════

const GOALS: Array = [
	{"id": "lenador", "text": "Construí un leñador",
		"hint": "La madera hace todo lo demás: chozas, obras y leña para el invierno."},
	{"id": "comida", "text": "Asegurá comida: recolector, pescador, cazador o granja",
		"hint": "Lo que rescataron del barco no dura. Las bayas son lo más rápido al principio."},
	{"id": "techo", "text": "Que nadie duerma afuera",
		"hint": "Una choza da lugar a dos. Al raso se enferman y se enojan."},
	{"id": "pozo", "text": "Cavá un pozo",
		"hint": "Sin agua cerca, cada balde es una caminata hasta el arroyo."},
	{"id": "almacen", "text": "Levantá un almacén",
		"hint": "El campamento guarda poco: lo que no entra queda tirado y se pierde."},
	{"id": "granero", "text": "Construí un granero",
		"hint": "El campamento guarda apenas 60 de comida: sin granero no hay reservas. Además es el hito para ser aldea."},
	{"id": "reservas", "text": "Juntá 150 de comida antes del invierno",
		"hint": "En invierno no crece nada: lo que no se guardó, no se come."},
	{"id": "veinte", "text": "Llegá a 20 habitantes",
		"hint": "Con lugar y comida, llegan recién venidos por el mar."},
	{"id": "faro", "text": "Levantá un faro",
		"hint": "La luz trae mercaderes y empuja la Bruma. Necesita carbón para arder."},
]
const FOOD_GOAL: int = 150
const FOOD_SOURCES: Array[String] = ["forager", "fisher_hut", "hunter_hut", "farm"]
const SHOWN: int = 3

## Qué metas se cumplen con este estado.
## state: {pop, housing, built: Array[String], food: int}
static func done(state: Dictionary) -> Array[String]:
	var built: Array = state.get("built", [])
	var out: Array[String] = []
	if "lumberjack" in built: out.append("lenador")
	for t in FOOD_SOURCES:
		if t in built:
			out.append("comida")
			break
	if int(state.get("pop", 0)) > 0 and int(state.get("housing", 0)) >= int(state.get("pop", 0)):
		out.append("techo")
	if "well" in built: out.append("pozo")
	if "storehouse" in built: out.append("almacen")
	if int(state.get("food", 0)) >= FOOD_GOAL: out.append("reservas")
	if "granary" in built: out.append("granero")
	if int(state.get("pop", 0)) >= 20: out.append("veinte")
	if "lighthouse" in built: out.append("faro")
	return out

## Las próximas metas sin cumplir (en el orden de la lista), hasta `n`.
static func next(completed: Array, n: int = SHOWN) -> Array:
	var out: Array = []
	for g in GOALS:
		if g.id in completed: continue
		out.append(g)
		if out.size() >= n: break
	return out

static func all_done(completed: Array) -> bool:
	for g in GOALS:
		if not g.id in completed: return false
	return true

static func text_of(id: String) -> String:
	for g in GOALS:
		if g.id == id: return g.text
	return id
