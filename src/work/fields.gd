class_name Fields
extends RefCounted
## Los campos de cultivo (docs/SIEMBRA.md): la lista con su guardado (sección "campos"), el suelo
## cultivado (FieldSoil) y el reparto del trabajo entre los labradores de una granja. La lógica de
## cada campo es de Farming (puro); acá se junta todo y se reparte.
##
## El trabajo se hace de a franjas de STRIP_CELLS celdas: cada labrador reserva una franja del campo
## que atiende (`reserve`), y dos no toman la misma (`_strips`). La granja atiende los campos que
## caen en su área (Sites.BUILDINGS.granja.area), el de más prioridad primero y después el más cerca.

signal changed(id: int)
signal lost(id: int, crop: String)   ## el invierno se llevó lo que no se cosechó (el aviso lo da main)

const STRIP_CELLS: int = 4

var fields: Array = []          ## [Farming.new_field(...)]
var soil := FieldSoil.new()
var next_id := 1
var _strips := {}               ## persona → [campo, tarea, celdas]
var _season := -1

func add(pos: Vector3, yaw: float, w: int, h: int) -> int:
	var f := Farming.new_field(next_id, pos, yaw, w, h)
	next_id += 1
	fields.append(f)
	changed.emit(int(f.id))
	return int(f.id)

func remove(id: int) -> void:
	for i in fields.size():
		if int(fields[i].id) == id:
			fields.remove_at(i)
			changed.emit(id)
			return

func get_field(id: int) -> Dictionary:
	for f in fields:
		if int(f.id) == id: return f
	return {}

## La fertilidad media de un campo y su techo medio (el mapa: `ceiling_of`(celda) → 0 … 1).
func soil_of(f: Dictionary, ceiling_of: Callable) -> Dictionary:
	var cells := Farming.world_cells(f)
	var v := 0.0
	var top := 0.0
	for c in cells:
		var ceil_c := float(ceiling_of.call(c))
		v += soil.value(c, ceil_c)
		top += ceil_c
	var n := maxf(cells.size(), 1)
	return {"valor": v / n, "techo": top / n}

## Le suma (o resta) a todas las celdas de un campo, sin pasar el techo.
func soil_add(f: Dictionary, delta: float, ceiling_of: Callable) -> void:
	for c in Farming.world_cells(f): soil.add(c, delta, float(ceiling_of.call(c)))

## Lo que ya tomaron otros labradores de un campo en una tarea (en celdas).
func taken(id: int, task: String) -> int:
	var n := 0
	for who in _strips:
		var s: Array = _strips[who]
		if int(s[0]) == id and String(s[1]) == task: n += int(s[2])
	return n

## El próximo trabajo para un labrador de la granja `farm` (en `from`): {campo, tarea, celdas} o {}.
## `seeds` → semillas por cultivo (Stocks.seeds). Los campos de su área, el de más prioridad primero
## y después el más cerca; una franja que nadie tomó.
func next_job(farm: Dictionary, from: Vector3, season: int, seeds: Dictionary) -> Dictionary:
	var reach := float(Sites.BUILDINGS.get(String(farm.get("tipo", "")), {}).get("area", 40.0))
	var best := {}
	var best_key := Vector2(-INF, 0.0)
	for f in fields:
		if Vector2(f.pos.x - farm.pos.x, f.pos.z - farm.pos.z).length() > reach: continue
		var crop := Farming.planned(f)
		var task := Farming.next_task(f, season, float(seeds.get(crop, 0.0)))
		if task == "": continue
		var left := int(round((1.0 - float(f.work)) * Farming.cell_count(f))) - taken(int(f.id), task)
		if left <= 0: continue
		var key := Vector2(float(f.get("prioridad", 0)), -from.distance_to(f.pos))
		if key.x > best_key.x or (key.x == best_key.x and key.y > best_key.y):
			best_key = key
			best = {"campo": int(f.id), "tarea": task, "celdas": mini(STRIP_CELLS, left)}
	return best

func reserve(id: int, task: String, cells: int, who: int) -> void:
	release(who)
	_strips[who] = [id, task, cells]

func release(who: int) -> void:
	_strips.erase(who)

## Dónde se para un labrador para trabajar su franja: un punto adentro del campo, en la franja que
## sigue a lo ya hecho (así se ve avanzar de un borde al otro).
func strip_spot(f: Dictionary, extra: int = 0) -> Vector3:
	var total := Farming.cell_count(f)
	var done := clampi(int(round(float(f.work) * total)) + extra, 0, total - 1)
	var w := int(f.w)
	var i := done % w
	var j := done / w
	var b := Basis(Vector3.UP, float(f.yaw))
	var cm := PeopleBalance.CELL_M
	var local := Vector3((i - w * 0.5 + 0.5) * cm, 0.0, (j - int(f.h) * 0.5 + 0.5) * cm)
	return Vector3(f.pos) + b * local

## Pasan `days` días con este clima: crecen, y al cambiar la estación lo sembrado a medias crece en
## lo sembrado, el invierno se lleva lo que no lo pasa (señal `lost`) y el barbecho repone el suelo.
## `water_of(campo)` → el agua de abajo del lugar (amortigua la sequía).
func tick(days: float, day: int, season: int, frost: float, drought: float, water_of: Callable, ceiling_of: Callable, now: float) -> void:
	if _season < 0: _season = season
	if season != _season:
		_season = season
		for f in fields:
			var out := Farming.season_change(f, season)
			if String(out.perdido) != "": lost.emit(int(f.id), String(out.perdido))
			if out.barbecho: soil_add(f, PeopleBalance.FALLOW_GAIN, ceiling_of)
			changed.emit(int(f.id))
	for f in fields:
		var before := String(f.stage)
		Farming.grow(f, days, season, frost, drought, float(water_of.call(f)), now)
		if String(f.stage) != before: changed.emit(int(f.id))

func save_state() -> Dictionary:
	return {"siguiente": next_id, "estacion": _season, "suelo": soil.save_state(), "campos": fields.map(func(f): return {
		"id": f.id, "pos": [f.pos.x, f.pos.y, f.pos.z], "giro": f.yaw, "w": f.w, "h": f.h, "plan": (f.plan as Array).duplicate(),
		"slot": f.slot, "cultivo": f.crop, "etapa": f.stage, "trabajo": snappedf(float(f.work), 0.0001), "crecido": snappedf(float(f.grown), 0.001),
		"salud": snappedf(float(f.health), 0.001), "maduro": snappedf(float(f.ripe_at), 0.001), "historia": (f.history as Array).duplicate(),
		"prioridad": f.get("prioridad", 0), "descansa": f.get("rest", false)})}

func load_state(d: Dictionary) -> void:
	fields.clear()
	_strips.clear()
	next_id = SaveGame.whole(d, "siguiente", 1)
	_season = SaveGame.whole(d, "estacion", -1)
	soil.load_state(d.get("suelo", {}))
	for fd in d.get("campos", []):
		if not fd is Dictionary: continue
		var p = fd.get("pos", [0, 0, 0])
		var f := Farming.new_field(SaveGame.whole(fd, "id", 0), Vector3(float(p[0]), float(p[1]), float(p[2])), SaveGame.num(fd, "giro"), SaveGame.whole(fd, "w", 3), SaveGame.whole(fd, "h", 3))
		var plan: Array = fd.get("plan", []).filter(func(x): return String(x) == "barbecho" or PeopleBalance.CROPS.has(String(x)))
		if plan.size() == 3: f.plan = plan.map(func(x): return String(x))
		f.slot = clampi(SaveGame.whole(fd, "slot", 0), 0, 2)
		var crop := SaveGame.text(fd, "cultivo")
		f.crop = crop if PeopleBalance.CROPS.has(crop) else ""
		var stage := SaveGame.text(fd, "etapa", "vacio")
		f.stage = stage if stage in Farming.STAGES else "vacio"
		if f.crop == "" and f.stage in ["creciendo", "maduro"]: f.stage = "vacio"
		f.work = clampf(SaveGame.num(fd, "trabajo"), 0.0, 1.0)
		f.grown = maxf(SaveGame.num(fd, "crecido"), 0.0)
		f.health = clampf(SaveGame.num(fd, "salud", 1.0), 0.0, 1.0)
		f.ripe_at = SaveGame.num(fd, "maduro", -1.0)
		f.history = (fd.get("historia", []) as Array).map(func(x): return String(x))
		f.prioridad = clampi(SaveGame.whole(fd, "prioridad", 0), 0, 1)
		f.rest = bool(fd.get("descansa", false))
		fields.append(f)
		next_id = maxi(next_id, int(f.id) + 1)
