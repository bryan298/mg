class_name People
extends RefCounted
## El registro de la gente (docs/ALDEANOS.md, 3.1): las personas por id, en orden de llegada.
## Los ids son estables y nunca se reusan (`next_id` se guarda). Lo simula PeopleSim y lo
## dibuja PeopleView; acá solo están los datos, con su guardado (sección "gente").

signal changed   ## se rearmó entero (una partida cargada): quien dibuja vuelve a armarse
signal removed(id: int)   ## alguien dejó la aldea (murió, se fue): quien simula o dibuja lo suelta
signal added(id: int)     ## nació alguien (11.5·3): sin rearmar a todos (los caminos, la carta abierta y los cuerpos siguen)

var next_id: int = 1
var _by_id := {}
var _order: Array[int] = []
var _list: Array = []      ## las personas en orden (la que devuelve all(); no se modifica afuera)

func add(p: Person) -> Person:
	if p.id <= 0 or _by_id.has(p.id):
		p.id = next_id
	next_id = maxi(next_id, p.id + 1)
	_by_id[p.id] = p
	_order.append(p.id)
	_list.append(p)
	return p

## Saca a alguien del registro (murió, se fue). Su id no se reusa nunca.
func remove(id: int) -> void:
	if not _by_id.has(id): return
	var p: Person = _by_id[id]
	_by_id.erase(id)
	_order.erase(id)
	_list.erase(p)
	removed.emit(id)

func get_person(id: int) -> Person:
	return _by_id.get(id)

## Todas, en orden de llegada. Es la lista del registro: se recorre, no se modifica.
func all() -> Array:
	return _list

func count() -> int:
	return _order.size()

## Los ocho del naufragio (GDD): Ilda, Teodric y Nerea, más cinco que salen de la semilla,
## parados alrededor de `camp` (nunca en el agua). `day`: el día de juego de hoy.
func create_survivors(seed: int, camp: Vector3, t: TerrainData, day: float = 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	var used: Array[String] = []
	for s in PeopleBalance.SURVIVORS: used.append(String(s.name).get_slice(" ", 0))
	for i in PeopleBalance.SURVIVOR_COUNT:
		var p := Person.new()
		p.rng.seed = seed * 104729 + i * 7907 + 1
		if i < PeopleBalance.SURVIVORS.size():
			var s: Dictionary = PeopleBalance.SURVIVORS[i]
			p.name = s.name
			p.sex = s.sex
			p.born = Person.born_for(s.age, day)
			p.role = s.role
			for k in s.traits: p.traits.append(k)
		else:
			p.sex = "f" if rng.randf() < 0.5 else "m"
			p.name = _new_name(p.sex, used, rng)
			used.append(p.name)
			p.born = Person.born_for(rng.randf_range(17.0, 48.0), day)
			p.traits = _two_traits(rng)
		p.build = Vector2(rng.randf_range(0.94, 1.06), rng.randf_range(0.92, 1.10))
		p.look = Person.random_look(rng)
		p.position = _spot_near(camp, t, rng, i)
		Needs.start(p)   # recién salidos del mar: con sed y cansados
		p.coat_until = day + Clothing.COAT_DAYS   # con su abrigo de piel (12e; decisión del usuario, 5-dic: como los inmigrantes de Farthest Frontier)
		add(p)
	changed.emit()

## Llegan `count` personas nuevas (náufragos que el mar trae, más adelante los que se suman a
## la aldea): adultos y algunos chicos, con nombre, rasgos y contextura, repartidos hasta
## `radius` m de `center` y nunca en el agua.
func add_arrivals(count: int, seed: int, center: Vector3, radius: float, t: TerrainData, day: float = 1.0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 6151 + next_id
	var used: Array[String] = []
	for p in all(): used.append(p.name)
	var out: Array = []
	for i in count:
		var p := Person.new()
		p.rng.seed = seed * 104729 + next_id * 7907 + 1
		p.sex = "f" if rng.randf() < 0.5 else "m"
		p.name = _new_name(p.sex, used, rng)
		used.append(p.name)
		p.born = Person.born_for(rng.randf_range(4.0, 70.0) if rng.randf() < 0.25 else rng.randf_range(16.0, 50.0), day)
		p.traits = _two_traits(rng)
		p.build = Vector2(rng.randf_range(0.94, 1.06), rng.randf_range(0.92, 1.10))
		p.look = Person.random_look(rng)
		for attempt in 40:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * radius
			var q := center + Vector3(cos(a), 0.0, sin(a)) * r
			if t == null or not t.is_water(q.x, q.z):
				p.position = Vector3(q.x, t.get_height(q.x, q.z) if t else center.y, q.z)
				break
		Needs.start(p)
		p.coat_until = day + Clothing.COAT_DAYS   # traen su abrigo (12e; decisión del usuario, 5-dic)
		out.append(add(p))
	for p in out: added.emit(p.id)   # no `changed`: no rearma caminos ni poses de los que ya viven en la aldea (fases 8 y 10 de Gemini)
	return out

## Una familia que llega por mar (paso 11.5·2, Arrivals): una pareja de 20 a 40 años y, si
## `size` da para más, hijos de 2 a 12, con el mismo número de familia, nombres que no se repiten
## en la aldea y parados en la arena alrededor de `at` (nunca en el agua). Devuelve las personas:
## primero la pareja.
const ARRIVAL_NEEDS: float = 80.0   ## cómo bajan del bote los que llegan por mar (comidos, con agua, descansados)

func add_family(size: int, seed: int, at: Vector3, t: TerrainData, day: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7349 + next_id
	var used: Array[String] = []
	var fam := 0
	for p in all():
		used.append(p.name.get_slice(" ", 0))   # el nombre de pila (los náufragos tienen apellido)
		fam = maxi(fam, p.family + 1)
	var out: Array = []
	for i in maxi(size, 1):
		var p := Person.new()
		p.rng.seed = seed * 104729 + next_id * 7907 + 3
		p.sex = ("m" if i == 0 else "f") if i < 2 else ("f" if rng.randf() < 0.5 else "m")
		p.name = _new_name(p.sex, used, rng)
		used.append(p.name)
		p.born = Person.born_for(rng.randf_range(20.0, 40.0) if i < 2 else rng.randf_range(2.0, 12.0), day)
		p.traits = _two_traits(rng)
		p.family = fam
		p.build = Vector2(rng.randf_range(0.94, 1.06), rng.randf_range(0.92, 1.10))
		p.look = Person.random_look(rng)
		p.position = at
		for attempt in 30:
			var a := rng.randf() * TAU
			var q := at + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.8, 2.2 + attempt * 0.2)
			if t == null or not t.is_water(q.x, q.z):
				p.position = Vector3(q.x, t.get_height(q.x, q.z) if t else at.y, q.z)
				break
		for k in Needs.KEYS: Needs.set_value(p, k, ARRIVAL_NEEDS)   # vienen de viaje, con provisiones: no como los náufragos
		p.coat_until = day + Clothing.COAT_DAYS   # y con su abrigo (12e; decisión del usuario, 5-dic)
		out.append(add(p))
	# Una pareja con sus hijos (11.5·3): la carta y el reparto de camas los tratan como familia
	if out.size() >= 2:
		out[0].partner = out[1].id
		out[1].partner = out[0].id
		for k in range(2, out.size()): out[k].parents = [out[1].id, out[0].id]
	for p in out: added.emit(p.id)   # no `changed`: no rearma caminos ni cierra la carta del aldeano al llegar un bote (fases 8 y 10 de Gemini)
	return out

## Nace un bebé (11.5·3, Families): de `mother` y `father`, en su casa (`at`: la puerta), con su
## número de familia, un nombre que no está en la aldea y su aspecto. Hasta los 2 años está en la cuna
## (PeopleSim). Devuelve la persona.
func add_baby(mother: Person, father: Person, day: float, seed: int, at: Vector3, t: TerrainData) -> Person:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7741 + next_id
	var used: Array[String] = []
	for q in all(): used.append(q.name.get_slice(" ", 0))
	var p := Person.new()
	p.rng.seed = seed * 104729 + next_id * 7907 + 5
	p.sex = "f" if rng.randf() < 0.5 else "m"
	p.name = _new_name(p.sex, used, rng)
	p.born = day
	p.traits = _two_traits(rng)
	p.family = mother.family
	p.parents = [mother.id, father.id]
	p.home = mother.home
	p.build = Vector2(rng.randf_range(0.94, 1.06), rng.randf_range(0.92, 1.10))
	p.look = Person.random_look(rng)
	p.position = Vector3(at.x, t.get_height(at.x, at.z) if t else at.y, at.z)
	for k in Needs.KEYS: Needs.set_value(p, k, 100.0)
	p.in_cradle = true   # desde el primer cuadro (si no, se veía hasta su primer paso; el revisor)
	add(p)
	added.emit(p.id)   # no `changed`: rearmaba a todo el pueblo en cada nacimiento (el revisor)
	return p

static func _new_name(sex: String, used: Array[String], rng: RandomNumberGenerator) -> String:
	var pool: Array[String] = PeopleBalance.NAMES_F if sex == "f" else PeopleBalance.NAMES_M
	var free := pool.filter(func(n): return not n in used)
	return free[rng.randi() % free.size()] if not free.is_empty() else pool[rng.randi() % pool.size()]

static func _two_traits(rng: RandomNumberGenerator) -> Array[String]:
	var keys := PeopleBalance.TRAITS.keys()
	keys.sort()
	var a: String = keys[rng.randi() % keys.size()]
	var b := a
	while b == a: b = keys[rng.randi() % keys.size()]
	return [a, b]

static func _spot_near(camp: Vector3, t: TerrainData, rng: RandomNumberGenerator, i: int) -> Vector3:
	for attempt in 30:
		var a := TAU * (i + rng.randf() * 0.6) / PeopleBalance.SURVIVOR_COUNT
		var r := rng.randf_range(2.5, 5.0) + attempt * 0.5   # adentro del círculo de las pilas (CampPlanner)
		var p := camp + Vector3(cos(a), 0.0, sin(a)) * r
		if t == null or not t.is_water(p.x, p.z):
			return Vector3(p.x, t.get_height(p.x, p.z) if t else camp.y, p.z)
	return camp

# ── Guardar y cargar (sección "gente") ──────────────────────────────────────

func save_state() -> Dictionary:
	return {"siguiente_id": next_id, "personas": all().map(func(p): return p.save_state())}

func load_state(d: Dictionary) -> void:
	_by_id.clear()
	_order.clear()
	_list = []
	next_id = maxi(SaveGame.whole(d, "siguiente_id", 1), 1)
	for pd in d.get("personas", []):
		if not pd is Dictionary: continue
		var p := Person.new()
		p.load_state(pd)
		if p.id <= 0 or _by_id.has(p.id): continue   # un id roto o repetido no entra
		add(p)
	changed.emit()
