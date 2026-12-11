class_name Livestock
extends RefCounted
## Los animales de corral (7-dic, pedido del usuario): el gallinero (referencia docs/referencias/animales/
## gallinero_1.jpg) y el corral de cabras con su quesería (cabras_1.jpg). Como en Manor Lords y Farthest Frontier:
## las gallinas dan huevos y las cabras leche, que la cabrera hace queso con sal (la receta de la quesería es un
## taller más: `Sites.BUILDINGS.corral_cabras.taller`). Como los de verdad, las gallinas casi no ponen y las cabras
## se secan en invierno: lo que llega al invierno es el queso, la leche del verano guardada. En invierno comen lo que
## se les lleva al comedero (grano, las gallinas y las cabras: 10-dic, antes ellas comían gavillas); sin comer, se van
## muriendo de a una.
##
## De dónde salen los animales se decide en UN solo lugar (`initial_flock`): hoy vienen con el edificio; cuando
## haya dinero, se compran (decisión del usuario, 7-dic: "como Manor Lords"). Por ahora no se reproducen.
##
## Lo de cada corral vive en su obra: `animales` (cuántos quedan; sin la clave, los que trae el edificio),
## `producto` (los huevos puestos o la leche sin ordeñar, hasta PRODUCT_CAP lotes), `comedero` (lo que tienen para
## comer) y `hambre` (días sin comer en invierno). Lo de cada especie, en `Sites.BUILDINGS[tipo].animales`:
## {especie, inicial, da, por_dia (por animal), lote (lo que junta de una vez), come, come_por_dia (por animal)}.
## Esto es lo puro (con pruebas). Los números son PROPUESTOS.

const PRODUCT_CAP: int = 3        ## lotes que se juntan sin recoger; más, no ponen (o se pierden) hasta que se recoge
const FEED_DAYS: float = 3.0      ## los días de comida que entran en el comedero
const STARVE_DAYS: float = 2.0    ## días sin comer en invierno hasta que se muere uno
const FEED_TRIP: int = 4          ## lo que lleva de una vez al comedero
const COLLECT_S: float = 20.0     ## lo que tarda en juntar los huevos o en ordeñar
const FEED_S: float = 10.0        ## en echar la comida al comedero

## Lo de la especie de un corral ({} si no tiene animales).
static func info(tipo: String) -> Dictionary:
	return Sites.BUILDINGS.get(tipo, {}).get("animales", {})

## ¿Tiene animales este tipo de edificio?
static func is_pen(tipo: String) -> bool:
	return not info(tipo).is_empty()

## El piso de la pila propia de `kind` en un corral (puro; 8-dic, decisión del usuario): lo que pide una tanda de su
## receta, si `kind` es lo que la receta usa (la leche del queso: 4). Eso queda en la pila para la receta, como la leña
## que el mercader deja en cada pila (Market.PILE_FLOOR_FIREWOOD): si no, la gente se tomaba la leche antes de que se
## juntara una tanda (en tres días, 13 jarros ordeñados, 9 tomados y un solo queso). Lo que no es insumo de ninguna
## receta del corral (los huevos: el gallinero no tiene) no tiene piso: es comida libre. Stocks.keep_of lo aplica.
## `receta`: lo que eligió el jugador (Crafts.chosen; 10-dic): con "leche" no hace queso y la leche queda libre.
static func recipe_floor(tipo: String, kind: String, receta: String = "") -> int:
	if not is_pen(tipo) or kind == "": return 0
	var n := 0
	for r in Crafts.chosen({"tipo": tipo, "receta": receta}):
		if String(r.get("de", "")) == kind: n = maxi(n, int(r.get("n_de", 1)))
	return n

## Vuelve a poner el piso de las pilas de un corral (10-dic): al cambiar en su ficha lo que hace (Crafts.chosen). Con la
## leche elegida, la leche queda libre: nadie la guarda para un queso que no se va a hacer.
static func refloor(stocks: Stocks, site: Dictionary) -> void:
	if stocks == null or not is_pen(String(site.get("tipo", ""))): return
	for pl in stocks.piles:
		if int(pl.get("obra", -1)) == int(site.get("id", -2)): pl["piso"] = recipe_floor(String(site.tipo), String(pl.tipo), String(site.get("receta", "")))

## De dónde salen los animales de un corral nuevo (EL lugar a cambiar cuando se compren con dinero): hoy, los
## que trae el edificio.
static func initial_flock(tipo: String) -> int:
	return int(info(tipo).get("inicial", 0))

## Cuántos animales tiene (puro): los que quedan o, si nunca se murió ninguno, los que trajo.
static func count(s: Dictionary) -> int:
	return int(s.get("animales", initial_flock(String(s.get("tipo", "")))))

## ¿Dan en esta estación? (como los de verdad: en invierno, las gallinas casi no ponen y las cabras se secan)
static func gives(season: int) -> bool:
	return season != 3

## ¿Comen del comedero en esta estación? (el resto del año pastan y picotean solos)
static func eats(season: int) -> bool:
	return season == 3

## Lo que entra en el comedero (puro): FEED_DAYS días de comida para los que hay.
static func feed_cap(s: Dictionary) -> int:
	return int(ceil(float(count(s)) * float(info(String(s.get("tipo", ""))).get("come_por_dia", 0.0)) * FEED_DAYS))

## Pasan `hours` horas en la estación `season` (puro: cambia `s`). Dan si es la estación; en invierno comen del
## comedero y, sin comida, juntan hambre; con STARVE_DAYS de hambre se muere uno. Devuelve cuántos se murieron.
static func tick(s: Dictionary, hours: float, season: int) -> int:
	var sp := info(String(s.get("tipo", "")))
	var n := count(s)
	if sp.is_empty() or n <= 0 or hours <= 0.0: return 0
	var days := hours / 24.0
	if gives(season):
		var cap := float(int(sp.lote) * PRODUCT_CAP)
		s["producto"] = minf(float(s.get("producto", 0.0)) + float(n) * float(sp.por_dia) * days, cap)
	var died := 0
	if eats(season):
		var want := float(n) * float(sp.come_por_dia) * days
		var have := float(s.get("comedero", 0.0))
		if have >= want:
			s["comedero"] = have - want
			s["hambre"] = maxf(float(s.get("hambre", 0.0)) - days, 0.0)
		else:
			s["comedero"] = 0.0
			s["hambre"] = float(s.get("hambre", 0.0)) + days * (1.0 - (have / want if want > 0.0 else 0.0))
			while float(s.hambre) >= STARVE_DAYS and n > 0:
				n -= 1
				died += 1
				s["hambre"] = float(s.hambre) - STARVE_DAYS
			s["animales"] = n
	else:
		s["hambre"] = 0.0
	return died

## Lo que le toca al que trabaja ahí (puro): "recoger" (los huevos o la leche, cuando hay un lote y su pila no está
## llena), "alimentar" (desde el otoño, si el comedero no está lleno y hay comida en una pila) o "".
## `own` lo que hay en su pila de lo que da; `feed_free` lo libre en la pila de comida más cerca.
static func task(s: Dictionary, season: int, own: int, feed_free: int) -> String:
	var sp := info(String(s.get("tipo", "")))
	if sp.is_empty(): return ""
	# lo ya puesto se recoge aunque no quede ningún animal (H16-05 de la fase 16 de Gemini, 10-dic: quedaba adentro para siempre)
	if float(s.get("producto", 0.0)) >= float(sp.lote) and own < Crafts.FULL: return "recoger"
	if count(s) <= 0: return ""
	if season >= 2 and float(s.get("comedero", 0.0)) <= float(feed_cap(s)) - 1.0 and feed_free > 0: return "alimentar"
	return ""

## Lo que lleva al comedero (puro): lo que falta, de a FEED_TRIP.
static func feed_trip(s: Dictionary, free: int) -> int:
	return mini(mini(FEED_TRIP, int(ceil(float(feed_cap(s)) - float(s.get("comedero", 0.0))))), free)

## Por qué espera (puro), "" si tiene qué hacer.
static func wait_why(s: Dictionary, season: int, own: int, feed_free: int) -> String:
	if task(s, season, own, feed_free) != "": return ""
	var sp := info(String(s.get("tipo", "")))
	var animal := String(sp.get("especie", "animal"))
	if count(s) <= 0: return "no quedan %ss" % animal
	if float(s.get("producto", 0.0)) >= float(sp.get("lote", 1)) and own >= Crafts.FULL: return "su pila está llena"
	if eats(season) and float(s.get("comedero", 0.0)) <= 0.0: return "no hay %s para las %ss" % [Stocks.catalog(String(sp.come)).get("nombre", sp.come), animal]
	if not gives(season): return "en invierno las %ss no dan" % animal if animal == "cabra" else "en invierno las %ss casi no ponen" % animal
	return "espera que %s" % ("pongan" if animal == "gallina" else "tengan leche")

## Lo que dice la ficha (puro): cuántos animales, lo que dan y el comedero.
static func state_text(s: Dictionary, season: int) -> String:
	var sp := info(String(s.get("tipo", "")))
	var n := count(s)
	var animal := String(sp.get("especie", "animal"))
	if n <= 0: return "No quedan %ss." % animal
	var t := "%d %s%s." % [n, animal, "" if n == 1 else "s"]
	var item := String(Stocks.catalog(String(sp.da)).get("varios", Stocks.catalog(String(sp.da)).get("nombre", sp.da)))
	if gives(season): t += " Dan unos %s %s por día." % [str(snappedf(float(n) * float(sp.por_dia), 0.1)), item]
	else: t += " En invierno no dan."
	if season >= 2:
		var feed_name := String(Stocks.catalog(String(sp.come)).get("nombre", sp.come))
		t += " Comedero: %d de %d (%s)." % [int(floor(float(s.get("comedero", 0.0)))), feed_cap(s), feed_name]
		if float(s.get("hambre", 0.0)) > 0.0: t += " ¡Tienen hambre!"
	return t
