class_name FoodReserve
extends RefCounted
## La reserva de la aldea (10-dic, H16-06 de la fase 16 de Gemini; decisión del usuario: "guardamos una reserva de
## grano para el molino y los corrales, como la de leche para el queso"). Lo medido en las cuatro aldeas: la gente
## se comía el 92-97 % del grano crudo antes de que llegara al molino (de 0 a 12 panes en 84 días) y las gallinas se
## morían en invierno sin grano; y la granja trillaba todas las gavillas en verano, sin dejar las de las cabras.
##
## La reserva es de toda la aldea (no de una pila: el grano está en la granja y en el granero, y quienes lo usan son
## el molino y los corrales, que no son sus dueños). Tiene dos partes:
## - **lo de los animales** (`feed`): lo que comen en un invierno entero los corrales con animales, menos lo que ya
##   tienen en el comedero. Nadie lo come, el mercader no lo lleva y el molino no lo muele (Stocks.feed_back).
## - **lo que no se come** (`held`): lo de los animales y, con un molino Y una panadería terminados, TODO el grano: el
##   grano es del molino (decisión del usuario, 10-dic: la gente se comía el 80-90 % crudo y casi no había pan; el pan
##   rinde 69 % más). Sin panadería, el molino no hace pan: el grano sigue siendo comida (el revisor). La gente no lo
##   come ni el mercader lo lleva (Stocks.held_back), salvo que no haya ninguna otra cosa que comer: entonces es lo
##   último que se come (Decider: Stocks.available(true)).
## Puro (test/unit/test_reserva_comida.gd). Los números son PROPUESTOS.

const ALL: int = 1 << 30   ## "todo": el grano con un molino terminado

## Lo que no se come de cada tipo, con las obras de la aldea: {tipo: cantidad}.
static func held(sites: Array) -> Dictionary:
	var out := feed(sites)
	var done := {}
	for s in sites:
		if String(s.get("estado", "")) == "lista": done[String(s.get("tipo", ""))] = true
	if done.has("molino") and done.has("panaderia"): out["grano"] = ALL
	return out

## Lo de los animales de cada tipo: el invierno entero de cada corral, menos su comedero.
static func feed(sites: Array) -> Dictionary:
	var out := {}
	for s in sites:
		if String(s.get("estado", "")) != "lista": continue
		var tipo := String(s.get("tipo", ""))
		if not Livestock.is_pen(tipo): continue
		var need := winter_need(s)
		var eats := String(Livestock.info(tipo).get("come", ""))
		if need > 0 and eats != "": out[eats] = int(out.get(eats, 0)) + need
	return out

## Lo que les falta a los animales de un corral para un invierno entero (puro): los que hay × lo que comen por día ×
## los días del invierno, menos lo que ya tienen en el comedero.
static func winter_need(s: Dictionary) -> int:
	var tipo := String(s.get("tipo", ""))
	var n := Livestock.count(s)
	if n <= 0 or not Livestock.is_pen(tipo): return 0
	var per_day := float(Livestock.info(tipo).get("come_por_dia", 0.0))
	return maxi(int(ceil(float(n) * per_day * float(GameClock.DAYS_PER_SEASON))) - int(floor(float(s.get("comedero", 0.0)))), 0)
