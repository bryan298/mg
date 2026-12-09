class_name Homes
extends RefCounted
## Quién vive dónde (paso 10c de docs/ALDEANOS.md, sección 5.10): el que trabaja lejos vive en la
## casa más cerca de su trabajo. Farthest Frontier no lo tiene (sus jugadores desalojan casas para
## que se reacomoden); Manor Lords lo resuelve con casas al lado del trabajo. Acá se hace solo:
##   - cada uno tiene su LUGAR de todos los días (`anchor`): su puesto, o el campamento;
##   - de la carpa a una cama libre, la más cerca de su lugar; en primavera y verano, si no le suma más de
##     HOME_REACH_WARM m comparado con su carpa, y en otoño e invierno a cualquiera (reach_for; primero los que más
##     cerca quedan);
##   - de casa en casa, a una cama libre o cambiando con otro, solo si ahorra MOVE_GAIN m o más
##     (entre los dos, si cambian): con menos no vale el trastorno, y así nadie va y viene;
##   - nunca de una casa a una carpa;
##   - una familia (11.5·3: la pareja y sus hijos, o los que llegaron juntos por mar) vive junta: entra
##     a una casa solo si caben todos, se reúne apenas hay lugar y no se separa para ahorrar camino.
## Puro: lee personas y obras y devuelve los cambios [[persona, casa vieja, casa nueva]] (-1: la
## carpa); escribe `p.home`. No camina ni dibuja nada.

## Cuánto más lejos de su trabajo puede quedarle una casa que su carpa, según la estación (puro; la auditoría del
## 7-dic, decidido por mí con el permiso del usuario): en primavera y verano, poco (HOME_REACH_WARM): los recolectores
## se mudaban a la choza del pescador, a 100 m de sus matas, y llevar comida y agua a esa casa les comía el día (uno
## bajó a vida 93); en otoño e invierno, sin límite (INF): con frío cualquier casa es mejor que la carpa (decisión del
## usuario, 7-dic: con el límite de 60 m una pareja llegada en verano pasó el otoño y el invierno en la carpa porque la
## casa con lugar quedaba a 70 m del campamento, a 3 m de su límite, y él murió de frío; la aldea crece hacia afuera).
static func reach_for(season: int) -> float:
	return PeopleBalance.HOME_REACH_WARM if season <= 1 else INF

## Su lugar de todos los días: el edificio de su puesto (terminado), o el campamento.
static func anchor(p: Person, sites: Sites, camp: Vector3) -> Vector3:
	if p.job >= 0 and sites:
		var s := sites.get_site(p.job)
		if not s.is_empty() and s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0: return s.pos
	return camp

## La carpa de alguien sin casa (de a tres por carpa, por llegada). Vector3.INF si no hay carpas.
static func tent_for(p: Person, tents: Array) -> Vector3:
	if tents.is_empty(): return Vector3.INF
	return tents[(maxi(p.id, 1) - 1) % tents.size()]

## La casa donde vive (terminada y con camas), o {}.
static func home_of(p: Person, sites: Sites) -> Dictionary:
	if p.home < 0 or sites == null: return {}
	var s := sites.get_site(p.home)
	return s if Sites.is_home(s) else {}

## Donde duerme: la puerta de su casa, o su carpa (Vector3.INF si ninguna).
static func bed_of(p: Person, sites: Sites, tents: Array) -> Vector3:
	var h := home_of(p, sites)
	return Sites.door_of(h) if not h.is_empty() else tent_for(p, tents)

static var last_flat_calls: int = 0

static func _flat(a: Vector3, b: Vector3) -> float:
	last_flat_calls += 1
	return Vector2(a.x - b.x, a.z - b.z).length()

## Reparte las camas (ver arriba). `movable` (persona → bool): quién se puede mudar ahora (el que
## está adentro de su casa durmiendo o calentándose, no: se muda al salir); sin él, todos.
## `home_reach`: cuánto más lejos de su lugar puede quedarle la casa que la carpa (en el juego, reach_for: HOME_REACH_WARM
## en primavera y verano, sin límite en otoño e invierno; sin dárselo, HOME_REACH).
## `cold`: con frío no muda a nadie de una casa con fuego a una sin leña (fase 15 de Gemini, R-04: Rodrigo, enfermo, de su
## choza con 2,7 atados a una recién hecha sin leña a 200 m, en pleno invierno, y se heló). Dejar el campamento por una
## casa fría, sí: abriga más que la manta.
static func plan(people: Array, sites: Sites, camp: Vector3, tents: Array, movable: Callable = Callable(), home_reach: float = PeopleBalance.HOME_REACH, cold: bool = false) -> Array:
	last_flat_calls = 0
	var changes: Array = []
	if sites == null: return changes
	var homes: Array = sites.sites.filter(func(s): return Sites.is_home(s) and not Sites.demolishing(s))   # casas en demolición no reciben mudanzas (fase 8 de Gemini)
	if homes.is_empty(): return changes
	homes.sort_custom(func(a, b): return int(a.id) < int(b.id))
	var free := {}    # casa → camas libres
	var door := {}    # casa → su puerta
	var fire := {}    # casa → tiene fuego (con `cold`)
	for h in homes:
		free[h.id] = Sites.beds_of(h)   # por su nivel (la casa que crece, 5.23)
		door[h.id] = Sites.door_of(h)
		fire[h.id] = Sites.heat_of(h) > 0.0
	var lives := {}   # persona → casa (solo las que valen)
	for p in people:
		if free.has(p.home):
			lives[p.id] = p.home
			free[p.home] = int(free[p.home]) - 1
	var anchors := {}
	for p in people: anchors[p.id] = anchor(p, sites, camp)
	# 0. Las familias (11.5·3): juntas, a la casa más cerca de su lugar donde quepan todas (contando las
	# camas que ya ocupan ahí). Si ninguna alcanza, esperan como están (nunca de una casa a la carpa).
	var in_family := family_members(people)
	for members in families(people):   # dos familias pueden compartir una casa si caben (el usuario, 8-dic: la regla de Gemini, una por casa, volvió atrás)
		var h0: int = int(lives.get(members[0].id, -1))
		var together: bool = h0 >= 0 and members.all(func(q): return int(lives.get(q.id, -1)) == h0)
		if movable.is_valid() and not members.all(func(q): return bool(movable.call(q))): continue   # se mudan cuando salen todos
		var a := family_anchor(members, anchors)
		# Toda la familia en la carpa: como el que está solo (paso 1), a una casa que no le quede más de `home_reach` m
		# más lejos de su lugar que la carpa (la auditoría del 7-dic: en verano, una familia salía de la carpa a la choza
		# del barrero, a 146 m; el molinero trabajaba junto al campamento y caminaba medio día)
		var from_tent: bool = members.all(func(q): return int(lives.get(q.id, -1)) < 0)
		var fam_tent := tent_for(members[0], tents)
		var reach: float = (_flat(fam_tent, a) + home_reach) if from_tent and fam_tent != Vector3.INF else INF
		var best := -1
		var best_d := INF
		# Con frío, de una casa con fuego no a una sin leña (R-04): si alguno de la familia vive con fuego, salvo que otro
		# duerma en la manta (la casa fría abriga más que la manta: el revisor de la fase 15)
		var keep_fire: bool = cold and members.any(func(q): return bool(fire.get(int(lives.get(q.id, -1)), false))) and not members.any(func(q): return int(lives.get(q.id, -1)) < 0)
		for h in homes:
			if keep_fire and not bool(fire[h.id]): continue
			var here: int = members.filter(func(q): return int(lives.get(q.id, -1)) == int(h.id)).size()
			if int(free[h.id]) + here < members.size(): continue
			var d := _flat(door[h.id], a)
			if d > reach: continue
			if d < best_d:
				best_d = d
				best = int(h.id)
		if best < 0: continue
		# Ya viven juntos: se mudan juntos solo si les ahorra MOVE_GAIN, como cualquiera (la auditoría del 7-dic: una
		# pareja de hacheros vivía a 194 m de su leñera con dos camas libres en la choza de al lado; antes una familia
		# que vivía junta no se mudaba nunca más)
		if together and (best == h0 or _flat(door[h0], a) - best_d < PeopleBalance.MOVE_GAIN): continue
		for q in members:
			var old: int = int(lives.get(q.id, -1))
			if old == best: continue
			changes.append([q.id, old, best])
			if old >= 0: free[old] = int(free[old]) + 1
			free[best] = int(free[best]) - 1
			q.home = best
			lives[q.id] = best
	# A la casa de una familia no entran solteros nuevos (como Banished: una casa, una familia; si no,
	# las camas de los hijos se llenaban con vecinos). Los que ya vivían ahí pueden quedarse.
	var family_house := {}
	for q in people:
		if in_family.has(q.id) and lives.has(q.id): family_house[lives[q.id]] = true
	# 1. De la carpa a una casa: todos los pares (persona, casa que le sirve), del más cerca al más lejos
	var pairs: Array = []
	for p in people:
		if lives.has(p.id) or in_family.has(p.id): continue
		if movable.is_valid() and not bool(movable.call(p)): continue
		var a: Vector3 = anchors[p.id]
		var tent := tent_for(p, tents)
		var reach: float = (_flat(tent, a) + home_reach) if tent != Vector3.INF else INF
		for h in homes:
			if family_house.has(int(h.id)): continue
			var c := _flat(door[h.id], a)
			if c <= reach: pairs.append([c, p.id, int(h.id), p])
	pairs.sort_custom(func(x, y):
		if not is_equal_approx(x[0], y[0]): return x[0] < y[0]
		if x[1] != y[1]: return x[1] < y[1]
		return x[2] < y[2])
	for e in pairs:
		var p: Person = e[3]
		if lives.has(p.id) or int(free[e[2]]) <= 0: continue
		changes.append([p.id, p.home if p.home >= 0 and free.has(p.home) else -1, e[2]])
		p.home = e[2]
		lives[p.id] = e[2]
		free[e[2]] = int(free[e[2]]) - 1
	# 2. De casa en casa: la mejora más grande primero, hasta que ninguna ahorre MOVE_GAIN. Las distancias persona-casa se
	# calculan una vez (fase 10 de Gemini) y el recorrido es el de antes, en el mismo orden: con dos mejoras iguales gana
	# la misma (la revisión de la fase 10: con la lista "simétrica" de Gemini se mudaba otra persona en 2 de 600 casos).
	var housed: Array = people.filter(func(p): return lives.has(p.id) and not in_family.has(p.id) and (not movable.is_valid() or bool(movable.call(p))))
	var dist_h := {}
	var cur_d := {}
	for p in housed:
		var a: Vector3 = anchors[p.id]
		var dh := {}
		for h in homes:
			var hid := int(h.id)
			dh[hid] = _flat(door[hid], a)
		dist_h[p.id] = dh
		cur_d[p.id] = float(dh[p.home])
	var guard := 0
	while guard < people.size() + 1:
		guard += 1
		var best_gain := PeopleBalance.MOVE_GAIN - 0.001
		var best: Array = []   # [p, casa nueva] o [p, q] (cambian)
		for p in housed:
			var c_now := float(cur_d[p.id])
			if c_now < PeopleBalance.MOVE_GAIN * 0.5: continue   # ni cambiando ahorra tanto: el otro tendría que poner el resto
			var dhp: Dictionary = dist_h[p.id]
			for h in homes:   # una cama libre (no en la casa de una familia)
				var hid := int(h.id)
				if hid == p.home or int(free[hid]) <= 0 or family_house.has(hid): continue
				if cold and bool(fire[p.home]) and not bool(fire[hid]): continue   # con frío, de la casa con fuego no a una sin leña (fase 15 de Gemini, R-04)
				var g := c_now - float(dhp[hid])
				if g > best_gain:
					best_gain = g
					best = [p, hid]
			if family_house.has(p.home): continue   # cambiar con otro: no desde la casa de una familia
			for q in housed:   # ni con alguien de la casa de una familia
				if q == p or q.home == p.home or family_house.has(q.home): continue
				if cold and bool(fire[p.home]) != bool(fire[q.home]): continue   # uno de los dos pasaría de una casa con fuego a una sin leña (R-04)
				var cq := float(cur_d[q.id])
				if c_now + cq <= best_gain: continue   # poda exacta: las distancias nuevas no son negativas
				var g := c_now + cq - float(dhp[q.home]) - float((dist_h[q.id] as Dictionary)[p.home])
				if g > best_gain:
					best_gain = g
					best = [p, q]
		if best.is_empty(): break
		var p: Person = best[0]
		if best[1] is Person:
			var q: Person = best[1]
			var hp := p.home
			changes.append([p.id, hp, q.home])
			changes.append([q.id, q.home, hp])
			p.home = q.home
			q.home = hp
			lives[q.id] = q.home
			cur_d[q.id] = float((dist_h[q.id] as Dictionary)[q.home])
		else:
			changes.append([p.id, p.home, best[1]])
			free[p.home] = int(free[p.home]) + 1
			free[best[1]] = int(free[best[1]]) - 1
			p.home = best[1]
		cur_d[p.id] = float((dist_h[p.id] as Dictionary)[p.home])
		lives[p.id] = p.home
	return changes

## Las familias de dos o más (puro, 11.5·3): [[personas…], …], por número de familia.
static func families(people: Array) -> Array:
	var by := {}
	for p in people:
		if p.family < 0: continue
		if not by.has(p.family): by[p.family] = []
		by[p.family].append(p)
	var keys := by.keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		if (by[k] as Array).size() >= 2: out.append(by[k])
	return out

## Quiénes viven en familia (persona → true): no se mudan solos.
static func family_members(people: Array) -> Dictionary:
	var out := {}
	for members in families(people):
		for q in members: out[q.id] = true
	return out

## El lugar de una familia (puro): el promedio del lugar de los que tienen puesto; si nadie, el del primero.
static func family_anchor(members: Array, anchors: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for q in members:
		if q.job >= 0:
			sum += anchors[q.id]
			n += 1
	return sum / n if n > 0 else anchors[members[0].id]

## Los avisos de una mudanza (puro): por casa nueva, los que llegan de las carpas y los que cambian
## de casa, con cuánto les queda (o les ahorra) de camino. `changes`: los de `plan`.
static func news(changes: Array, people: People, sites: Sites, camp: Vector3, tents: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	var by_home := {}   # casa nueva → [[persona, casa vieja]]
	var order: Array = []
	for c in changes:
		var to := int(c[2])
		if not by_home.has(to):
			by_home[to] = []
			order.append(to)
		by_home[to].append(c)
	for to in order:
		var h := sites.get_site(to)
		if h.is_empty(): continue
		var arrived: Array = []   # de las carpas
		var moved: Array = []     # de otra casa
		for c in by_home[to]:
			var p := people.get_person(c[0])
			if p == null: continue
			(arrived if int(c[1]) < 0 else moved).append([p, int(c[1])])
		var door := Sites.door_of(h)
		if not arrived.is_empty():
			var names: PackedStringArray = []
			for e in arrived: names.append((e[0] as Person).name.get_slice(" ", 0))
			out.append("%s %s: %s%s." % ["Se mudan" if names.size() > 1 else "Se muda", Sites.named(h.tipo, "a"), _and(names), _near_work(arrived.map(func(e): return e[0]), sites, door, camp)])
		var fam_moved := {}   # familia → nombres (11.5·3: una línea por familia, no una por cada uno)
		for e in moved:
			var fp: Person = e[0]
			if fp.family >= 0 and moved.filter(func(x): return (x[0] as Person).family == fp.family).size() >= 2:
				if not fam_moved.has(fp.family): fam_moved[fp.family] = []
				fam_moved[fp.family].append(fp.name.get_slice(" ", 0))
		for f in fam_moved:
			out.append("La familia de %s se muda %s." % [fam_moved[f][0], Sites.named(h.tipo, "a")])
		for e in moved:
			var p: Person = e[0]
			if fam_moved.has(p.family): continue
			var a := anchor(p, sites, camp)
			var before := sites.get_site(e[1])
			var saved := _flat(Sites.door_of(before), a) - _flat(door, a) if not before.is_empty() else 0.0
			var place := "cerca del campamento" if a == camp else "cerca " + Sites.named(sites.get_site(p.job).tipo, "de")
			out.append("%s se muda a %s %s, %s: le ahorra unos %d m de camino." % [p.name.get_slice(" ", 0), "otra" if bool(Sites.BUILDINGS[h.tipo].get("fem", false)) else "otro",
				String(Sites.BUILDINGS[h.tipo].nombre), place, int(snappedf(maxf(saved, 0.0), 10.0))])
	return out

## ", cerca de su puesto en la salina" si todos los que llegan trabajan en el mismo edificio y la
## casa les queda cerca (a menos de NEIGHBOR_M); si no, nada.
static func _near_work(who: Array, sites: Sites, door: Vector3, camp: Vector3) -> String:
	var job := -2
	for p in who:
		if job == -2: job = p.job
		elif p.job != job: return ""
	if job < 0: return ""
	var s := sites.get_site(job)
	if s.is_empty() or _flat(door, anchor(who[0], sites, camp)) > PeopleBalance.NEIGHBOR_M: return ""
	return ", cerca de su puesto en %s" % Sites.named(s.tipo)

static func _and(names: PackedStringArray) -> String:
	if names.size() <= 1: return "".join(names)
	return ", ".join(names.slice(0, names.size() - 1)) + " y " + names[names.size() - 1]

## Dónde vive, en palabras (para la carta del aldeano): la casa y a cuánto de su lugar de todos
## los días, o la carpa.
static func where_text(p: Person, sites: Sites, camp: Vector3) -> String:
	var h := home_of(p, sites)
	if h.is_empty(): return "Duerme al raso, sobre su manta, en el campamento."
	var a := anchor(p, sites, camp)
	var d := roundi(_flat(Sites.door_of(h), a))
	var to := "del campamento" if a == camp else "de su puesto"
	if d < 10: return "Vive en %s, al lado %s." % [Sites.named(h.tipo), to]
	return "Vive en %s, a %d m %s." % [Sites.named(h.tipo), d, to]
