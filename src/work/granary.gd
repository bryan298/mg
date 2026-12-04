class_name Granary
extends RefCounted
## El granero del barrio (paso 10c, docs/ALDEANOS.md 5.10): qué le falta y de dónde traerlo.
## Puro con los datos (Stocks y Sites), para el Decider y las pruebas.
##
## Cada granero terminado tiene una pila por comida que dura (Sites.BUILDINGS.granero.pilas) y
## quiere GRANARY_KEEP raciones de cada una. Un peón libre lleva GRANARY_CARRY de lo que más le
## falta, desde la pila con raciones libres más cerca del granero que quede a GRANARY_MIN_M m o
## más (las de otro granero no: no se pasa comida de un granero a otro). Lo que ya viene en
## camino cuenta (Sites.granary_coming), así dos peones no llevan lo mismo.

## El próximo viaje al granero, o {} si no hay: {granero, origen, destino, tipo, n}.
## `from`: desde dónde decide el peón (desempata entre graneros con la misma falta).
## El viaje dice también lo que falta ("falta") y lo libre en la pila de donde sale ("libres"): con
## la carretilla (10·2) el Decider lleva más de una vez.
static func next_haul(stocks: Stocks, sites: Sites, from: Vector3) -> Dictionary:
	if stocks == null or sites == null: return {}
	var granaries := ids_of(sites)
	if granaries.is_empty(): return {}   # lo de siempre, sin granero: no cuesta nada
	var best := {}
	var best_key := Vector2(-INF, 0.0)   # (lo que falta, −distancia): primero la falta, después lo cerca
	for s in sites.sites:
		if s.estado != "lista" or not Sites.BUILDINGS[s.tipo].get("granero", false): continue
		for dest in stocks.piles.size():
			var pile: Dictionary = stocks.piles[dest]
			if int(pile.get("obra", -1)) != int(s.id): continue
			var kind: String = pile.tipo
			var missing: int = PeopleBalance.GRANARY_KEEP - int(pile.n) - sites.granary_coming(int(s.id), kind)
			if missing <= 0: continue
			var src := source_for(stocks, sites, kind, pile.uso, granaries)
			if src < 0: continue
			var n: int = mini(mini(PeopleBalance.GRANARY_CARRY, missing), stocks.free_of(src))
			var key := Vector2(float(missing), -from.distance_to(pile.uso))
			if key.x > best_key.x or (key.x == best_key.x and key.y > best_key.y):
				best_key = key
				best = {"granero": int(s.id), "origen": src, "destino": dest, "tipo": kind, "n": n, "falta": missing, "libres": stocks.free_of(src)}
	return best

## De qué pila se trae `kind` a un granero cuya pila está en `to` (-1 si no hay): la más cerca con
## raciones libres, a GRANARY_MIN_M m o más, que no sea de un granero.
static func source_for(stocks: Stocks, sites: Sites, kind: String, to: Vector3, granaries: Dictionary = {}) -> int:
	if granaries.is_empty(): granaries = ids_of(sites)
	var best := -1
	var best_d := INF
	for i in stocks.piles.size():
		var pile: Dictionary = stocks.piles[i]
		if pile.tipo != kind or stocks.free_of(i) <= 0: continue
		if granaries.has(int(pile.get("obra", -1))): continue
		var d := Vector2(pile.uso.x - to.x, pile.uso.z - to.z).length()
		if d < PeopleBalance.GRANARY_MIN_M or d >= best_d: continue
		best_d = d
		best = i
	return best

## Las obras que son graneros (de cualquier estado): id → true. Una vez por decisión, así cada pila
## no busca su obra (el revisor: con 40 obras y 30 pilas eran ~10 mil vueltas por peón).
static func ids_of(sites: Sites) -> Dictionary:
	var out := {}
	for s in sites.sites:
		if Sites.BUILDINGS[s.tipo].get("granero", false): out[int(s.id)] = true
	return out
