class_name Demolition
extends RefCounted
## Demoler una obra terminada (8-dic, pedido del usuario; docs/ALDEANOS.md 5.52; referencia
## docs/referencias/demoler/demoler_1.jpg). Lo que dice cuánto deja y lo que se puede o no se puede, para quien
## orquesta (Main.demolish_site) y para la ficha. La regla de qué vuelve y qué se pierde vive en Sites.demolish_yield.
## Esto es puro (test_demoler).

## Las pilas abiertas de las obras `ids` (índices de Stocks.piles).
static func own_piles(stocks: Stocks, ids: Array) -> Array:
	var gone := {}
	for i in ids: gone[int(i)] = true
	var out: Array = []
	for i in stocks.piles.size():
		if gone.has(int(stocks.piles[i].get("obra", -1))) and not bool(stocks.piles[i].get("cerrada", false)): out.append(i)
	return out

## Lo que tienen esas pilas ({tipo: n}).
static func piles_hold(stocks: Stocks, piles: Array) -> Dictionary:
	var out := {}
	for i in piles:
		var n := int(stocks.piles[i].n)
		if n > 0: out[stocks.piles[i].tipo] = int(out.get(stocks.piles[i].tipo, 0)) + n
	return out

## Los tipos de `kinds` que no tienen otra pila abierta fuera de `own` (si hay alguno, no se demuele: se perdería).
static func no_place(stocks: Stocks, kinds: Array, own: Array) -> Array:
	var mine := {}
	for i in own: mine[int(i)] = true
	var out: Array = []
	for k in kinds:
		var ok := false
		for i in stocks.piles.size():
			if mine.has(i) or stocks.piles[i].tipo != k or bool(stocks.piles[i].get("cerrada", false)): continue
			ok = true
			break
		if not ok and not out.has(k): out.append(k)
	return out

## Las obras que se van con la `id` (el mercado, con sus puestos).
static func ids_of(sites: Sites, id: int) -> Array:
	var s := sites.get_site(id)
	var ids: Array = [id]
	if not s.is_empty() and bool(Sites.BUILDINGS[s.tipo].get("mercado_area", false)): ids += sites.stalls_of_market(id).map(func(x): return int(x.id))
	return ids

## Por qué no se puede demoler AHORA ("" si se puede): lo de Sites.demolish_why_not, la mejora a medias, y que lo que
## deja (lo que costó, lo guardado, lo de sus pilas y `extra_kinds`, lo que llevan en la mano los que se van a cortar)
## tenga otra pila donde ir. Lo mira la ficha antes de marcarla y quien orquesta antes de sacarla.
static func why_not(sites: Sites, stocks: Stocks, id: int, extra_kinds: Array = []) -> String:
	var s := sites.get_site(id)
	var why := Sites.demolish_why_not(s)
	if why != "": return why
	if s.has("mejora") and not Sites.demolishing(s): return "primero cancelá la mejora"
	if stocks == null: return ""
	var ids := ids_of(sites, id)
	var own := own_piles(stocks, ids)
	var kinds: Array = piles_hold(stocks, own).keys() + extra_kinds
	for x in ids:
		var xs := sites.get_site(int(x))
		kinds += (Sites.demolish_yield(xs).back as Dictionary).keys()
		if xs.has("mejora"): kinds += (xs.mejora.llego as Dictionary).keys()
	var nowhere := no_place(stocks, kinds, own)
	if nowhere.is_empty(): return ""
	return "no hay otra pila donde dejar %s" % " ni ".join(nowhere.map(func(k): return String(Stocks.catalog(k).get("varios", Stocks.catalog(k).get("nombre", k)))))

## Los bienes en palabras ("12 troncos y 4 piedras"; "" si nada).
static func goods_words(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in d:
		if int(d[k]) <= 0: continue
		var key := String(k)
		if key == "animales": parts.append("%d %s" % [int(d[k]), "animal" if int(d[k]) == 1 else "animales"])
		elif key.begins_with("combustible:"):   # lo cargado en el horno: leña, carbón o sal (la receta)
			var fuel := key.get_slice(":", 1)
			parts.append("%d de %s del horno" % [int(d[k]), {"leña": "leña", "carbon": "carbón"}.get(fuel, String(Stocks.catalog(fuel).get("nombre", fuel)))])
		elif key == "comedero": parts.append("%d de comida de los animales" % int(d[k]))
		else: parts.append(Stocks.count_words(key, int(d[k])))
	if parts.is_empty(): return ""
	if parts.size() == 1: return parts[0]
	return ", ".join(parts.slice(0, parts.size() - 1)) + " y " + parts[parts.size() - 1]

## Lo que dice la ficha antes de confirmar (puro): lo que vuelve, lo que se pierde y a quién le toca.
## `back`/`lost`: lo de Sites.demolish_yield, más lo que tienen sus pilas en `back`.
static func confirm_lines(back: Dictionary, lost: Dictionary, living: int, working: int) -> Array:
	var out: Array = []
	var b := goods_words(back)
	out.append("Vuelve a las pilas: %s." % (b if b != "" else "nada"))
	var l := goods_words(lost)
	if l != "": out.append("Se pierde: %s." % l)
	if living > 0: out.append("Viven %d: se mudan a otra casa o duermen al raso." % living if living > 1 else "Vive 1: se muda a otra casa o duerme al raso.")
	if working > 0: out.append("Trabajan %d: quedan libres." % working if working > 1 else "Trabaja 1: queda libre.")
	return out

## El aviso al terminar (puro).
static func done_text(name: String, back: Dictionary, lost: Dictionary) -> String:
	var b := goods_words(back)
	var l := goods_words(lost)
	var out := "Se terminó de demoler %s." % name
	if b != "": out += " Volvió a las pilas: %s." % b
	if l != "": out += " Se perdió: %s." % l
	return out
