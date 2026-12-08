extends GutTest
## Las parejas y los hijos (paso 11.5·3, como Banished; docs/ALDEANOS.md 5.16): quiénes se juntan y
## cuándo, que la familia vive junta, cuándo nace un hijo, el bebé en la cuna, el guardado y la carta.
## (La cuna a la puerta y los avisos en el juego, en la sonda: sonda_familias.gd.)

const DAY := 40.0

func _person(pp: People, sex: String, age: float, at := Vector3.ZERO) -> Person:
	var p := pp.add(Person.new())
	p.sex = sex
	p.name = ("Ana" if sex == "f" else "Bruno") + " %d" % p.id
	p.born = Person.born_for(age, DAY)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _hut(s: Sites, at: Vector3) -> int:
	var id := s.place("choza", at)
	s.get_site(id).estado = "lista"
	return id

func _stocks() -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys():
		piles.append({"tipo": kind, "uso": Vector3(6.0, 0.0, -6.0 + k * 2.0), "xf": Transform3D(Basis(), Vector3(6.0, 0.0, -6.0 + k * 2.0))})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	return st

func _run(pp: People, s: Sites, st: Stocks) -> FamiliesRun:
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	autofree(sim)
	var fr := FamiliesRun.new()
	autofree(fr)
	fr.people = pp
	fr.people_sim = sim
	fr.sites = s
	fr.stocks = st
	return fr

## Una tirada del día que sale menor que `under` (para forzar el nacimiento sin depender del azar).
func _rng_under(under: float) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	for k in 5000:
		r.seed = k
		if r.randf() < under:
			r.seed = k
			return r
	return r

func test_quienes_se_juntan() -> void:
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	assert_true(Families.can_pair(w, m, DAY))
	var close_w := _person(pp, "f", 27.0)
	assert_false(Families.can_pair(w, close_w, DAY), "un hombre y una mujer")
	assert_false(Families.can_pair(w, _person(pp, "m", 45.0), DAY), "con no más de 15 años de diferencia")
	assert_false(Families.can_pair(w, _person(pp, "m", 15.0), DAY), "adultos")
	var brother := _person(pp, "m", 26.0)
	brother.parents = [101, 102]
	w.parents = [101, 102]
	assert_false(Families.can_pair(w, brother, DAY), "no los hermanos")
	m.partner = 99
	assert_false(Families.can_pair(w, m, DAY), "ni el que tiene pareja")
	m.partner = -1
	var picked := Families.pick_couple([w, m], DAY, func(_a, _b): return 7)
	assert_eq([picked[0], picked[1], picked[2]], [w, m, 7], "se juntan, con su casa")
	picked = Families.pick_couple(pp.all(), DAY, func(_a, _b): return 7)
	assert_eq([picked[0], picked[1]], [close_w, m], "entre varias, la de menos diferencia (27 y 28)")
	assert_true(Families.pick_couple(pp.all(), DAY, func(_a, _b): return -1).is_empty(), "sin casa, no se juntan")

## La comida que piden un nacimiento y una familia que llega (7-dic): 5 días en primavera y verano; desde el otoño, la que
## falta hasta la primavera (en invierno no crece nada).
func test_la_comida_que_piden_segun_la_estacion() -> void:
	assert_eq(Families.food_days_needed(1), Families.MIN_FOOD_DAYS, "en primavera, lo de siempre")
	assert_eq(Families.food_days_needed(10), Families.MIN_FOOD_DAYS, "en verano, también")
	assert_eq(Families.food_days_needed(15), 14.0, "el primer día del otoño: dos estaciones hasta la primavera")
	assert_eq(Families.food_days_needed(22), 7.0, "el primer día del invierno: una estación")
	assert_eq(Families.food_days_needed(28), Families.MIN_FOOD_DAYS, "el último día del invierno: nunca menos que lo de siempre")
	assert_eq(Families.food_days_needed(29), Families.MIN_FOOD_DAYS, "la primavera siguiente")
	assert_eq(Families.food_days_needed(43), 14.0, "el otoño del segundo año")

## ¿Queda casa para los que esperan en la carpa? (7-dic) Lo que importa son camas JUNTAS: la emulación de 84 días
## (semilla 77) tenía 3 libres para una pareja, pero repartidas, y él murió de frío en la carpa.
func test_queda_casa_para_los_que_esperan() -> void:
	assert_true(Families.room_for_waiting([2, 1], [2]), "la pareja entra en la de dos")
	assert_false(Families.room_for_waiting([1, 1], [2]), "dos camas sueltas no son una casa para la pareja")
	assert_true(Families.room_for_waiting([1, 1], [1, 1]), "dos solos, sí")
	assert_true(Families.room_for_waiting([3, 2], [2, 2, 1]), "de la más grande a la más chica, cada una en la casa más justa")
	assert_false(Families.room_for_waiting([4], [2, 2, 1]), "no hay lugar para todos")
	assert_true(Families.room_for_waiting([0, 0], []), "sin nadie esperando, siempre")
	# El caso de la semilla 77: la choza 29 con 2 libres y la 10 con 1; el bebé en la 29 le quita la casa a la pareja
	assert_true(Families.room_for_waiting([2, 1], [2]))
	assert_false(Families.room_for_waiting([1, 1], [2]), "con el bebé en la choza de dos, la pareja se queda sin casa")
	# El aviso (7-dic): solo cuando alguno no entra; dice cuántos y cuántas camas juntas hacen falta
	assert_eq(Families.waiting_text([2, 1], [2]), "", "si entran, no avisa")
	assert_eq(Families.waiting_text([1, 1], []), "", "sin nadie en la carpa, tampoco")
	assert_eq(Families.waiting_text([1, 1], [2]), "2 personas duermen al raso: falta una casa con 2 camas libres juntas para una familia. Hacé otra choza.")
	assert_eq(Families.waiting_text([], [1]), "Una persona duerme al raso, sin casa. Hacé otra choza.")
	assert_eq(Families.waiting_text([0], [1, 1, 3]), "5 personas duermen al raso: falta una casa con 3 camas libres juntas para una familia. Hacé otra choza.")
	assert_eq(Notices.icon_for(Families.waiting_text([1, 1], [2]), "warning").get_file(), "icon_houses.png", "el aviso, con el ícono de las casas")

func test_cuando_nace_un_hijo() -> void:
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	assert_true(Families.birth_today(w, m, DAY, true, 2, 0, -INF, 20.0, 0.05))
	assert_false(Families.birth_today(w, m, DAY, true, 2, 0, -INF, 20.0, 0.5), "es una chance por día")
	assert_false(Families.birth_today(w, m, DAY, false, 2, 0, -INF, 20.0, 0.05), "viviendo juntos")
	assert_false(Families.birth_today(w, m, DAY, true, 0, 0, -INF, 20.0, 0.05), "con una cama libre")
	assert_false(Families.birth_today(w, m, DAY, true, 2, 4, -INF, 20.0, 0.05), "hasta cuatro hijos")
	assert_false(Families.birth_today(w, m, DAY, true, 2, 0, DAY - 3.0, 20.0, 0.05), "uno por estación")
	assert_false(Families.birth_today(w, m, DAY, true, 2, 0, -INF, 2.0, 0.05), "con comida guardada")
	assert_false(Families.birth_today(w, m, DAY, true, 2, 0, -INF, 20.0, 0.05, false), "si le quita la casa a los que esperan en la carpa, no (7-dic)")
	var autumn := 43.0   # el primer día del otoño del segundo año: faltan 14 días para la primavera
	assert_false(Families.birth_today(w, m, autumn, true, 2, 0, -INF, 10.0, 0.05), "en otoño, 10 días de comida no alcanzan para el invierno")
	assert_true(Families.birth_today(w, m, autumn, true, 2, 0, -INF, 15.0, 0.05), "con comida hasta la primavera, sí")
	w.needs["saciedad"] = 5.0
	w.needs["hidratacion"] = 5.0
	assert_false(Families.birth_today(w, m, DAY, true, 2, 0, -INF, 20.0, 0.05), "y ánimo")
	var old := _person(pp, "f", 45.0)
	assert_false(Families.birth_today(old, m, DAY, true, 2, 0, -INF, 20.0, 0.05), "la madre, hasta los 42")
	var baby := _person(pp, "f", 1.0)
	assert_true(Families.is_baby(baby, DAY))
	assert_false(Families.is_baby(_person(pp, "m", 3.0), DAY), "a los 2 ya camina")
	assert_eq(Families.couple_text("Ana", "Bruno", "la choza"), "Ana y Bruno se juntaron: viven en la choza.")
	assert_eq(Families.birth_text("Lucía", "f", "Ana", "Bruno"), "Nació Lucía, hija de Ana y Bruno.")

func test_la_familia_vive_junta() -> void:
	var s := Sites.new()
	var a := _hut(s, Vector3(20, 0, 0))
	var b := _hut(s, Vector3(-20, 0, 0))
	var pp := People.new()
	var w := _person(pp, "f", 25.0, Vector3(20, 0, 0))
	var m := _person(pp, "m", 28.0, Vector3(-20, 0, 0))
	w.home = a
	m.home = b
	w.family = 3
	m.family = 3
	var ch := Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3(1, 0, 1)])
	assert_eq(w.home, m.home, "la pareja que vivía separada se reúne")
	assert_eq(ch.size(), 1, "se muda uno solo")
	# Una familia que no cabe en ninguna casa no se separa ni va a la carpa: espera como está
	var home_now := w.home
	var other := b if home_now == a else a
	for k in 2: _person(pp, "m", 30.0 + k).home = home_now   # la de ellos, llena (4 de 4)
	for k in 3: _person(pp, "m", 40.0 + k).home = other      # la otra, con una cama
	var kid := _person(pp, "f", 6.0)
	kid.family = 3
	var kid2 := _person(pp, "m", 4.0)
	kid2.family = 3
	Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3(1, 0, 1)])
	assert_eq([w.home, m.home], [home_now, home_now], "los padres se quedan donde están")
	assert_eq([kid.home, kid2.home], [-1, -1], "y los hijos esperan en la carpa: no se reparten sueltos")
	# Los solteros, como siempre, pero a la casa de una familia no entran
	var single := _person(pp, "m", 33.0)
	assert_false(Homes.family_members(pp.all()).has(single.id))
	var s3 := Sites.new()
	var fam_hut := _hut(s3, Vector3(5, 0, 0))
	var far_hut := _hut(s3, Vector3(60, 0, 0))
	var pp3 := People.new()
	var a1 := _person(pp3, "f", 25.0)
	var a2 := _person(pp3, "m", 28.0)
	for q in [a1, a2]:
		q.family = 1
		q.home = fam_hut
	var loner := _person(pp3, "m", 30.0)
	Homes.plan(pp3.all(), s3, Vector3.ZERO, [Vector3(1, 0, 1)])
	assert_eq(loner.home, far_hut, "el soltero va a la otra casa aunque quede más lejos")

func test_a_la_manana_se_juntan_y_nace_un_hijo() -> void:
	var s := Sites.new()
	var hut := _hut(s, Vector3(20, 0, 0))
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	var st := _stocks()
	var fr := _run(pp, s, st)
	var seen: Array = []
	fr.couple.connect(func(a, b, h): seen.append([a, b, h]))
	fr.morning(DAY, RandomNumberGenerator.new())
	assert_eq(seen, [[w.id, m.id, hut]], "se juntan: hay una choza con lugar")
	assert_eq([w.partner, m.partner], [m.id, w.id])
	assert_eq(w.family, m.family)
	assert_true(w.family >= 0)
	assert_eq([w.home, m.home], [hut, hut], "y viven en ella")
	# Al otro día, con la tirada a favor, nace un hijo en la choza
	var born: Array = []
	fr.born.connect(func(id): born.append(id))
	fr.morning(DAY + 1.0, _rng_under(Families.BIRTH_CHANCE))
	assert_eq(born.size(), 1, "nace uno")
	var baby := pp.get_person(born[0])
	assert_eq(baby.parents, [w.id, m.id])
	assert_eq(baby.family, w.family)
	assert_eq(baby.home, hut, "en la casa de sus padres")
	assert_true(Families.is_baby(baby, DAY + 1.0))
	# Al día siguiente no nace otro (uno por estación) y nadie se junta con el bebé
	fr.morning(DAY + 2.0, _rng_under(Families.BIRTH_CHANCE))
	assert_eq(born.size(), 1, "uno por estación")
	# Sin casa con lugar, no se juntan
	var s2 := Sites.new()
	var pp2 := People.new()
	_person(pp2, "f", 25.0)
	_person(pp2, "m", 28.0)
	var fr2 := _run(pp2, s2, st)
	var seen2: Array = []
	fr2.couple.connect(func(a, b, h): seen2.append(h))
	fr2.morning(DAY, RandomNumberGenerator.new())
	assert_true(seen2.is_empty(), "sin casa, no")

func test_el_bebe_en_la_cuna_y_se_guarda() -> void:
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	w.family = 2
	m.family = 2
	w.home = 5
	var baby := pp.add_baby(w, m, DAY, 9, Vector3(3, 0, 3), null)
	assert_true(baby.name.get_slice(" ", 0) != w.name.get_slice(" ", 0))
	assert_eq([baby.home, baby.family, baby.parents], [5, 2, [w.id, m.id]])
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), Vector3.ZERO)
	autofree(sim)
	Clock.day = int(DAY)
	Clock.hour = 10.0
	var at := baby.position
	sim.think(baby, 5.0)
	assert_true(baby.in_cradle and baby.hidden(), "en la cuna: no se lo ve")
	assert_eq(baby.position, at, "ni camina")
	assert_eq(baby.current_step().get("k"), "esperar", "y tiene su plan (nadie lo cuenta como ocioso)")
	assert_eq(Needs.value(baby, Needs.SATIETY), 100.0, "ni necesita nada")
	var q := Person.new()
	q.load_state(JSON.parse_string(JSON.stringify(baby.save_state())))
	assert_eq([q.parents, q.family], [[w.id, m.id], 2], "los padres y la familia se guardan")
	w.partner = m.id
	var r := Person.new()
	r.load_state(JSON.parse_string(JSON.stringify(w.save_state())))
	assert_eq(r.partner, m.id, "la pareja también")
	# La carta
	m.partner = w.id
	assert_eq(VillagerCard.family_text(w, pp, DAY), "Pareja de %s · hijos: %s (en la cuna)" % [m.name.get_slice(" ", 0), baby.name.get_slice(" ", 0)])
	assert_eq(VillagerCard.family_text(baby, pp, DAY), "%s de %s y %s" % ["Hija" if baby.sex == "f" else "Hijo", w.name.get_slice(" ", 0), m.name.get_slice(" ", 0)])

func test_la_familia_que_llega_por_mar_es_pareja_con_hijos() -> void:
	var pp := People.new()
	var fam := pp.add_family(4, 11, Vector3.ZERO, null, DAY)
	assert_eq([fam[0].partner, fam[1].partner], [fam[1].id, fam[0].id])
	assert_eq(fam[2].parents, [fam[1].id, fam[0].id], "los hijos, de los dos")
	assert_eq(Homes.families(pp.all()).size(), 1, "una familia de cuatro, que vive junta")

## Lo del revisor: la viudez, el nacimiento sin rearmar el pueblo, el bebé que se muda con su casa y
## una línea por familia que se muda.
func test_lo_del_revisor() -> void:
	var s := Sites.new()
	var a := _hut(s, Vector3(20, 0, 0))
	var b := _hut(s, Vector3(-20, 0, 0))
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	for q in [w, m]:
		q.family = 4
		q.home = a
	w.partner = m.id
	m.partner = w.id
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.setup(pp, null, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	var rebuilt := [0]
	pp.changed.connect(func(): rebuilt[0] += 1)
	var baby := pp.add_baby(w, m, DAY, 3, Sites.door_of(s.get_site(a)), null)
	assert_true(baby.in_cradle, "en la cuna desde que nace")
	assert_eq(rebuilt[0], 0, "nacer no rearma a todo el pueblo")
	# La familia se muda: el bebé (y su cuna) con ella
	for q in [w, m, baby]: q.home = b
	Clock.day = int(DAY)
	Clock.hour = 10.0
	sim.think(baby, 1.0)
	assert_almost_eq(baby.position.distance_to(Sites.door_of(s.get_site(b))), 0.0, 0.01, "el bebé va a la casa nueva")
	# Una línea por familia
	var lines := Homes.news([[w.id, b, a], [m.id, b, a], [baby.id, b, a]], pp, s, Vector3.ZERO, [])
	assert_eq(lines.size(), 1, str(lines))
	assert_string_contains(lines[0], "La familia de ")
	# La viudez: quien queda, libre
	sim.die(m, "frío")
	assert_eq(w.partner, -1, "la viuda queda sin pareja")

## Una familia que ya vive junta se muda junta a una casa mucho más cerca de su trabajo, como cualquiera (la
## auditoría del 7-dic: una pareja de hacheros vivía a 194 m de su leñera con dos camas libres en la choza de al lado).
func test_la_familia_se_muda_junta_cerca_del_trabajo() -> void:
	var pp := People.new()
	var s := Sites.new()
	var far := _hut(s, Vector3(0, 0, 0))
	var yard := s.place("lenera", Vector3(190, 0, 0))
	s.get_site(yard).estado = "lista"
	var near := _hut(s, Vector3(182, 0, 6))
	var a := _person(pp, "m", 30.0)
	var b := _person(pp, "f", 28.0)
	a.family = 1
	b.family = 1
	a.home = far
	b.home = far
	a.job = yard
	b.job = yard
	var ch := Homes.plan(pp.all(), s, Vector3.ZERO, [])
	assert_eq(ch.size(), 2, "los dos se mudan")
	assert_eq(a.home, near)
	assert_eq(b.home, near)
	# Ya están en la mejor: nadie se mueve
	var ch2 := Homes.plan(pp.all(), s, Vector3.ZERO, [])
	assert_true(ch2.is_empty(), "ya están cerca: nadie se mueve")
	# Una casa algo mejor, pero que les ahorra menos de MOVE_GAIN: no (no vale el trastorno; el revisor)
	var closer := _hut(s, Vector3(182.0 + PeopleBalance.MOVE_GAIN * 0.5, 0, 6))
	var ch3 := Homes.plan(pp.all(), s, Vector3.ZERO, [])
	assert_true(ch3.is_empty(), "ahorra %d m: se quedan" % int(PeopleBalance.MOVE_GAIN * 0.5))
	assert_eq(a.home, near)
	assert_ne(a.home, closer)

## Una familia en la carpa, en verano, no sale a una casa que le queda mucho más lejos de su lugar que la carpa (como el
## que está solo; la auditoría del 7-dic: una familia salía a la choza del barrero, a 146 m, y el molinero caminaba medio
## día). En invierno, sí: el calor de la casa salva vidas.
func test_la_familia_de_la_carpa_no_va_a_una_casa_lejos_en_verano() -> void:
	var pp := People.new()
	var s := Sites.new()
	var mill := s.place("molino", Vector3(5, 0, 0))
	s.get_site(mill).estado = "lista"
	var far := _hut(s, Vector3(140, 0, 0))
	var a := _person(pp, "m", 30.0)
	var b := _person(pp, "f", 28.0)
	a.family = 1
	b.family = 1
	a.job = mill
	b.job = mill
	var tents := [Vector3(0, 0, 6)]
	var summer := Homes.plan(pp.all(), s, Vector3.ZERO, tents, Callable(), Homes.reach_for(1))
	assert_true(summer.is_empty(), "en verano se quedan en la carpa, junto al molino")
	assert_eq(a.home, -1)
	var winter := Homes.plan(pp.all(), s, Vector3.ZERO, tents, Callable(), Homes.reach_for(3))
	assert_eq(winter.size(), 2, "en invierno, a cualquier casa: se mudan los dos (7-dic)")
	assert_eq(a.home, far)
	assert_eq(b.home, far)

## El que nace no le quita la casa a la familia que espera en la carpa (7-dic; la emulación de 84 días, semilla 77): la
## pareja de la carpa necesita dos camas juntas y la única casa con dos libres es la de los que van a tener un hijo.
func test_el_que_nace_no_le_quita_la_casa_a_los_de_la_carpa() -> void:
	var s := Sites.new()
	var hut_a := _hut(s, Vector3(20, 0, 0))
	var hut_b := _hut(s, Vector3(-20, 0, 0))
	var pp := People.new()
	var w := _person(pp, "f", 25.0)
	var m := _person(pp, "m", 28.0)
	w.partner = m.id
	m.partner = w.id
	w.family = 3
	m.family = 3
	w.home = hut_a
	m.home = hut_a
	var beds_a := Sites.beds_of(s.get_site(hut_a))
	for i in beds_a - 4: _person(pp, "m", 60.0 + i).home = hut_a   # en la choza de ellos quedan dos camas libres
	for i in Sites.beds_of(s.get_site(hut_b)) - 1: _person(pp, "m", 62.0 + i).home = hut_b   # en la otra, una
	var c1 := _person(pp, "m", 30.0)
	var c2 := _person(pp, "f", 29.0)
	c1.partner = c2.id
	c2.partner = c1.id
	c1.family = 7
	c2.family = 7   # en la carpa, esperando una casa donde entren los dos
	var fr := _run(pp, s, _stocks())
	assert_eq(fr.waiting_groups(), [2], "la pareja espera junta")
	assert_eq(fr.free_by_house(), [2, 1], "dos libres en la choza de ellos, una en la otra")
	var born: Array = []
	fr.born.connect(func(id): born.append(id))
	fr.morning(DAY, _rng_under(Families.BIRTH_CHANCE))
	assert_eq(born.size(), 0, "no nace: le quitaría a la pareja la única casa con dos camas")
	# Con la pareja ya en una casa, sí
	var hut_c := _hut(s, Vector3(0, 0, 30))
	c1.home = hut_c
	c2.home = hut_c
	fr.morning(DAY + 1.0, _rng_under(Families.BIRTH_CHANCE))
	assert_eq(born.size(), 1, "sin nadie esperando, nace")

