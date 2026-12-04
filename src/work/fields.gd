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
var _blocked := {}              ## campo → hora corrida hasta la que no se llega (del otro lado del agua: el revisor)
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
			for who in _strips.keys():   # sus franjas reservadas y su "no se llega" (el revisor)
				if int(_strips[who][0]) == id: _strips.erase(who)
			_blocked.erase(id)
			changed.emit(id)
			return

## Cambia el cultivo de un año de la rotación (el panel del campo). "" si se pudo; si no, por qué.
func set_plan(id: int, slot: int, crop: String) -> String:
	var f := get_field(id)
	if f.is_empty(): return "no hay tal campo"
	if crop != "barbecho" and not PeopleBalance.CROPS.has(crop): return "no se conoce ese cultivo"
	var why := Farming.why_not_change_plan(f, slot)
	if why != "": return why
	var plan: Array = f.plan
	plan[slot % plan.size()] = crop
	changed.emit(id)
	return ""

## La prioridad de un campo (0 normal, 1 alta: los labradores van primero).
func set_priority(id: int, p: int) -> void:
	var f := get_field(id)
	if f.is_empty(): return
	f.prioridad = clampi(p, 0, 1)
	changed.emit(id)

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
func next_job(farm: Dictionary, from: Vector3, season: int, seeds: Dictionary, now: float = -1.0) -> Dictionary:
	var reach := float(Sites.BUILDINGS.get(String(farm.get("tipo", "")), {}).get("area", 40.0))
	# La semilla que todavía piden los campos que ya se empezaron a sembrar: un campo nuevo se empieza
	# solo si alcanza para él entero (el revisor: con semilla para uno, se sembraban dos a medias)
	var committed := {}
	for f in fields:
		if String(f.stage) == "arado" and float(f.work) > 0.0 and not f.get("rest", false):
			var c := Farming.planned(f)
			committed[c] = float(committed.get(c, 0.0)) + Farming.seed_need(f, c) * (1.0 - float(f.work))
	var best := {}
	var best_key := Vector2(-INF, 0.0)
	for f in fields:
		if Vector2(f.pos.x - farm.pos.x, f.pos.z - farm.pos.z).length() > reach: continue
		if now >= 0.0 and blocked(int(f.id), now): continue
		var crop := Farming.planned(f)
		var task := Farming.next_task(f, season, float(seeds.get(crop, 0.0)))
		if task == "": continue
		if task == "sembrar" and float(f.work) <= 0.0 and float(seeds.get(crop, 0.0)) - float(committed.get(crop, 0.0)) < Farming.seed_need(f, crop) - 0.001: continue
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

## Un campo al que no se llega queda de lado un rato (como las obras); true la primera vez (para avisar una).
func mark_unreachable(id: int, until: float) -> bool:
	var first: bool = not _blocked.has(id)
	_blocked[id] = until
	return first

func blocked(id: int, now: float) -> bool:
	if not _blocked.has(id): return false
	if now >= float(_blocked[id]):
		_blocked.erase(id)
		return false
	return true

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

# ── Dónde se puede trazar un campo (para la herramienta de trazar, parte 3) ──

## Las cuatro esquinas de un rectángulo de `w` × `h` celdas centrado en `c` y girado `yaw`.
static func corners(c: Vector3, yaw: float, w: int, h: int) -> Array:
	var b := Basis(Vector3.UP, yaw)
	var hx := w * PeopleBalance.CELL_M * 0.5
	var hz := h * PeopleBalance.CELL_M * 0.5
	return [c + b * Vector3(-hx, 0, -hz), c + b * Vector3(hx, 0, -hz), c + b * Vector3(hx, 0, hz), c + b * Vector3(-hx, 0, hz)]

## ¿Se pisan dos rectángulos girados? (ejes separadores, en el plano: puro)
static func overlap(a: Array, b: Array) -> bool:
	for poly in [a, b]:
		for i in 4:
			var p0: Vector3 = poly[i]
			var p1: Vector3 = poly[(i + 1) % 4]
			var n := Vector2(-(p1.z - p0.z), p1.x - p0.x)
			var amin := INF
			var amax := -INF
			for q in a:
				var d := n.dot(Vector2(q.x, q.z))
				amin = minf(amin, d)
				amax = maxf(amax, d)
			var bmin := INF
			var bmax := -INF
			for q in b:
				var d := n.dot(Vector2(q.x, q.z))
				bmin = minf(bmin, d)
				bmax = maxf(bmax, d)
			if amax <= bmin or bmax <= amin: return false
	return true

## ¿Se puede trazar un campo ahí? "" si se puede; si no, por qué, dicho para el jugador. `ground(p)`
## → "" si el suelo de ese punto sirve o el motivo ("hay agua", "mucha pendiente"); `blockers` →
## [[centro, radio, qué]] de lo que no puede quedar adentro (obras, árboles, rocas, el campamento).
func check(c: Vector3, yaw: float, w: int, h: int, ground: Callable, blockers: Array) -> String:
	if w < PeopleBalance.FIELD_MIN or h < PeopleBalance.FIELD_MIN: return "muy chico: por lo menos %d × %d celdas" % [PeopleBalance.FIELD_MIN, PeopleBalance.FIELD_MIN]
	if w > PeopleBalance.FIELD_MAX or h > PeopleBalance.FIELD_MAX: return "muy grande: no llegarían a cosecharlo a tiempo"
	var mine := corners(c, yaw, w, h)
	for f in fields:
		if overlap(mine, corners(f.pos, float(f.yaw), int(f.w), int(f.h))): return "pisa otro campo"
	var b := Basis(Vector3.UP, yaw)
	var cm := PeopleBalance.CELL_M
	for i in w + 1:   # el suelo, en las esquinas de cada celda
		for j in h + 1:
			var p := c + b * Vector3((i - w * 0.5) * cm, 0.0, (j - h * 0.5) * cm)
			var why := String(ground.call(p))
			if why != "": return why
	var inv := b.inverse()
	for blk in blockers:   # lo que quedaría adentro (su círculo contra el rectángulo, en el campo)
		var local: Vector3 = inv * (Vector3(blk[0]) - c)
		var dx := maxf(absf(local.x) - w * cm * 0.5, 0.0)
		var dz := maxf(absf(local.z) - h * cm * 0.5, 0.0)
		if Vector2(dx, dz).length() < float(blk[1]): return "pisa " + String(blk[2])
	return ""

func save_state() -> Dictionary:
	return {"siguiente": next_id, "estacion": _season, "suelo": soil.save_state(), "campos": fields.map(func(f): return {
		"id": f.id, "pos": [f.pos.x, f.pos.y, f.pos.z], "giro": f.yaw, "w": f.w, "h": f.h, "plan": (f.plan as Array).duplicate(),
		"slot": f.slot, "cultivo": f.crop, "etapa": f.stage, "trabajo": snappedf(float(f.work), 0.0001), "crecido": snappedf(float(f.grown), 0.001),
		"salud": snappedf(float(f.health), 0.001), "maduro": snappedf(float(f.ripe_at), 0.001), "historia": (f.history as Array).duplicate(),
		"prioridad": f.get("prioridad", 0), "descansa": f.get("rest", false), "temprano": f.get("early", 1.0)})}

func load_state(d: Dictionary) -> void:
	fields.clear()
	_strips.clear()
	_blocked.clear()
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
		var early := clampf(SaveGame.num(fd, "temprano", 1.0), 0.0, 1.0)
		if early < 0.999: f.early = early
		fields.append(f)
		next_id = maxi(next_id, int(f.id) + 1)
