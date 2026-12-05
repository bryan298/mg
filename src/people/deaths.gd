class_name Deaths
extends RefCounted
## Los muertos (paso 11.5·4, decidido con el usuario el 4-dic, docs/ALDEANOS.md 5.14 y 5.19;
## referencia docs/referencias/fase11/vida_7_cementerio.jpg). Cuando alguien muere, el cuerpo queda
## donde murió, envuelto en su mortaja (BodiesView), hasta que lo entierran (parte c). Acá queda cada
## uno con lo que va a decir su lápida y lo que lee la Crónica: el nombre, el sexo, cuándo nació,
## cuándo murió y de qué, dónde está el cuerpo y su tumba (-1: sin enterrar). Se guarda en "muertos".

var dead: Array = []                  ## [{id, nombre, sexo, nacio, murio, causa, edad, pos: Vector3, giro, tumba, obra, enemigo}]
## `tumba`: -1 sin enterrar, el lugar del cementerio `obra`, o PIT (en la fosa común `obra`). `llevado`
## (no se guarda): alguien lo tiene al hombro y no se dibuja en el suelo (11.5·4c).
const PIT: int = -2

signal changed                        ## murió alguien o lo enterraron (el dibujo)

## Anota a quien acaba de morir, con el cuerpo en `at` (y `yaw`). Devuelve su registro.
func add(p: Person, cause: String, day: float, at: Vector3, yaw: float) -> Dictionary:
	var d := {"id": p.id, "nombre": p.name, "sexo": p.sex, "nacio": p.born, "murio": day, "causa": cause,
		"edad": p.age(day), "pos": at, "giro": yaw, "tumba": -1}
	dead.append(d)
	changed.emit()
	return d

func get_dead(id: int) -> Dictionary:
	for d in dead:
		if int(d.id) == id: return d
	return {}

## Lo entierran en la tumba `grave` del cementerio `site` (o PIT: en la fosa común `site`), el día
## `day`: el cuerpo deja de verse.
func bury(id: int, grave: int, day: float = 0.0, site: int = -1) -> void:
	var d := get_dead(id)
	if d.is_empty(): return
	d.tumba = grave
	d["enterrado"] = day
	d["obra"] = site
	d.erase("llevado")
	changed.emit()

## Los cuerpos que todavía no tienen tumba (ni fosa).
func unburied() -> Array:
	return dead.filter(func(d): return int(d.tumba) == -1)

## Alguien lo levanta (`on`) o lo deja en el suelo en `at` (11.5·4c): mientras lo llevan no se dibuja.
func carry(id: int, on: bool, at: Vector3 = Vector3.INF, yaw: float = INF) -> void:
	var d := get_dead(id)
	if d.is_empty(): return
	if on: d["llevado"] = true
	else: d.erase("llevado")
	if at != Vector3.INF: d.pos = at
	if yaw != INF: d.giro = yaw
	changed.emit()

## ¿Lo tiene alguien al hombro?
static func carried(d: Dictionary) -> bool:
	return bool(d.get("llevado", false))

## Lo que dice la lápida (puro): "Ilda Corvo · 71 años · de vejez".
static func epitaph(d: Dictionary) -> String:
	var years := int(floor(float(d.get("edad", 0.0))))
	var age := "menos de un año" if years < 1 else ("un año" if years == 1 else "%d años" % years)
	var cause := String(d.get("causa", ""))
	return "%s · %s · %s" % [String(d.get("nombre", "")), age, ("de vejez" if cause == "vejez" else "de " + cause)]

## El tamaño del cuerpo (puro): el de un adulto mide lo que la mortaja; un chico, menos.
static func body_scale(d: Dictionary) -> float:
	return Person.age_scale(float(d.get("edad", 30.0)))

# ── Guardar y cargar (sección "muertos") ────────────────────────────────────

func save_state() -> Dictionary:
	return {"muertos": dead.map(func(d): return {"id": d.id, "nombre": d.nombre, "sexo": d.sexo, "nacio": snappedf(float(d.nacio), 0.001),
		"murio": snappedf(float(d.murio), 0.001), "causa": d.causa, "edad": snappedf(float(d.edad), 0.01),
		"pos": [d.pos.x, d.pos.y, d.pos.z], "giro": snappedf(float(d.giro), 0.001), "tumba": d.tumba, "enterrado": snappedf(float(d.get("enterrado", 0.0)), 0.001),
		"obra": int(d.get("obra", -1)), "enemigo": bool(d.get("enemigo", false))})}

func load_state(data: Dictionary) -> void:
	dead.clear()
	for o in data.get("muertos", []):
		if not o is Dictionary: continue
		var p = o.get("pos", [])
		if not (p is Array and (p as Array).size() == 3): continue   # sin dónde está el cuerpo no se puede dibujar
		if SaveGame.whole(o, "id", -1) < 0: continue   # sin id: el dibujo y la Crónica los buscan por id (el revisor)
		dead.append({"id": SaveGame.whole(o, "id", -1), "nombre": SaveGame.text(o, "nombre", "Alguien"), "sexo": SaveGame.text(o, "sexo", "m"),
			"nacio": SaveGame.num(o, "nacio", 0.0), "murio": SaveGame.num(o, "murio", 1.0), "causa": SaveGame.text(o, "causa", "vejez"),
			"edad": maxf(SaveGame.num(o, "edad", 30.0), 0.0), "pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
			"giro": SaveGame.num(o, "giro", 0.0), "tumba": maxi(SaveGame.whole(o, "tumba", -1), PIT), "enterrado": SaveGame.num(o, "enterrado", 0.0),
			"obra": SaveGame.whole(o, "obra", -1), "enemigo": o.get("enemigo", false) == true})
	changed.emit()
