class_name FoodReserve
extends RefCounted
## La reserva de la aldea (10-dic, H16-06 de la fase 16 de Gemini; decisión del usuario: "guardamos una reserva de
## grano para el molino y los corrales, como la de leche para el queso"). Lo medido en las cuatro aldeas: la gente
## se comía el 92-97 % del grano crudo antes de que llegara al molino (de 0 a 12 panes en 84 días) y las gallinas se
## morían en invierno sin grano; y la granja trillaba todas las gavillas en verano, sin dejar las de las cabras.
##
## La reserva es de toda la aldea (no de una pila: el grano está en la granja y en el granero, y quienes lo usan son
## el molino y el gallinero, que no son sus dueños): de cada tipo, lo que la gente NO come, el mercader NO lleva y la
## granja NO trilla (Stocks.held_back, Stocks.spare). El molino y los corrales sí lo usan: sacan como siempre.
## - el molino terminado: MILL_KEEP de grano, unas tandas para que no pare;
## - cada corral con animales: lo que comen en un invierno entero, menos lo que ya tienen en el comedero (las
##   gallinas, grano; las cabras, gavillas).
## Puro (test/unit/test_reserva_comida.gd). Los números son PROPUESTOS.

const MILL_KEEP: int = 6   ## grano por molino terminado: tres tandas de su receta (2 por tanda) (PROPUESTO)

## Lo que se guarda de cada tipo, con las obras de la aldea: {tipo: cantidad}.
static func held(sites: Array) -> Dictionary:
	var out := {}
	for s in sites:
		if String(s.get("estado", "")) != "lista": continue
		var tipo := String(s.get("tipo", ""))
		if tipo == "molino":
			out["grano"] = int(out.get("grano", 0)) + MILL_KEEP
		elif Livestock.is_pen(tipo):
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
