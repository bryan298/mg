class_name SaveStore
extends RefCounted
## Las partidas en el disco (con tests). Cada partida es un archivo `<ranura>.json`.
##
## Lo que cuida, porque el juego viejo lo perdió:
##   - **Escribir sin romper lo que había:** primero a `<ranura>.json.tmp`, se relee para
##     comprobar que quedó entero, la partida anterior pasa a `<ranura>.json.bak` y recién
##     entonces el `.tmp` toma su lugar. Si se corta la luz a la mitad, queda la de antes.
##   - **Leer con respaldo:** si la partida está dañada, se carga el `.bak` y se avisa.
##   - **Carpetas separadas:** el juego guarda en `user://salmar/partidas/`. Lo que corre
##     con `-s` (las sondas y las pruebas) guarda en `user://salmar/sondas/`, solo, sin
##     depender de que cada sonda se acuerde: así nunca pisan una partida del jugador.
##     (Las partidas del juego viejo, en `user://saves/`, ni se tocan.)
##   - **Nombres de ranura seguros:** solo letras minúsculas, números y guión bajo.

const GAME_DIR := "user://salmar/partidas"
const PROBE_DIR := "user://salmar/sondas"
const EXT := ".json"

## La carpeta de las partidas de esta ejecución.
static func base_dir() -> String:
	return dir_for(OS.get_cmdline_args())

## La carpeta según los argumentos de la línea de comandos (puro): con `-s` / `--script`
## (sondas y pruebas), la de las sondas. Con `SALMAR_SONDAS=nombre` en el entorno, la de las sondas
## lleva ese nombre (`user://salmar/sondas_nombre`): dos sesiones que corren sondas a la vez en la
## misma máquina no se pisan las partidas.
static func dir_for(args: PackedStringArray, tag: String = OS.get_environment("SALMAR_SONDAS")) -> String:
	if not ("-s" in args or "--script" in args): return GAME_DIR
	return PROBE_DIR + ("_" + tag if valid_slot(tag) else "")

static func valid_slot(slot: String) -> bool:
	if slot.length() < 1 or slot.length() > 32: return false
	for c in slot:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_": return false
	return true

static func path_of(slot: String, dir: String = "") -> String:
	return (dir if dir != "" else base_dir()).path_join(slot + EXT)

## Guarda el texto de una partida en una ranura. OK, o el error.
static func write(slot: String, content: String, dir: String = "") -> Error:
	if not valid_slot(slot): return ERR_INVALID_PARAMETER
	var d := dir if dir != "" else base_dir()
	var mk := DirAccess.make_dir_recursive_absolute(d)
	if mk != OK and not DirAccess.dir_exists_absolute(d): return mk
	var path := path_of(slot, d)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return FileAccess.get_open_error()
	f.store_string(content)
	f.close()
	# ¿Quedó entero? (disco lleno, permisos)
	if FileAccess.get_file_as_string(tmp) != content:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"): DirAccess.remove_absolute(path + ".bak")
		var rb := DirAccess.rename_absolute(path, path + ".bak")
		if rb != OK:
			DirAccess.remove_absolute(tmp)
			return rb
	return DirAccess.rename_absolute(tmp, path)

## Lee una ranura: {ok, data, error, from_backup}. Si la partida está dañada, prueba el
## respaldo (.bak); `error` dice qué tenía la principal.
static func read(slot: String, dir: String = "") -> Dictionary:
	if not valid_slot(slot): return {"ok": false, "data": {}, "error": "nombre de ranura inválido", "from_backup": false}
	var path := path_of(slot, dir)
	var main := _read_file(path)
	if main.ok:
		main["from_backup"] = false
		return main
	var bak := _read_file(path + ".bak")
	if bak.ok:
		bak["from_backup"] = true
		bak["error"] = main.error
		return bak
	main["from_backup"] = false
	return main

static func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "data": {}, "error": "no hay partida guardada ahí"}
	return SaveGame.parse(FileAccess.get_file_as_string(path))

static func exists(slot: String, dir: String = "") -> bool:
	return valid_slot(slot) and FileAccess.file_exists(path_of(slot, dir))

## Borra una ranura y su respaldo.
static func remove(slot: String, dir: String = "") -> void:
	if not valid_slot(slot): return
	var path := path_of(slot, dir)
	for p in [path, path + ".bak", path + ".tmp", thumb_path(slot, dir)]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)

## Las partidas de la carpeta, de la más nueva a la más vieja: {slot, ok, resumen, guardada,
## error, from_backup}. Una dañada figura igual, con su error.
## La ranura de un nombre que escribe el jugador (8-dic; puro): "Bahía del Norte 2" → "bahia_del_norte_2". Sin tildes ni
## eñes, lo demás a "_", hasta 32 letras; vacío → "partida". Las del juego ("auto", "rapido") no se pisan desde acá.
const RESERVED := ["auto", "rapido"]
static func slot_for_name(name: String) -> String:
	var plain := name.strip_edges().to_lower()
	for pair in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]: plain = plain.replace(pair[0], pair[1])
	var out := ""
	for c in plain:
		var ok := (c >= "a" and c <= "z") or (c >= "0" and c <= "9")
		if ok: out += c
		elif not out.ends_with("_") and out != "": out += "_"
	out = out.trim_suffix("_").left(32).trim_suffix("_")
	if out == "": out = "partida"
	if RESERVED.has(out): out += "_1"
	return out

## La foto chica de una partida (8-dic: la lista de la portada), al lado de su archivo. "" si no tiene.
static func thumb_path(slot: String, dir: String = "") -> String:
	return (dir if dir != "" else base_dir()).path_join(slot + ".png")
static func thumb_of(slot: String, dir: String = "") -> String:
	var p := thumb_path(slot, dir)
	return p if FileAccess.file_exists(p) else ""

static func list(dir: String = "") -> Array:
	var d := dir if dir != "" else base_dir()
	var out: Array = []
	if not DirAccess.dir_exists_absolute(d): return out
	for f in DirAccess.get_files_at(d):
		if not f.ends_with(EXT): continue
		var slot := f.trim_suffix(EXT)
		if not valid_slot(slot): continue
		var r := read(slot, d)
		out.append({"slot": slot, "ok": r.ok, "error": r.error, "from_backup": r.get("from_backup", false),
			"resumen": SaveGame.summary(r.data) if r.ok else "", "guardada": SaveGame.text(r.data, "guardada"),
			"fila": SaveGame.row_of(slot, r.data) if r.ok else {"nombre": slot, "fecha": "dañada: " + String(r.error), "gente": -1},
			"foto": thumb_of(slot, d)})
	out.sort_custom(func(a, b): return a.guardada > b.guardada)
	return out
