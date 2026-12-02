class_name Livestock
extends RefCounted
## ═══════════════════════════════════════════════════════════════════════════
##  El ganado de Salmar: se compra, llega en barco, se cría y produce
## ═══════════════════════════════════════════════════════════════════════════
##  Pedido del usuario (2-dic): que los animales se consigan como en Manor Lords o
##  Farthest Frontier. Lo que hacen ellos:
##    · Manor Lords: se compran con riqueza en el puesto de ganado (o el establo, los
##      bueyes y caballos); las ovejas necesitan pastura y se crían con la mejora de
##      cría; los bueyes acarrean troncos.
##    · Farthest Frontier: primero el granero o el gallinero; después se le compran al
##      comerciante con oro; hay que alimentarlos.
##  En Salmar, que es una isla, se juntan las dos cosas:
##    · Se pagan con oro en el MUELLE y llegan en barco a los `ARRIVAL_DAYS`.
##    · Hace falta dónde tenerlos (la capacidad sale de lo construido, `FarmAnimals.wanted`):
##      la granja (ovejas, vaca, cabra), las casas (gallinas y cerdos), el cuartel
##      (caballo), el leñador o el aserradero (buey).
##    · En primavera se crían si hay dos y lugar libre (las gallinas también en verano).
##    · Producen: huevos (gallinas), leche (vacas y cabras), vellón (ovejas, como cuero
##      crudo para la curtiduría) y carne (cerdos).
##    · El perro y el gato no se compran: llegaron con el naufragio (y los gatos de los
##      depósitos aparecen solos, polizones de los barcos).
##  Todo acá es aritmética pura, probada en GUT (test_salmar_ganado.gd).
## ═══════════════════════════════════════════════════════════════════════════

const FREE: Array[String] = ["perro", "gato"]
const BUYABLE: Array[String] = ["gallina", "cerdo", "cabra", "oveja", "vaca", "buey", "caballo"]
## Oro por cabeza. Una vaca vale lo que unas 40 tablas vendidas: es para la mitad de la partida.
const PRICE: Dictionary = {"gallina": 3, "cerdo": 10, "cabra": 14, "oveja": 16, "vaca": 28, "buey": 32, "caballo": 45}
const ARRIVAL_DAYS: int = 3
## Lo que tienen los ocho del naufragio al empezar (el perro y el gato son gratis).
const START: Dictionary = {"gallina": 3}
const NAMES: Dictionary = {
	"gallina": "Gallina", "cerdo": "Cerdo", "cabra": "Cabra", "oveja": "Oveja", "vaca": "Vaca",
	"buey": "Buey", "caballo": "Caballo", "perro": "Perro", "gato": "Gato",
}
const PLURAL: Dictionary = {
	"gallina": "gallinas", "cerdo": "cerdos", "cabra": "cabras", "oveja": "ovejas", "vaca": "vacas",
	"buey": "bueyes", "caballo": "caballos", "perro": "perros", "gato": "gatos",
}
## "1 vaca", "2 ovejas".
static func count_text(sp: String, n: int) -> String:
	return "%d %s" % [n, (NAMES.get(sp, sp) as String).to_lower() if n == 1 else PLURAL.get(sp, sp)]

const ICONS: Dictionary = {
	"gallina": "🐔", "cerdo": "🐖", "cabra": "🐐", "oveja": "🐑", "vaca": "🐄",
	"buey": "🐂", "caballo": "🐎", "perro": "🐕", "gato": "🐈",
}
## Para qué sirve cada uno (lo dice el muelle al comprar).
const USE: Dictionary = {
	"gallina": "Un huevo cada dos días. Vive en las casas.",
	"cerdo": "Carne cada cinco días. Vive en las casas.",
	"cabra": "Leche todos los días. Vive en la granja.",
	"oveja": "Vellón cada cuatro días (cuero crudo para la curtiduría). Vive en la granja.",
	"vaca": "Dos de leche por día. Vive en la granja.",
	"buey": "Arrastra los troncos: el leñador trabaja más rápido. Vive en el leñador.",
	"caballo": "Montura del cuartel. Vive en el cuartel.",
}

## Qué falta construir para tener más (lo dice el muelle cuando no hay lugar).
const ROOM: Dictionary = {
	"gallina": "una casa más (una gallina por casa)", "cerdo": "más casas (un cerdo cada tres)",
	"cabra": "una granja más", "oveja": "una granja más (dos ovejas por granja)", "vaca": "una granja más",
	"buey": "un leñador o un aserradero", "caballo": "un cuartel",
}

## Cuántos se ven de cada especie: los gratis, lo que da el lugar; los demás, lo que
## hay sin pasar del lugar (si se perdió una granja, los que sobran no se ven).
static func shown(owned: Dictionary, capacity: Dictionary) -> Dictionary:
	var out := {}
	for sp in capacity:
		if sp in FREE:
			out[sp] = int(capacity[sp])
		else:
			out[sp] = mini(int(owned.get(sp, 0)), int(capacity[sp]))
	return out

## Lugar libre para una especie contando lo que ya viene en camino.
static func free_room(sp: String, owned: Dictionary, pending: Dictionary, capacity: Dictionary) -> int:
	return maxi(0, int(capacity.get(sp, 0)) - int(owned.get(sp, 0)) - int(pending.get(sp, 0)))

## ¿Se puede comprar una cabeza? Devuelve "" si sí, o el motivo.
static func why_not(sp: String, owned: Dictionary, pending: Dictionary, capacity: Dictionary, gold: int, has_dock: bool) -> String:
	if not sp in BUYABLE: return "No se vende."
	if not has_dock: return "Hace falta un muelle: llegan en barco."
	if free_room(sp, owned, pending, capacity) <= 0:
		return "No hay lugar: " + ROOM.get(sp, "falta dónde tenerlos") + "."
	if gold < int(PRICE[sp]): return "Falta oro (%d)." % int(PRICE[sp])
	return ""

## Los pedidos que llegan hoy: [{species, count, day}] → {especie: cantidad}.
static func arrivals(orders: Array, day: int) -> Dictionary:
	var out := {}
	for o in orders:
		if int(o.day) <= day:
			out[o.species] = int(out.get(o.species, 0)) + int(o.count)
	return out

## Lo que sigue en camino: {especie: cantidad}.
static func pending(orders: Array, day: int) -> Dictionary:
	var out := {}
	for o in orders:
		if int(o.day) > day:
			out[o.species] = int(out.get(o.species, 0)) + int(o.count)
	return out

## Crías del día. En primavera, cada 7 días, cada especie con al menos dos y lugar
## libre suma una; las gallinas, cada 5 días en primavera y verano.
## season: 0 primavera, 1 verano, 2 otoño, 3 invierno.
static func births(owned: Dictionary, capacity: Dictionary, season: int, day: int) -> Dictionary:
	var out := {}
	var vis := shown(owned, capacity)
	for sp in BUYABLE:
		if int(vis.get(sp, 0)) < 2: continue
		if int(owned.get(sp, 0)) >= int(capacity.get(sp, 0)): continue
		var ok := false
		if sp == "gallina":
			ok = season <= 1 and day % 5 == 0
		else:
			ok = season == 0 and day % 7 == 0
		if ok: out[sp] = 1
	return out

## El buey arrastra los troncos (Manor Lords): con al menos uno, leñadores y
## aserradores rinden un 20 % más.
const OX_BONUS: float = 0.2
const OX_JOBS: Array[String] = ["lumberjack", "sawyer"]
static func ox_factor(skill: String, oxen: int) -> float:
	return 1.0 + OX_BONUS if skill in OX_JOBS and oxen > 0 else 1.0

## Lo que producen en un día: {recurso: cantidad}. `vis` son los que se ven (shown).
## En invierno las gallinas ponen la mitad y no hay vellón.
static func produce(vis: Dictionary, season: int, day: int) -> Dictionary:
	var out := {}
	var hens: int = int(vis.get("gallina", 0))
	var eggs: int = hens / 2 if day % 2 == 0 else (hens + 1) / 2
	if season == 3: eggs /= 2
	if eggs > 0: out["egg"] = eggs
	var milk: int = int(vis.get("vaca", 0)) * 2 + int(vis.get("cabra", 0))
	if milk > 0: out["milk"] = milk
	if season != 3 and day % 4 == 0 and int(vis.get("oveja", 0)) > 0:
		out["hide"] = int(vis.get("oveja", 0))
	if day % 5 == 0 and int(vis.get("cerdo", 0)) > 0:
		out["raw_meat"] = int(vis.get("cerdo", 0)) * 2
	return out
