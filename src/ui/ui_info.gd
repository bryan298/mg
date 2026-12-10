class_name UIInfo
extends RefCounted
## Lo puro de la interfaz de información (la tanda del 10-dic, pedido del usuario): el historial de avisos,
## cuánto falta para el invierno, la insignia de pocos peones, el desglose del ánimo de cada uno, los
## filtros de la lista de la gente, el siguiente edificio del mismo tipo y la ayuda de teclas. Todo con
## pruebas (test/unit/test_tanda_info.gd); los nodos solo lo muestran.

# ── El historial de avisos ───────────────────────────────────────────────────

const LOG_MAX: int = 60   ## los últimos que se guardan para releer

## Anota un aviso en el historial (el más nuevo primero), con su día, su hora y su lugar (Vector3.INF: sin
## lugar). El mismo texto que el último no se repite: se renueva (día, hora y lugar) y cuenta las veces.
static func log_push(hist: Array, text: String, kind: String, at: Vector3, day: int, hour: float, cap: int = LOG_MAX) -> void:
	if text.strip_edges() == "": return
	if not hist.is_empty() and String(hist[0].text) == text:
		var e: Dictionary = hist[0]
		e.day = day
		e.hour = hour
		e.at = at
		e.kind = kind
		e.n = int(e.n) + 1
		return
	hist.push_front({"text": text, "kind": kind, "at": at, "day": day, "hour": hour, "n": 1})
	while hist.size() > cap: hist.pop_back()

## ¿El aviso tiene un lugar al que llevar la cámara?
static func has_place(at: Vector3) -> bool:
	return at != Vector3.INF and is_finite(at.x) and is_finite(at.z)

## Cuándo fue, en palabras: "Día 3 de verano · 14:20".
static func log_when(e: Dictionary) -> String:
	return "%s · %s" % [TopBar.day_text(int(e.day)), TopBar.hour_text(float(e.hour))]

# ── El invierno ──────────────────────────────────────────────────────────────

## Cuántos días faltan para que llegue el invierno o, en invierno, para que termine (puro): el primer día
## de la estación que viene menos hoy. El año son 4 estaciones de GameClock.DAYS_PER_SEASON días.
static func winter_days(day: int) -> int:
	var d := maxi(day, 1)
	var per_year := GameClock.DAYS_PER_SEASON * 4
	var year_start := (GameClock.year_of(d) - 1) * per_year + 1
	if GameClock.season_of(d) == 3: return year_start + per_year - d   # el primer día de la primavera
	return year_start + GameClock.DAYS_PER_SEASON * 3 - d                # el primer día del invierno

## Lo que dice la barra: "El invierno llega en 5 días", "…llega mañana"; en invierno, "…termina en 3 días".
static func winter_text(day: int) -> String:
	var n := winter_days(day)
	var when := "mañana" if n == 1 else "en %d días" % n
	return ("El invierno termina " if GameClock.season_of(day) == 3 else "El invierno llega ") + when

# ── Pocos peones ─────────────────────────────────────────────────────────────

## El porqué de la insignia de pocos peones (puro): "" si hay al menos Jobs.KEEP_FREE libres (o no hay nadie).
static func peon_badge(idle: int, people_n: int) -> String:
	if people_n <= 0 or idle >= Jobs.KEEP_FREE: return ""
	return ("%s (conviene dejar al menos %d sin puesto).\nLos peones acarrean, construyen y juntan lo que marcás: sin ellos las obras no avanzan.\nBajá algún cupo en Oficios (P) o hacé lugar para que venga más gente." %
		["No queda ningún peón libre" if idle <= 0 else ("Queda un solo peón libre" if idle == 1 else "Quedan %d peones libres" % idle), Jobs.KEEP_FREE])

# ── El ánimo de cada uno ─────────────────────────────────────────────────────

## Lo que suma y lo que resta de su ánimo (puro): `parts` es Needs.mood_parts ([clave, texto, cuánto]).
## Devuelve {"suma": [[texto, valor]…], "resta": [[texto, valor]…]}, lo que más pesa primero; lo que mueve
## menos de 1 punto no se nombra.
static func mood_breakdown(parts: Array) -> Dictionary:
	var up: Array = []
	var down: Array = []
	for e in parts:
		var v := float(e[2])
		if absf(v) < 1.0: continue
		if v > 0.0: up.append([String(e[1]), v])
		else: down.append([String(e[1]), v])
	var by_size := func(a, b): return absf(float(a[1])) > absf(float(b[1]))
	up.sort_custom(by_size)
	down.sort_custom(by_size)
	return {"suma": up, "resta": down}

## El desglose en dos renglones para la ficha: "Le suma: comida variada +8" y "Le resta: hambre −12, frío −5".
static func mood_lines(parts: Array) -> String:
	var b := mood_breakdown(parts)
	var fmt := func(list: Array, sign: String) -> String:
		return ", ".join(list.map(func(e): return "%s %s%d" % [String(e[0]).to_lower(), sign, roundi(absf(float(e[1])))]))
	var lines: PackedStringArray = []
	lines.append("Le suma: " + (fmt.call(b.suma, "+") if not b.suma.is_empty() else "nada"))
	lines.append("Le resta: " + (fmt.call(b.resta, "−") if not b.resta.is_empty() else "nada"))
	return "\n".join(lines)

# ── La lista de la gente ─────────────────────────────────────────────────────

const FILTERS := [["todos", "Todos"], ["enfermos", "Enfermos"], ["sin_casa", "Sin casa"], ["sin_puesto", "Sin puesto"]]

## Quiénes muestra la lista (puro): los que tienen `query` en el nombre (sin importar mayúsculas ni
## tildes), con el filtro `mode` ("todos", "enfermos", "sin_casa", "sin_puesto" u "oficio" con su `tipo`).
## `job_tipos`: id de la obra → tipo (el puesto de cada uno). "Sin puesto" es el que puede trabajar y no
## tiene puesto: no los chicos. Por nombre.
static func filter_people(list: Array, query: String, mode: String, tipo: String, job_tipos: Dictionary, day: float) -> Array:
	var q := fold(query.strip_edges())
	var out: Array = []
	for p in list:
		if q != "" and not q in fold(p.name): continue
		match mode:
			"enfermos":
				if p.sick == "": continue
			"sin_casa":
				if p.home >= 0: continue
			"sin_puesto":
				if p.job >= 0 or p.in_cradle or p.stage(day) == "nino": continue
			"oficio":
				if p.job < 0 or String(job_tipos.get(p.job, "")) != tipo: continue
		out.append(p)
	out.sort_custom(func(a, b): return fold(a.name) < fold(b.name))
	return out

## Minúsculas y sin tildes (para buscar "maria" y encontrar a María).
static func fold(s: String) -> String:
	var t := s.to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"]]:
		t = t.replace(pair[0], pair[1])
	return t

# ── El siguiente del mismo tipo ──────────────────────────────────────────────

## El edificio del mismo tipo que `id` que sigue (dir 1) o el anterior (dir -1), por id y dando la vuelta
## (puro). `list`: las obras (Sites.sites). -1 si `id` no está; él mismo si es el único de su tipo.
static func next_same(list: Array, id: int, dir: int) -> int:
	var tipo := ""
	for s in list:
		if int(s.id) == id: tipo = String(s.tipo)
	if tipo == "": return -1
	var ids: Array = []
	for s in list:
		if String(s.tipo) == tipo: ids.append(int(s.id))
	ids.sort()
	var i := ids.find(id)
	return int(ids[posmod(i + (1 if dir >= 0 else -1), ids.size())])

## Cuántos hay del mismo tipo que `id` (puro): los ◀ ▶ se ven desde dos.
static func same_count(list: Array, id: int) -> int:
	var tipo := ""
	for s in list:
		if int(s.id) == id: tipo = String(s.tipo)
	if tipo == "": return 0
	return list.filter(func(s): return String(s.tipo) == tipo).size()

# ── La ayuda de teclas ───────────────────────────────────────────────────────

## Las teclas que no salen de una tabla (escritas acá: si cambia una, cambiar acá también).
const FIXED_KEYS := [
	["W A S D", "Mover la cámara"], ["Q · E", "Girar la cámara"], ["Rueda", "Acercar y alejar (construyendo: girar la obra)"], ["Botón del medio", "Girar la cámara con el mouse"],
	["Clic", "Elegir a alguien o un edificio"], ["Clic derecho", "Salir de la herramienta (o deshacer el último punto)"],
	["H", "Cosechar: marcar árboles, matas y piedras"], ["C", "Campos (con una granja)"],
	["R", "Caminos (construyendo: girar la obra)"], ["Alt · Ctrl", "Construyendo: girar libre, sin enganche"], ["Ctrl · Cmd", "Construyendo: soltar el imán a los caminos"],
	["Enter", "Terminar un camino, un campo o una empalizada"], ["P", "Oficios"], ["Tab", "Cuentas"],
	["F2", "La gente"], ["F3", "Barras de vida"], ["F5", "Guardado rápido"], ["F9", "Cargar el guardado rápido"], ["F7", "Forzar o cortar una tormenta (pruebas)"],
	["F8", "Panel de pruebas"], ["Esc", "Cerrar lo abierto o la pausa"]]

## Todas las teclas (puro): las de construir salen de `options` (BuildTool.OPTIONS: [tipo, "Nombre (L)",
## tecla]) y después las fijas. [[tecla, qué hace]].
static func key_help(options: Array) -> Array:
	var out: Array = []
	for o in options:
		if int(o[2]) == KEY_NONE: continue
		var name := String(o[1])
		var cut := name.rfind(" (")
		if cut > 0: name = name.substr(0, cut)
		out.append([OS.get_keycode_string(int(o[2])), "Construir: " + name.to_lower()])
	return out + FIXED_KEYS.duplicate(true)
