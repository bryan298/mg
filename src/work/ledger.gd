class_name Ledger
extends RefCounted
## El libro de cuentas de la aldea (8-dic, pedido del usuario: lo primero de lo básico que faltaba; docs/ALDEANOS.md 5.56;
## referencia docs/referencias/prompt_cuentas.md). Al cambiar de día anota el día que terminó: cuánta gente hay (por
## edad), quién nació, llegó, murió (y de qué) o se fue, y lo que se hizo, se usó, se comió, se pudrió y se quemó, con lo
## que hay en las pilas. Los nacimientos, las llegadas y las partidas salen de comparar la gente con la del registro de
## antes (nadie tiene que avisar); lo de los bienes, de los contadores que ya lleva Stocks (y lo quemado, de Sites).
## Solo informa: no decide nada. La ventana (LedgerWindow) lo lee por estación (una estación son 7 días: la semana del
## juego). Se guarda en la sección "cuentas". Lo de abajo es puro (test_cuentas) salvo `record`, que lee la partida.

const KEEP_DAYS: int = 168          ## los días que se guardan (6 años de juego): lo de antes se suma a `older` (el revisor: con 12 años el libro solo pesaba medio mega en cada autoguardado)

var days: Array = []                 ## un registro por día terminado (ver `record`)
var older := {}                      ## lo de los días que ya no se guardan, sumado (la gente que pasó por la aldea)
var _ids := {}                       ## id → true: la gente del último registro
var _dead_seen := {}                 ## id → true: los muertos ya contados
var _last := {}                      ## los contadores del último registro: {hecho, usado, comido, podrido, quemado}
var _started := false                ## ya hay una foto de partida (la gente y los contadores del arranque)
var _hay0 := {}                      ## lo que había en las pilas en la foto de partida (la flechita de la primera estación)
var _works_peak := {}                ## tipo → lo más que llegó a haber metido en obras (works_now): la marca de máximo
var _rebase_works := false           ## se cargó un libro de antes de contar las obras: Main lo rebasa al terminar de cargar
const VERSION: int = 2               ## 2: `usado` cuenta lo que entra a obras y caminos (con `obras_max`)

# ── Puro ────────────────────────────────────────────────────────────────────

## Lo que subió cada contador (puro): {tipo: n} con lo positivo de `now − before` (los nuevos cuentan enteros).
static func delta(now: Dictionary, before: Dictionary) -> Dictionary:
	var out := {}
	for k in now:
		var d := float(now[k]) - float(before.get(k, 0))
		if d > 0.0001: out[k] = snappedf(d, 0.01) if (now[k] is float) else int(round(d))
	return out

## Quién entró y quién salió (puro): `before` = {id: true} de la gente de antes; `now` = [{id, padres, edad}] la de ahora;
## `dead_ids` = {id: causa, o {causa, edad}} de los muertos que todavía no se contaron. Nació: tiene padres y menos de un
## año de vida; si no, llegó. Salió y está entre los muertos: murió de su causa; si no, se fue. El que entró y murió el
## mismo día (no estaba antes ni está ahora) cuenta las dos cosas: nació o llegó (por su edad) y murió (el revisor).
static func people_change(before: Dictionary, now: Array, dead_ids: Dictionary) -> Dictionary:
	var out := {"nac": 0, "lleg": 0, "fueron": 0, "muertes": {}}
	var here := {}
	for p in now:
		here[int(p.id)] = true
		if before.has(int(p.id)): continue
		if not (p.get("padres", []) as Array).is_empty() and float(p.get("edad", 99.0)) < 1.0:   # menos de un año de vida (un chico que llega con su familia, llegó)
			out.nac += 1
		else:
			out.lleg += 1
	for id in before:
		if here.has(int(id)): continue
		if dead_ids.has(int(id)):
			var cause := _cause_of(dead_ids[int(id)])
			out.muertes[cause] = int(out.muertes.get(cause, 0)) + 1
		else:
			out.fueron += 1
	for id in dead_ids:   # entró y murió entre dos registros
		if before.has(int(id)) or here.has(int(id)): continue
		var info = dead_ids[id]
		var cause := _cause_of(info)
		out.muertes[cause] = int(out.muertes.get(cause, 0)) + 1
		if info is Dictionary and float(info.get("edad", 99.0)) < 1.0: out.nac += 1
		else: out.lleg += 1
	return out

static func _cause_of(info) -> String:
	return String(info.get("causa", "?")) if info is Dictionary else String(info)

## La estación de un día, contada desde el principio (puro): 0 la primavera del año 1, 1 su verano… (7 días cada una).
static func season_index(d: int) -> int:
	return int(floor(float(maxi(d, 1) - 1) / float(GameClock.DAYS_PER_SEASON)))

## El nombre de una estación contada desde el principio ("Otoño del año 2").
static func season_name(i: int) -> String:
	return "%s del año %d" % [GameClock.SEASON_NAMES[posmod(i, 4)], int(i / 4) + 1]

## La gente al terminar la estación (puro): "Al terminar: 8 personas (1 chico, 6 adultos, 1 anciano)." Antes decía
## "1 chicos, 1 ancianos" (la partida jugada del 10-dic).
static func people_text(total: int, kids: int, adults: int, old: int) -> String:
	var n := func(k: int, one: String, many: String) -> String: return "%d %s" % [k, one if k == 1 else many]
	return "Al terminar: %s (%s, %s, %s)." % [n.call(total, "persona", "personas"), n.call(kids, "chico", "chicos"), n.call(adults, "adulto", "adultos"), n.call(old, "anciano", "ancianos")]

## Lo de una estación (puro): la suma de sus días. {dias, gente (la del último día), gente_min, gente_max, nac, lleg,
## fueron, muertes {causa: n}, hecho/usado/comido/podrido/quemado {tipo: n}, hay {tipo: n} (lo del último día)}.
static func season_sum(records: Array, i: int) -> Dictionary:
	var out := {"dias": 0, "gente": 0, "gente_min": 0, "gente_max": 0, "nac": 0, "lleg": 0, "fueron": 0, "muertes": {},
		"hecho": {}, "usado": {}, "comido": {}, "podrido": {}, "quemado": {}, "hay": {}}
	var first := true
	for r in records:
		if season_index(int(r.d)) != i: continue
		out.dias += 1
		var g := int(r.gente)
		out.gente = g
		out.gente_min = g if first else mini(out.gente_min, g)
		out.gente_max = g if first else maxi(out.gente_max, g)
		first = false
		for k in ["nac", "lleg", "fueron"]: out[k] = int(out[k]) + int(r.get(k, 0))
		for k in ["muertes", "hecho", "usado", "comido", "podrido", "quemado"]: _add_into(out[k], r.get(k, {}))
		if r.has("hay"): out.hay = (r.hay as Dictionary).duplicate()
	return out

## Las estaciones que tienen algún día anotado, de la primera a la última.
static func seasons_of(records: Array) -> Array:
	var out: Array = []
	for r in records:
		var i := season_index(int(r.d))
		if not out.has(i): out.append(i)
	return out

## Lo que pasó con cada cosa en una estación (puro), para la tabla: [{tipo, hecho, usado, comido, podrido, quemado, hay,
## tendencia}], solo las que se movieron o hay; tendencia = +1 si hay más que al empezar, −1 si menos, 0 igual.
## `hay_antes`: lo que había al terminar la estación de antes.
static func goods_rows(sum: Dictionary, hay_antes: Dictionary, trend := true) -> Array:
	var kinds := {}
	for k in ["hecho", "usado", "comido", "podrido", "quemado", "hay"]:
		for t in sum.get(k, {}): kinds[t] = true
	var out: Array = []
	for t in kinds:
		var hay := float(sum.hay.get(t, 0))
		var was := float(hay_antes.get(t, 0))
		var moved := float(sum.hecho.get(t, 0)) + float(sum.usado.get(t, 0)) + float(sum.comido.get(t, 0)) + float(sum.podrido.get(t, 0)) + float(sum.quemado.get(t, 0))
		if moved <= 0.0 and hay <= 0.0: continue
		out.append({"tipo": t, "hecho": sum.hecho.get(t, 0), "usado": sum.usado.get(t, 0), "comido": sum.comido.get(t, 0),
			"podrido": sum.podrido.get(t, 0), "quemado": sum.quemado.get(t, 0), "hay": int(hay), "tendencia": signi(int(round(hay - was))) if trend else 0})
	out.sort_custom(func(a, b): return String(a.tipo) < String(b.tipo))
	return out

static func _add_into(into: Dictionary, add: Dictionary) -> void:
	for k in add:
		var v = add[k]
		into[k] = (float(into.get(k, 0.0)) + float(v)) if v is float else int(into.get(k, 0)) + int(v)

# ── Leer la partida ──────────────────────────────────────────────────────────

## Los contadores de ahora (de Stocks y Sites): todos solo suben (`delta` descarta lo negativo). En `usado` no va lo
## perdido al demoler (Stocks.works_lost): eso entra por lo de las obras, que se cuenta aparte con `works_now` y su
## marca de máximo (`works_delta`). `roads` no se usa acá: queda por los que ya lo pasan.
static func counters(stocks: Stocks, sites: Sites, _roads: Roads = null) -> Dictionary:
	var spoiled: Dictionary = stocks.spoiled.duplicate() if stocks else {}
	if stocks:
		for k in stocks.spoiled_items: spoiled[k] = int(spoiled.get(k, 0)) + int(stocks.spoiled_items[k])
	var used: Dictionary = stocks.used.duplicate() if stocks else {}
	if stocks:
		for k in stocks.works_lost: used[k] = int(used.get(k, 0)) - int(stocks.works_lost[k])
	return {"hecho": stocks.produced.duplicate() if stocks else {}, "usado": used,
		"comido": stocks.eaten.duplicate() if stocks else {}, "podrido": spoiled,
		"quemado": {"leña": snappedf(sites.burned, 0.01), "carbon": snappedf(sites.burned_charcoal, 0.01)} if sites else {}}

## La gente como la lee `people_change`.
static func people_rows(people: Array, day: float) -> Array:
	return people.map(func(p): return {"id": p.id, "padres": p.parents, "edad": p.age(day)})

## Lo que está metido en obras, mejoras y caminos ahora, más lo que se perdió al demolerlas (puro): lo entregado menos lo
## que volvió a las pilas. Baja al cancelar, al demoler o al poner un portón sobre una empalizada a medio hacer. La
## piedra de un camino: la puesta (Roads.spent, solo sube) y la que espera en sus tramos.
static func works_now(stocks: Stocks, sites: Sites, roads: Roads = null) -> Dictionary:
	var out := {}
	if sites:
		for s in sites.sites:
			var got: Dictionary = s.get("llego", {})
			for k in got: out[k] = int(out.get(k, 0)) + maxi(int(got[k]), 0)
			if s.has("mejora"):
				var ugot: Dictionary = (s.mejora as Dictionary).get("llego", {})
				for k in ugot: out[k] = int(out.get(k, 0)) + maxi(int(ugot[k]), 0)
	if stocks:
		for k in stocks.works_lost: out[k] = int(out.get(k, 0)) + int(stocks.works_lost[k])
	if roads:
		var stone := roads.spent
		for r in roads.roads:
			for t in r.tramos: stone += int(t.get("piedra", 0))
		if stone > 0: out["piedra"] = int(out.get("piedra", 0)) + stone
	return out

## Lo que entró a obras desde el registro de antes (puro; actualiza `peak`): solo lo que pasa la marca de máximo, lo más
## que llegó a haber metido en obras de cada cosa. Lo que vuelve a una pila deja la marca arriba, y lo próximo que se
## entregue la rellena sin contarse: lo que va y vuelve no se cuenta dos veces, y lo que vuelve no tapa lo que se usó
## ese día en otra cosa (la revisión de la fase 8: con lo de HOY en las obras, cancelar tapaba lo usado; con un contador
## de entregas, lo devuelto quedaba usado para siempre: 78 troncos anotados con 42 en las obras).
static func works_delta(now: Dictionary, peak: Dictionary) -> Dictionary:
	var out := {}
	for k in now:
		var d := int(now[k]) - int(peak.get(k, 0))
		if d > 0:
			out[k] = d
			peak[k] = int(now[k])
	return out

## Un libro guardado antes de contar las obras (versión 1): lo que ya estaba en obras al cargar no se cuenta como usado
## esa noche (sin esto entraba todo de golpe), y un `usado` de la rama de Gemini, que traía lo de las obras adentro, se
## recorta a lo de ahora (si no, daba negativo y tapaba lo usado hasta pasarlo). Main lo llama apenas carga.
func rebase_works(stocks: Stocks, sites: Sites, roads: Roads = null) -> void:
	if not _rebase_works: return
	_rebase_works = false
	_works_peak = works_now(stocks, sites, roads)
	var now: Dictionary = counters(stocks, sites, roads).usado
	var base: Dictionary = (_last.get("usado", {}) as Dictionary).duplicate()
	for k in base: base[k] = mini(int(base[k]), int(now.get(k, 0)))
	_last["usado"] = base

## La foto de partida: la gente y los contadores al arrancar (o al cargar una partida sin cuentas): lo de antes no se
## cuenta como nacido, llegado ni hecho hoy. Los muertos de antes (una partida vieja) van a lo de toda la partida (el
## revisor: la página de las muertes decía "nadie" y listaba muertos), y lo que había en las pilas queda de base.
func start(people: Array, stocks: Stocks, sites: Sites, dead: Array = [], roads: Roads = null) -> void:
	_ids.clear()
	for p in people: _ids[int(p.id)] = true
	_last = counters(stocks, sites, roads)
	_works_peak = works_now(stocks, sites, roads)   # lo que ya estaba en obras no es de hoy
	var om: Dictionary = older.get("muertes", {})
	for d in dead:
		if bool(d.get("enemigo", false)) or _dead_seen.has(int(d.id)): continue
		_dead_seen[int(d.id)] = true
		var cause := String(d.get("causa", "?"))
		om[cause] = int(om.get(cause, 0)) + 1
	older["muertes"] = om
	_hay0 = _piles_now(stocks, sites)
	_started = true

static func _piles_now(stocks: Stocks, sites: Sites = null) -> Dictionary:
	var out := {}
	if stocks != null:
		for p in stocks.piles:
			if int(p.n) > 0 and not bool(p.get("cerrada", false)): out[p.tipo] = int(out.get(p.tipo, 0)) + int(p.n)
		for k in stocks.loose:
			if int(stocks.loose[k]) > 0: out[k] = int(out.get(k, 0)) + int(stocks.loose[k])
	if sites != null:   # también lo guardado en despensas de casas, puestos de mercado y carboneras (fase 8 de Gemini)
		for s in sites.sites:
			if Sites.is_store(s):
				var pantry := Sites.pantry_of(s)
				for k in pantry:
					if int(pantry[k]) > 0: out[k] = int(out.get(k, 0)) + int(pantry[k])
				var fw := int(round(Sites.firewood_of(s)))
				if fw > 0: out["leña"] = int(out.get("leña", 0)) + fw
				var ch := int(round(Sites.charcoal_of(s)))
				if ch > 0: out["carbon"] = int(out.get("carbon", 0)) + ch
			elif bool(Sites.BUILDINGS[s.tipo].get("carbonera", false)):
				var load_n := int(round(float(s.get("carga", 0))))
				if load_n > 0: out["leña"] = int(out.get("leña", 0)) + load_n
			elif int(s.get("colgado", 0)) > 0:   # el pescado colgado del secadero (10-dic)
				out["pescado_fresco"] = int(out.get("pescado_fresco", 0)) + int(s.colgado)
	return out

## Lo que había al empezar la estación `i` (para la flechita): lo del último día de la estación de antes; en la primera
## estación del libro, lo de la foto de partida; si eso se perdió (los días viejos ya no se guardan), null: sin flechita.
func hay_before(i: int) -> Variant:
	for k in range(days.size() - 1, -1, -1):
		var r: Dictionary = days[k]
		if Ledger.season_index(int(r.d)) < i and r.has("hay"): return r.hay
	return null if bool(older.get("recortado", false)) else _hay0

## ¿Ya tiene la foto de partida?
func started() -> bool:
	return _started

## Anota el día `day` que terminó. Devuelve el registro.
func record(day: int, people: Array, dead: Array, stocks: Stocks, sites: Sites, roads: Roads = null) -> Dictionary:
	if not _started: start(people, stocks, sites, dead, roads)
	var unseen := {}
	for d in dead:
		if bool(d.get("enemigo", false)) or _dead_seen.has(int(d.id)): continue
		unseen[int(d.id)] = {"causa": String(d.get("causa", "?")), "edad": float(d.get("edad", 99.0))}
	var ch := people_change(_ids, people_rows(people, float(day)), unseen)
	for id in unseen: _dead_seen[int(id)] = true   # contados: el que estaba y el que entró y murió el mismo día
	rebase_works(stocks, sites, roads)   # por si nadie lo llamó al cargar (Main lo llama apenas termina de cargar)
	var now := counters(stocks, sites, roads)
	var r := {"d": day, "gente": people.size(), "ninos": 0, "adultos": 0, "ancianos": 0, "nac": ch.nac, "lleg": ch.lleg,
		"fueron": ch.fueron, "muertes": ch.muertes, "hay": {}}
	for p in people:
		var st := String(p.stage(float(day)))
		var key: String = {"nino": "ninos", "anciano": "ancianos"}.get(st, "adultos")
		r[key] = int(r[key]) + 1
	for k in ["hecho", "usado", "comido", "podrido", "quemado"]: r[k] = delta(now.get(k, {}), _last.get(k, {}))
	var works := works_delta(works_now(stocks, sites, roads), _works_peak)   # lo que entró a obras (fase 8 de Gemini, con la marca de máximo)
	for k in works: r.usado[k] = int(r.usado.get(k, 0)) + int(works[k])
	r.hay = _piles_now(stocks, sites)
	if not days.is_empty() and season_index(int(days.back().d)) == season_index(day): days.back().erase("hay")   # lo que hay, solo en el último día de cada estación (lo único que se lee; el guardado pesa menos)
	_last = now
	_ids.clear()
	for p in people: _ids[int(p.id)] = true
	days.append(r)
	while days.size() > KEEP_DAYS:   # lo más viejo se suma aparte (la gente que pasó por la aldea)
		var old: Dictionary = days.pop_front()
		older["recortado"] = true
		for k in ["nac", "lleg", "fueron"]: older[k] = int(older.get(k, 0)) + int(old.get(k, 0))
		var om: Dictionary = older.get("muertes", {})
		_add_into(om, old.get("muertes", {}))
		older["muertes"] = om
	return r

## Lo de toda la partida (puro con lo guardado): nacieron, llegaron, se fueron y las muertes por causa.
func totals() -> Dictionary:
	var out := {"nac": int(older.get("nac", 0)), "lleg": int(older.get("lleg", 0)), "fueron": int(older.get("fueron", 0)),
		"muertes": (older.get("muertes", {}) as Dictionary).duplicate()}
	for r in days:
		for k in ["nac", "lleg", "fueron"]: out[k] = int(out[k]) + int(r.get(k, 0))
		_add_into(out.muertes, r.get("muertes", {}))
	return out

# ── Guardar y cargar (sección "cuentas") ─────────────────────────────────────

## Un registro leído del JSON (puro): los números vuelven enteros, salvo lo quemado (atados y bolsas con decimales).
static func _whole(r: Dictionary) -> Dictionary:
	var out := {}
	for k in r:
		var v = r[k]
		if v is Dictionary:
			var sub := {}
			for t in v: sub[t] = float(v[t]) if k == "quemado" else int(round(float(v[t])))
			out[k] = sub
		elif (v is float or v is int) and k != "recortado": out[k] = int(round(float(v)))
		else: out[k] = v
	return out

func save_state() -> Dictionary:
	return {"dias": days.duplicate(true), "antes": older.duplicate(true), "gente": _ids.keys(), "muertos": _dead_seen.keys(),
		"contadores": _last.duplicate(true), "empezado": _started, "inicio_hay": _hay0.duplicate(), "obras_max": _works_peak.duplicate(), "version": VERSION}

func load_state(d: Dictionary) -> void:
	days.clear()
	var ds = d.get("dias", [])
	if ds is Array:
		for r in ds:
			if r is Dictionary and r.has("d"): days.append(_whole(r))
	older = _whole(d.antes) if d.get("antes") is Dictionary else {}
	_ids.clear()
	for id in d.get("gente", []): _ids[int(id)] = true
	_dead_seen.clear()
	for id in d.get("muertos", []): _dead_seen[int(id)] = true
	_last = (d.get("contadores", {}) as Dictionary).duplicate(true) if d.get("contadores") is Dictionary else {}
	_started = d.get("empezado", false) == true
	_rebase_works = _started and int(d.get("version", 1)) < VERSION
	_works_peak.clear()
	var wm = d.get("obras_max", {})
	if wm is Dictionary:
		for k in wm: _works_peak[k] = maxi(int(round(float(wm[k]))), 0)
	_hay0 = {}
	var h0 = d.get("inicio_hay", {})
	if h0 is Dictionary:
		for k in h0: _hay0[k] = int(round(float(h0[k])))
