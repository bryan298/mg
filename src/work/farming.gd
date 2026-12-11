class_name Farming
extends RefCounted
## La siembra y la cosecha, puras (docs/SIEMBRA.md): el calendario de cada campo, cuánto crece,
## la gracia de lo maduro, el cansancio por repetir el cultivo, el rinde previsto con su porqué y
## lo que la cosecha le hace al suelo. Sin escena ni autoloads: las pruebas y la simulación le
## pasan el día, la estación, el clima y la fertilidad.
##
## Un campo es un diccionario: {id, pos, yaw, w, h (celdas), plan: [3 cultivos o "barbecho"],
## slot (el año de la rotación), crop (lo sembrado), stage, work (0 … 1 de la tarea), grown (días
## de crecer), health (0 … 1: lo que se llevaron la helada y la sequía), ripe_at (el día corrido en
## que maduró), history (lo de los años anteriores, para el cansancio), prioridad, rest (cerró su año
## de la rotación: espera a la primavera; así un campo da un cultivo por año, decisión 5)}.
## Las etapas: "vacio" → "arado" → "creciendo" → "maduro" → (cosechado) "vacio" con el plan en el
## año siguiente. El trabajo de arar, sembrar y cosechar se hace de a franjas (`work`).

const STAGES := ["vacio", "arado", "creciendo", "maduro"]

## Un campo nuevo de cuatro esquinas (como en Manor Lords: FieldShape) con la plantilla de rotación
## (decisión 5: siempre activa, con una buena de entrada). `pts` va en el orden del campo
## (FieldShape.canonical): el frente es pts[0] → pts[1]. `pos` (el centro) y `yaw` (el del frente)
## salen de las esquinas: sirven para medir distancias y girar lo que se dibuja.
static func new_quad(id: int, pts: Array) -> Dictionary:
	var c := FieldShape.canonical(pts)
	return {"id": id, "pts": c, "pos": FieldShape.center(c), "yaw": FieldShape.yaw_of(c[0], c[1]), "plan": PeopleBalance.FIELD_ROTATION.duplicate(),
		"slot": 0, "crop": "", "stage": "vacio", "work": 0.0, "grown": 0.0, "health": 1.0, "ripe_at": -1.0,
		"history": [], "prioridad": 0, "rest": false}

## Un campo rectangular de `w` × `h` celdas (de FIELD_MIN a FIELD_MAX por lado) centrado en `pos` y
## girado `yaw`: los campos de antes de los cuatro puntos y el arrastre de esquina a esquina.
static func new_field(id: int, pos: Vector3, yaw: float, w: int, h: int) -> Dictionary:
	return new_quad(id, FieldShape.rect(pos, yaw, clampi(w, PeopleBalance.FIELD_MIN, PeopleBalance.FIELD_MAX), clampi(h, PeopleBalance.FIELD_MIN, PeopleBalance.FIELD_MAX)))

## La forma del campo, calculada una vez (no se guarda: sale de las esquinas, que no cambian):
## FieldShape.cells_of más "poly" (las esquinas en el plano local), "origin" y "basis" (de lo local al mundo).
static func shape(f: Dictionary) -> Dictionary:
	if f.has("_forma"): return f._forma
	var pts: Array = f.pts
	var s := FieldShape.cells_of(FieldShape.local_poly(pts))
	s["poly"] = FieldShape.local_poly(pts)
	s["origin"] = Vector3(pts[0])
	s["basis"] = Basis(Vector3.UP, FieldShape.yaw_of(pts[0], pts[1]))
	f["_forma"] = s
	return s

static func cell_count(f: Dictionary) -> int:
	return (shape(f).cells as Array).size()

## Del plano local del campo al mundo (y = 0).
static func to_world(f: Dictionary, local: Vector2) -> Vector3:
	var s := shape(f)
	return Vector3(s.origin) + Basis(s.basis) * Vector3(local.x, 0.0, local.y)

## El centro de la celda `n` del campo (en el orden del trabajo), en el mundo.
static func cell_center(f: Dictionary, n: int) -> Vector3:
	var c: Vector2i = shape(f).cells[n]
	var cm := PeopleBalance.CELL_M
	return to_world(f, Vector2((c.x + 0.5) * cm, (c.y + 0.5) * cm))

## Lo que toca sembrar este año de la rotación ("barbecho": nada).
static func planned(f: Dictionary) -> String:
	var plan: Array = f.get("plan", [])
	return String(plan[int(f.get("slot", 0)) % plan.size()]) if not plan.is_empty() else "barbecho"

## ¿Se puede arar ahora para lo que viene? En la estación de su siembra o en la anterior (para
## llegar), nunca en invierno (la tierra está helada).
static func can_plow(crop: String, season: int) -> bool:
	if season == 3 or not PeopleBalance.CROPS.has(crop): return false
	var sow := int(PeopleBalance.CROPS[crop].siembra)
	return season == sow or season == (sow + 3) % 4

## ¿Se puede sembrar ahora? Solo en su estación.
static func can_sow(crop: String, season: int) -> bool:
	return PeopleBalance.CROPS.has(crop) and season == int(PeopleBalance.CROPS[crop].siembra)

## Qué trabajo pide el campo ahora: "arar", "sembrar", "cosechar" o "" (nada, o espera su estación,
## o falta semilla: `seeds` → semillas que hay del cultivo que toca).
static func next_task(f: Dictionary, season: int, seeds: float) -> String:
	var stage := String(f.stage)
	if stage == "maduro": return "cosechar"
	if f.get("rest", false): return ""   # ya dio su cultivo este año
	var crop := planned(f)
	if crop == "barbecho": return ""
	if stage == "vacio" and can_plow(crop, season): return "arar"
	if stage == "arado" and can_sow(crop, season) and seeds >= seed_need(f, crop) * (1.0 - float(f.work)) - 0.001: return "sembrar"
	return ""

## La semilla que pide sembrar todo el campo.
static func seed_need(f: Dictionary, crop: String) -> float:
	return float(cell_count(f)) * float(PeopleBalance.CROPS.get(crop, {}).get("semilla", 0.0))

## Avanza arar o sembrar en `cells` celdas; devuelve true si terminó la tarea entera (la cosecha va
## por `harvest_cells`, que además dice cuánto sale de cada franja).
static func work_on(f: Dictionary, task: String, cells: int) -> bool:
	f.work = minf(float(f.work) + float(cells) / float(cell_count(f)), 1.0)
	if float(f.work) < 0.9999: return false
	f.work = 0.0
	match task:
		"arar": f.stage = "arado"
		"sembrar":
			f.crop = planned(f)
			f.stage = "creciendo"
			f.grown = 0.0
			f.health = 1.0
	return true

## Cambió la estación: lo sembrado a medias crece en lo que se sembró (lo demás no); al llegar el
## invierno se pierde lo que no lo pasa; al llegar la primavera termina el año de barbecho.
## Devuelve {perdido: cultivo o "", barbecho: bool}.
static func season_change(f: Dictionary, season: int) -> Dictionary:
	var out := {"perdido": "", "barbecho": false}
	var crop := planned(f)
	if String(f.stage) == "arado" and float(f.work) > 0.0 and not can_sow(crop, season):
		f.crop = crop
		f.stage = "creciendo"
		f.grown = 0.0
		f.health = float(f.work)   # solo crece lo que se llegó a sembrar
		f.work = 0.0
	if season == 3: out.perdido = winter_kill(f)
	if season == 0:   # empieza el año: el barbecho que duró todo el año anterior termina; lo que descansaba arranca
		if not f.get("rest", false): out.barbecho = fallow_done(f)
		f.rest = false
	return out

## Pasan `days` días (fracción) con este clima: crece si no es invierno (el trigo duerme en invierno;
## lo demás no llega: lo mata `winter_kill`); la helada y la sequía le sacan según su tolerancia (el
## agua de abajo amortigua la sequía). `now` es el día corrido (para la gracia de lo maduro).
static func grow(f: Dictionary, days: float, season: int, frost: float, drought: float, groundwater: float, now: float) -> void:
	if String(f.stage) != "creciendo" and String(f.stage) != "maduro": return
	var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
	if c.is_empty(): return
	if String(f.stage) == "creciendo":
		var hit := (float(c.helada) * frost + float(c.sequia) * drought * (1.0 - PeopleBalance.DROUGHT_WATER * clampf(groundwater, 0.0, 1.0))) * PeopleBalance.CLIMATE_HIT
		f.health = clampf(float(f.health) * (1.0 - clampf(hit, 0.0, 1.0) * days), 0.0, 1.0)
		if season != 3:
			f.grown = float(f.grown) + days
			if float(f.grown) >= float(c.dias):
				f.stage = "maduro"
				f.ripe_at = now

## Al llegar el invierno: lo que no pasa el invierno y no se cosechó se pierde (con aviso antes, decisión 6).
## Devuelve lo que se perdió ("" si nada).
static func winter_kill(f: Dictionary) -> String:
	var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
	if c.is_empty() or c.get("invierno", false): return ""
	if String(f.stage) != "creciendo" and String(f.stage) != "maduro": return ""
	var lost := String(f.crop)
	finish_year(f, lost)
	return lost

## El aviso del día antes del invierno (puro, decisión 6: nada se pierde sin aviso): qué se va a helar
## si no se cosecha. `fields` → los campos; `day` → hoy. "" si nada o si mañana no empieza el invierno.
static func winter_warning(fields: Array, day: int) -> String:
	if GameClock.season_of(day + 1) != 3 or GameClock.season_of(day) == 3: return ""
	var crops: PackedStringArray = []
	for f in fields:
		var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
		if c.is_empty() or c.get("invierno", false) or not String(f.stage) in ["creciendo", "maduro"]: continue
		var name := String(c.nombre)
		if not name in crops: crops.append(name)
	if crops.is_empty(): return ""
	var what := crops[0] if crops.size() == 1 else ", ".join(crops.slice(0, crops.size() - 1)) + " y " + crops[crops.size() - 1]
	return "Mañana entra el invierno: %s sin cosechar se van a helar." % what

## La gracia de lo maduro: entero GRACE_DAYS y después pierde LOSS_PER_DAY por día.
static func grace(f: Dictionary, now: float) -> float:
	if String(f.stage) != "maduro" or float(f.ripe_at) < 0.0: return 1.0
	var over := now - float(f.ripe_at) - PeopleBalance.GRACE_DAYS
	return clampf(1.0 - maxf(over, 0.0) * PeopleBalance.LOSS_PER_DAY, 0.0, 1.0)

## El cansancio (decisión 8): cuántos años seguidos se repitió este cultivo justo antes.
static func tire(history: Array, crop: String) -> float:
	var k := 0
	for i in range(history.size() - 1, -1, -1):
		if String(history[i]) != crop: break
		k += 1
	return minf(k * PeopleBalance.TIRE_PER_REPEAT, PeopleBalance.TIRE_MAX)

## El rinde previsto (decisión 16: "previsto / base" con su porqué, como Farthest Frontier). `soil`
## es la fertilidad media de sus celdas. Devuelve {previsto, base, razones: [[qué, factor], …]}.
static func expected_yield(f: Dictionary, soil: float, now: float) -> Dictionary:
	var crop := String(f.crop) if String(f.crop) != "" and String(f.stage) in ["creciendo", "maduro"] else planned(f)
	var c: Dictionary = PeopleBalance.CROPS.get(crop, {})
	if c.is_empty(): return {"previsto": 0, "base": 0, "razones": []}
	var base := float(cell_count(f)) * float(c.rinde)
	var reasons: Array = [["suelo", clampf(soil, 0.0, 1.0)]]
	var t := tire(f.get("history", []), crop)
	if t > 0.0: reasons.append(["cansancio", 1.0 - t])
	if float(f.get("health", 1.0)) < 0.999: reasons.append(["clima", float(f.health)])
	var g := grace(f, now)
	if g < 0.999: reasons.append(["tarde", g])
	var early := float(f.get("early", 1.0))   # "Cosechar ya": lo que alcanzó a crecer
	if early < 0.999: reasons.append(["temprano", early])
	var k := 1.0
	for r in reasons: k *= float(r[1])
	return {"previsto": int(round(base * k)), "base": int(round(base)), "razones": reasons, "cultivo": crop}

## Cierra el año de la rotación: anota lo que hubo (para el cansancio) y pasa al año siguiente.
static func finish_year(f: Dictionary, what: String, season: int = -1) -> void:
	(f.history as Array).append(what)
	while (f.history as Array).size() > 6: (f.history as Array).pop_front()
	f.slot = (int(f.slot) + 1) % maxi((f.plan as Array).size(), 1)
	f.crop = ""
	f.stage = "vacio"
	f.work = 0.0
	f.grown = 0.0
	f.health = 1.0
	f.ripe_at = -1.0
	f.erase("early")
	# El que sigue espera a la primavera, salvo uno de otoño (el trigo): ese se siembra el mismo otoño y es la cosecha del
	# año que viene, como el trigo de invierno de Manor Lords (H16-04 de la fase 16 de Gemini, decisión del usuario del
	# 10-dic). Antes esperaba la primavera y el campo perdía un año entero: con nabo → habas → trigo, el año 3 no daba nada.
	var nxt := planned(f)
	f.rest = not (PeopleBalance.CROPS.has(nxt) and int(PeopleBalance.CROPS[nxt].siembra) == 2)
	# ...salvo que lo cosechado ya fuera de otoño y se cosechara en otoño ("cosechar ya" al trigo recién sembrado): ese
	# otoño ya dio su cultivo (el revisor: trigo tras trigo se podía repetir en el mismo otoño)
	if season == 2 and PeopleBalance.CROPS.has(what) and int(PeopleBalance.CROPS[what].siembra) == 2: f.rest = true

## Cosecha `cells` celdas (puro): cuánto sale de esa franja (su parte del rinde previsto, con todo lo
## que le pasó), cuánto se aparta para semilla y, si con esta franja se terminó, cierra el año.
## Devuelve {cultivo, da, n, semilla, terminado, suelo (lo que la cosecha le hace a cada celda)}.
static func harvest_cells(f: Dictionary, cells: int, soil: float, now: float) -> Dictionary:
	var crop := String(f.crop)
	var c: Dictionary = PeopleBalance.CROPS.get(crop, {})
	var total := float(expected_yield(f, soil, now).previsto)
	var before := float(f.work)
	f.work = minf(before + float(cells) / float(cell_count(f)), 1.0)
	# Lo que sale de la franja: lo acumulado hasta ahora menos lo de antes (así la suma da el total justo)
	var n := int(round(total * float(f.work))) - int(round(total * before))
	var seed := mini(int(round(float(n) * PeopleBalance.SEED_KEEP)), n)
	var done := float(f.work) >= 0.9999
	if done: finish_year(f, crop, GameClock.season_of(int(floor(now))))
	return {"cultivo": crop, "da": String(c.get("da", "")), "n": n, "semilla": seed, "terminado": done, "suelo": float(c.get("suelo", 0.0))}

## Un año de barbecho termina (al empezar la primavera): el suelo se repone y la rotación avanza.
static func fallow_done(f: Dictionary) -> bool:
	if planned(f) != "barbecho" or String(f.stage) != "vacio": return false
	finish_year(f, "barbecho")
	return true

## Las celdas del mundo que ocupa el campo (FieldSoil), una por celda del campo (girado).
static func world_cells(f: Dictionary) -> Array:
	var out: Array = []
	for n in cell_count(f):
		var c := FieldSoil.cell_of(cell_center(f, n))
		if not c in out: out.append(c)
	return out

## ¿Se puede "Cosechar ya"? (el panel del campo, como en Manor Lords: levantar lo que está
## creciendo antes de tiempo, con lo que alcanzó a crecer) "" si se puede; si no, por qué.
static func why_not_harvest_now(f: Dictionary) -> String:
	if String(f.stage) == "maduro": return "ya está maduro: lo cosechan solos"
	var c: Dictionary = PeopleBalance.CROPS.get(String(f.crop), {})
	if String(f.stage) != "creciendo" or c.is_empty(): return "no hay nada sembrado"
	if float(f.grown) / maxf(float(c.dias), 0.001) < PeopleBalance.EARLY_MIN: return "todavía está muy verde: no daría nada"
	return ""

## Cosechar ya: lo que crece se da por maduro ahora; rinde la parte que alcanzó a crecer (`early`,
## una razón más del rinde previsto). Devuelve false si no se puede.
static func harvest_now(f: Dictionary, now: float) -> bool:
	if why_not_harvest_now(f) != "": return false
	var c: Dictionary = PeopleBalance.CROPS[String(f.crop)]
	f.early = clampf(float(f.grown) / float(c.dias), 0.0, 1.0)
	f.stage = "maduro"
	f.ripe_at = now
	return true

## El calendario de un cultivo en el año (puro, para la línea del año del panel): el día del año
## (0 … 27) en que se empieza a arar, se siembra y se cosecha. Se ara en la estación anterior a la
## siembra, salvo que sea invierno (la tierra está helada: entonces en la misma); el invierno no
## cuenta para crecer (el trigo duerme), así que su cosecha cae al año siguiente (un día menor que
## la siembra). {} para el barbecho.
static func calendar(crop: String) -> Dictionary:
	var c: Dictionary = PeopleBalance.CROPS.get(crop, {})
	if c.is_empty(): return {}
	var L := GameClock.DAYS_PER_SEASON
	var year := L * 4
	var sow := int(c.siembra)
	var before := (sow + 3) % 4
	var plow := before * L if before != 3 else sow * L
	var d := sow * L
	var left := float(c.dias)
	var guard := 0
	while left > 0.0 and guard < year * 3:
		if (d % year) / L != 3: left -= 1.0
		d += 1
		guard += 1
	return {"arar": plow, "sembrar": sow * L, "cosechar": d % year}

## El día del año (0 … 27) de un día corrido (el 1 es el primero de la primavera).
static func day_of_year(day: int) -> int:
	return (maxi(day, 1) - 1) % (GameClock.DAYS_PER_SEASON * 4)

## ¿Se puede cambiar el cultivo de ese año de la rotación? (puro, el panel del campo) "" si se puede;
## si no, por qué: el año en marcha (arado, sembrado o creciendo) ya no se cambia.
static func why_not_change_plan(f: Dictionary, slot: int) -> String:
	if slot == int(f.slot) and (String(f.stage) != "vacio" or float(f.work) > 0.0) and not f.get("rest", false):
		return "ya está en marcha: cambiá los años que siguen"
	return ""

## Lo que no se va a poder sembrar por falta de semilla (puro, para el aviso): los cultivos que toca
## sembrar esta estación en algún campo (por arar, arado o a medio sembrar) y para los que no alcanza
## la semilla guardada. [[cultivo, hay, hace falta], …].
static func seed_shortage(fields: Array, seeds: Dictionary, season: int) -> Array:
	var need := {}
	for f in fields:
		if f.get("rest", false): continue
		var crop := planned(f)
		if not can_sow(crop, season) or not String(f.stage) in ["vacio", "arado"]: continue
		var done := float(f.work) if String(f.stage) == "arado" else 0.0
		need[crop] = float(need.get(crop, 0.0)) + seed_need(f, crop) * (1.0 - done)
	var out: Array = []
	for crop in need:
		var have := float(seeds.get(crop, 0.0))
		if have < float(need[crop]) - 0.001: out.append([crop, have, float(need[crop])])
	return out
