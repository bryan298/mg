class_name SiteOutput
extends RefCounted
## Cuánto produjo cada puesto (10-dic, pedido del usuario): lo que dejó en su pila propia esta estación y la anterior,
## para su ficha ("Esta estación: 34 pescados · La anterior: 51"). Cuenta lo que entra a la pila de una obra que HACE
## eso (sus `pilas`); los acarreos al granero, al almacén, al depósito o al puesto de mercado no son producción.
## Lo llama Stocks.on_stored (el único lugar donde una pila crece por algo que llegó). Sección "produccion".

var by_site := {}   ## obra → {"est": la estación (contada desde el día 1, sin volver a 0), "ahora": {tipo: n}, "antes": {tipo: n}}

## La estación del día, contada desde el arranque (puro): la 0 es la primavera del año 1, la 4 la del año 2.
static func season_index(day: int) -> int:
	return int(floor(float(maxi(day, 1) - 1) / GameClock.DAYS_PER_SEASON))

## Lo que hace una obra (puro): los tipos de sus pilas. Nada si guarda lo que hacen otros (el almacén y el granero, el
## depósito, el puesto de mercado). Lo que hace un taller, en la pila de algo que no es taller, se lo trajeron (los arcos
## y las flechas de la cabaña del cazador: los del naufragio, Stocks.deliver_gear, y los de la arquería): no lo hizo.
## Lo que no se cuenta porque se vuelve otra cosa del mismo puesto: la gavilla se trilla en grano, y contar las dos
## era contar dos veces la misma cosecha (el revisor del 10-dic).
const STEP_KINDS := ["gavilla"]

static func makes(tipo: String) -> Array:
	var info: Dictionary = Sites.BUILDINGS.get(tipo, {})
	if info.has("almacena") or info.has("guarda") or bool(info.get("mercado", false)): return []
	var brought := {}
	if not Crafts.is_craft(tipo):
		for t in Crafts.kinds():
			for rc in Crafts.recipes(String(t)): brought[String(rc.get("a", ""))] = true
	var out: Array = []
	for e in info.get("pilas", []):
		if not out.has(String(e[0])) and not brought.has(String(e[0])) and not String(e[0]) in STEP_KINDS: out.append(String(e[0]))
	return out

## Llegó algo a una pila (Stocks.on_stored): si es de una obra que lo hace, cuenta como lo suyo.
func stored(pile: Dictionary, sites: Sites, kind: String, n: int, day: int) -> void:
	var owner := int(pile.get("obra", -1))
	if owner < 0 or n <= 0 or sites == null: return
	var s := sites.get_site(owner)
	if s.is_empty() or not makes(String(s.tipo)).has(kind): return
	add(owner, kind, n, day)

## Suma `n` de `kind` a lo de esta estación de la obra `id`.
func add(id: int, kind: String, n: int, day: int) -> void:
	if n <= 0: return
	var e := _rolled(id, season_index(day))
	var now: Dictionary = e.ahora
	now[kind] = int(now.get(kind, 0)) + n
	by_site[id] = e

## Lo de la obra `id` visto el día `day`: {"ahora": {tipo: n}, "antes": {tipo: n}} (vacíos si no hizo nada). Rueda al
## leer: un puesto que no hizo nada esta estación muestra la anterior como la anterior, no como la de ahora.
func of(id: int, day: int) -> Dictionary:
	if not by_site.has(id): return {"ahora": {}, "antes": {}}
	var e := _rolled(id, season_index(day))
	return {"ahora": (e.ahora as Dictionary).duplicate(), "antes": (e.antes as Dictionary).duplicate()}

func _rolled(id: int, est: int) -> Dictionary:
	var e: Dictionary = by_site.get(id, {"est": est, "ahora": {}, "antes": {}})
	var had := int(e.get("est", est))
	if est == had: return e
	if est == had + 1: return {"est": est, "ahora": {}, "antes": e.get("ahora", {})}
	return {"est": est, "ahora": {}, "antes": {}}   # pasó más de una estación (o el reloj volvió): la anterior no hizo nada

## Se sacó la obra: se olvida lo suyo.
func forget(id: int) -> void:
	by_site.erase(id)

## La línea de la ficha (puro): "Esta estación: 34 pescados · La anterior: 51 pescados".
static func line(made: Dictionary) -> String:
	return "Esta estación: %s · La anterior: %s" % [_words(made.get("ahora", {})), _words(made.get("antes", {}))]

static func _words(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	var keys := d.keys()
	keys.sort_custom(func(a, b): return int(d[a]) > int(d[b]) or (int(d[a]) == int(d[b]) and String(a) < String(b)))
	for k in keys:
		if int(d[k]) > 0: parts.append(Stocks.count_words(String(k), int(d[k])))
	return ", ".join(parts) if not parts.is_empty() else "nada"

# ── Guardar y cargar (sección "produccion") ─────────────────────────────────

func save_state() -> Dictionary:
	var rows: Array = []
	for id in by_site:
		var e: Dictionary = by_site[id]
		rows.append({"obra": int(id), "est": int(e.get("est", 0)), "ahora": (e.get("ahora", {}) as Dictionary).duplicate(), "antes": (e.get("antes", {}) as Dictionary).duplicate()})
	return {"obras": rows}

func load_state(d: Dictionary) -> void:
	by_site.clear()
	var rows = d.get("obras", [])
	if not rows is Array: return
	for r in rows:
		if not r is Dictionary: continue
		var id := SaveGame.whole(r, "obra", -1)
		if id < 0: continue
		by_site[id] = {"est": maxi(SaveGame.whole(r, "est", 0), 0), "ahora": _counts(r.get("ahora")), "antes": _counts(r.get("antes"))}

static func _counts(v) -> Dictionary:
	var out := {}
	if not v is Dictionary: return out
	for k in v:
		var n := int(v[k]) if (v[k] is int or v[k] is float) else 0
		if n > 0: out[String(k)] = n
	return out
