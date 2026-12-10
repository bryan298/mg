class_name SaveGame
extends RefCounted
## El formato de una partida guardada (puro, con tests). No toca archivos (eso es
## SaveStore) ni nodos (eso es SaveFlow): arma el diccionario, lo pasa a texto, lo lee de
## vuelta, lo migra y lo revisa.
##
## Una partida es JSON legible:
##   {
##     "formato": "salmar-partida", "version": 1, "guardada": "2026-12-02 20:51:00",
##     "resumen": {dia, hora, estacion, anio, semilla, jugado_s},   ← para la lista de partidas
##     "mundo": {semilla, generador, vegetacion (la versión del reparto: VegetationPlanner.VERSION), huella_isla, huella_vegetacion},
##     "secciones": {"reloj": {...}, "clima": {...}, "camara": {...}, ...}
##   }
## El mundo NO se guarda: sale entero de la semilla. Se guardan la semilla, la versión del
## generador y dos huellas (de la isla y de la vegetación) para avisar si al cargar la isla
## salió distinta (otra versión del juego). Cada sistema guarda lo suyo en su sección
## (save_state / load_state, ver docs/ARQUITECTURA.md, "Guardar y cargar").
##
## Reglas del formato:
##   - Cada lectura tiene su valor por defecto y su tipo (`num`, `whole`, `text`, `flag`,
##     `vec2`): una sección vieja, incompleta o tocada a mano nunca rompe la carga.
##   - Los enteros de 64 bits (el estado de un RandomNumberGenerator) van como texto: JSON
##     los guarda como double y perdería los últimos dígitos.
##   - Una partida de una versión más nueva que el juego no se carga; una más vieja pasa por
##     `migrations()`, de a una versión por vez.

const FORMAT := "salmar-partida"
const VERSION: int = 1

## Migraciones: versión de origen → función que la lleva a la siguiente (Callable que recibe
## y devuelve la partida). Vacía mientras haya una sola versión del formato. Al cambiar algo,
## se sube VERSION y se agrega acá la que convierte lo viejo, con su test.
static func migrations() -> Dictionary:
	return {}

## Arma la partida con las secciones de cada sistema.
static func build(sections: Dictionary, world: Dictionary, day: int, hour: float, played_s: float, name: String = "") -> Dictionary:
	var gente = sections.get("gente", {})
	return {
		"formato": FORMAT,
		"version": VERSION,
		"guardada": Time.get_datetime_string_from_system(false, true),
		"resumen": {"dia": day, "hora": snappedf(hour, 0.001), "estacion": GameClock.SEASON_NAMES[GameClock.season_of(day)],
			"anio": GameClock.year_of(day), "semilla": int(world.get("semilla", 0)), "jugado_s": snappedf(played_s, 0.1),
			"nombre": name, "gente": (gente.get("personas", []) as Array).size() if gente is Dictionary and gente.get("personas") is Array else -1},   # la lista de partidas (8-dic)
		"mundo": world.duplicate(true),
		"secciones": sections.duplicate(true),
	}

static func to_text(data: Dictionary) -> String:
	return JSON.stringify(data, "\t", false)

## Lee una partida de texto: {ok, data, error}. Revisa que sea una partida, la versión, y la
## migra a la de hoy.
static func parse(text: String, migs = null, version: int = VERSION) -> Dictionary:
	var table: Dictionary = migs if migs is Dictionary else migrations()
	var json := JSON.new()
	if text.strip_edges() == "" or json.parse(text) != OK:
		return _fail("está dañada o cortada (no es JSON válido)")
	var data = json.data
	if not data is Dictionary or data.get("formato", "") != FORMAT:
		return _fail("no es una partida de Salmar")
	var v := whole(data, "version", 0)
	if v > version:
		return _fail("es de una versión más nueva del juego (formato %d; este juego lee hasta el %d)" % [v, version])
	while v < version:
		if not table.has(v):
			return _fail("es de una versión vieja (formato %d) que ya no se puede convertir" % v)
		data = (table[v] as Callable).call(data)
		v += 1
		data["version"] = v
	data["version"] = v   # entero (JSON lo devuelve como decimal)
	if not data.get("secciones") is Dictionary:
		return _fail("le faltan las secciones")
	if seed_of(data) <= 0:
		return _fail("no dice con qué semilla se armó la isla")
	return {"ok": true, "data": data, "error": ""}

static func _fail(why: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": why}

## La semilla con la que se rearma la isla.
static func seed_of(data: Dictionary) -> int:
	return whole(data.get("mundo", {}), "semilla", 0)

## Lo que se guarda del mundo: semilla, versión del generador y las huellas.
## `vegetacion`: la versión del reparto (VegetationPlanner.VERSION; sin ella, la 1: las partidas de antes de los pedreros).
static func world_info(seed: int, t: TerrainData, plan: Dictionary, veg_version: int = VegetationPlanner.VERSION) -> Dictionary:
	return {"semilla": seed, "generador": IslandGenerator.VERSION, "vegetacion": veg_version,
		"huella_isla": terrain_fingerprint(t), "huella_vegetacion": plan_fingerprint(plan)}

## Avisos al cargar si el mundo que salió de la semilla no es el que se guardó.
static func check_world(saved: Dictionary, now: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if whole(saved, "generador", -1) != whole(now, "generador", -2):
		out.append("Esta partida se guardó con otra versión del generador de la isla (%d; ahora %d): la isla puede salir distinta." % [whole(saved, "generador", 0), whole(now, "generador", 0)])
	elif text(saved, "huella_isla") != text(now, "huella_isla"):
		out.append("La isla salió distinta de la que se guardó (misma semilla): el generador cambió.")
	if text(saved, "huella_vegetacion") != "" and text(saved, "huella_vegetacion") != text(now, "huella_vegetacion"):
		out.append("La vegetación salió distinta de la que se guardó (misma semilla).")
	return out

## Huella de la isla: alturas y nivel del agua cada 8 vértices, redondeados a 10 cm (así un
## centésimo de diferencia en los decimales de otra máquina no la cambia).
static func terrain_fingerprint(t: TerrainData) -> String:
	var q := PackedInt32Array()
	var wl: PackedFloat32Array = t.layers.get("water_level", PackedFloat32Array())
	for iz in range(0, t.size + 1, 8):
		for ix in range(0, t.size + 1, 8):
			var i := t.idx(ix, iz)
			q.append(roundi(t.heights[i] * 10.0))
			q.append(roundi((wl[i] if wl.size() == t.heights.size() else t.sea_level) * 10.0))
	return _sha1(q.to_byte_array())

## Huella de la vegetación: cuántas piezas de cada tipo y dónde está una de cada 50.
static func plan_fingerprint(plan: Dictionary) -> String:
	var keys := plan.keys().filter(func(k): return plan[k] is Array)
	keys.sort()
	var parts := PackedStringArray()
	for k in keys:
		var list: Array = plan[k]
		var s := "%s:%d" % [k, list.size()]
		for i in range(0, list.size(), 50):
			var o: Vector3 = (list[i] as Transform3D).origin if list[i] is Transform3D else Vector3.ZERO
			s += ",%d/%d" % [roundi(o.x * 10.0), roundi(o.z * 10.0)]
		parts.append(s)
	return _sha1(";".join(parts).to_utf8_buffer())

static func _sha1(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA1)
	h.update(bytes)
	return h.finish().hex_encode()

## "Día 23 · Invierno (año 1) · 15:15 · semilla 1234": para la lista de partidas.
## Lo que dice la fila de una partida (8-dic, panel 4 de docs/referencias/inicio/inicio_1.jpg; puro): el nombre que le
## puso el jugador (o el de la ranura), la estación y el año, y cuánta gente tenía (-1: de antes de anotarlo).
static func row_of(slot: String, data: Dictionary) -> Dictionary:
	var r: Dictionary = data.get("resumen", {})
	var name := text(r, "nombre", "")
	if name == "": name = {"auto": "Autoguardado", "rapido": "Guardado rápido"}.get(slot, slot.replace("_", " ").capitalize())
	return {"nombre": name, "fecha": "%s, año %d · día %d" % [text(r, "estacion", "?").capitalize(), whole(r, "anio", 1), whole(r, "dia", 1)], "gente": whole(r, "gente", -1)}

static func summary(data: Dictionary) -> String:
	var r: Dictionary = data.get("resumen", {})
	var h := num(r, "hora", 0.0)
	var m := int(round(fposmod(h, 24.0) * 60.0)) % (24 * 60)
	return "Día %d · %s (año %d) · %02d:%02d · semilla %d" % [whole(r, "dia", 1), text(r, "estacion", "?"),
		whole(r, "anio", 1), m / 60, m % 60, whole(r, "semilla", 0)]

# ── Lecturas con tipo y valor por defecto ──────────────────────────────────

static func num(d, key: String, default: float = 0.0) -> float:
	if not d is Dictionary: return default
	var v = d.get(key, default)
	return float(v) if (v is float or v is int) and is_finite(float(v)) else default

static func whole(d, key: String, default: int = 0) -> int:
	if not d is Dictionary: return default
	var v = d.get(key, default)
	if v is int: return v
	if v is float and is_finite(v): return int(round(v))
	if v is String and v.is_valid_int(): return v.to_int()
	return default

static func text(d, key: String, default: String = "") -> String:
	if not d is Dictionary: return default
	var v = d.get(key, default)
	return v if v is String else default

static func flag(d, key: String, default: bool = false) -> bool:
	if not d is Dictionary: return default
	var v = d.get(key, default)
	return v if v is bool else default

static func vec2(d, key: String, default := Vector2.ZERO) -> Vector2:
	if not d is Dictionary: return default
	var v = d.get(key)
	if v is Array and v.size() == 2 and (v[0] is float or v[0] is int) and (v[1] is float or v[1] is int):
		return Vector2(float(v[0]), float(v[1]))
	return default

## Un entero de 64 bits como texto (ver la regla de arriba).
static func big(value: int) -> String:
	return str(value)
