extends GutTest
## La obra puesta a mano limpia su lugar (decisión del usuario, 6-dic: como Farthest Frontier): lo que cae
## en su huella (la tierra pisada y sus pilas) se marca para talar y la obra no se levanta hasta que no
## quede nada en pie; el material llega mientras tanto. Los peones libres van a lo marcado. Cancelarla
## desmarca solo lo que marcó ella. Se guarda. La ficha y el aviso dicen por qué espera.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size(): st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
	return st

func test_la_huella() -> void:
	var at := Vector3(50, 0, 50)
	var info: Dictionary = Sites.BUILDINGS["choza"]
	var hx: float = float(info.solido[0]) * 0.5 + Sites.CLEAR_MARGIN
	assert_true(Sites.clearing_hit("choza", at, 0.0, at, 0.45), "el medio")
	# La esquina de la planta, adentro de la casa
	var corner := at + Vector3(float(info.solido[0]) * 0.5 - 0.2, 0, float(info.solido[1]) * 0.5 - 0.2)
	assert_true(Sites.clearing_hit("choza", at, 0.0, corner, 0.45))
	# El patio (10-dic, radio 4,5): se limpia todo lo que cae en su círculo, más allá de la tierra pisada
	assert_gt(float(info.radio), hx, "el patio pasa la tierra pisada")
	assert_true(Sites.clearing_hit("choza", at, 0.0, at + Vector3(float(info.radio) + 0.3, 0, 0), 0.45), "el tronco que roza el patio, sí")
	assert_false(Sites.clearing_hit("choza", at, 0.0, at + Vector3(float(info.radio) + 0.6, 0, 0), 0.45), "afuera del patio, no")
	# Una obra con planta más ancha que su radio (la salina): la planta, girada como ella
	var salt: Dictionary = Sites.BUILDINGS["salina"]
	var shx: float = float(salt.solido[0]) * 0.5 + Sites.CLEAR_MARGIN
	var shz: float = float(salt.solido[1]) * 0.5 + Sites.CLEAR_MARGIN
	var wide := at + Vector3(shx - 0.1, 0, 0)
	assert_gt(shx - 0.1, float(salt.radio), "afuera de su círculo: lo decide la planta")
	assert_true(Sites.clearing_hit("salina", at, 0.0, wide, 0.0))
	assert_eq(Sites.clearing_hit("salina", at, PI * 0.5, wide, 0.0), shx - 0.1 < shz, "girada, el ancho es el del fondo")
	# Las pilas de un taller: el lugar de su pila también se limpia
	var lodge: Dictionary = Sites.BUILDINGS["lenador"]
	var pile_off: Vector3 = lodge.pilas[0][1]
	var by_pile := at + pile_off + Vector3(1.2, 0, 0)   # afuera de la planta con su margen, al lado de la pila
	assert_false(absf(by_pile.x - at.x) < float(lodge.solido[0]) * 0.5 + Sites.CLEAR_MARGIN + 0.45, "afuera de la planta")
	assert_true(Sites.clearing_hit("lenador", at, 0.0, by_pile, 0.45), "donde va su pila")

func test_no_se_levanta_hasta_que_esta_limpio() -> void:
	var s := Sites.new()
	var id := s.place("choza", Vector3(20, 0, 0))
	s.set_clearing(id, [3, 7], [3])
	var h := s.get_site(id)
	h.llego = Sites.pide_of(h).duplicate()
	assert_true(s.supplied(id), "el material llegó mientras tanto")
	assert_eq(s.next_build(Vector3.ZERO, 0.0, false, {}), -1, "con los dos en pie, nadie la levanta")
	assert_eq(s.next_build(Vector3.ZERO, 0.0, false, {3: true}), -1, "con uno en pie, tampoco")
	assert_eq(s.next_build(Vector3.ZERO, 0.0, false, {3: true, 7: true}), id, "limpio, se levanta")
	var left := Sites.clearing_left(h, {3: true}, {})
	assert_eq(int(left.en_pie), 1)
	assert_eq(int(left.sin_marcar), 1)
	var plain := s.place("choza", Vector3(-40, 0, 0))   # la de las sondas y el jugador emulado: sin nada que talar
	s.get_site(plain).llego = Sites.pide_of(s.get_site(plain)).duplicate()
	assert_eq(s.next_build(Vector3(-40, 0, 0), 0.0, false, {}), plain, "sin `talar`, como siempre")

func test_el_peon_tala_primero_y_despues_construye() -> void:
	var at := Vector3(200, 0, 200)
	var h := Harvest.new()
	h.build({"pine_large": [Transform3D(Basis(), at + Vector3(1.5, 0, 1.0))]})
	var tree := 0
	assert_eq(h.nodes[tree].tipo, "arbol")
	var s := Sites.new()
	var id := s.place("choza", at)
	h.mark([tree], true)
	s.set_clearing(id, [tree], [tree])
	var site := s.get_site(id)
	site.llego = Sites.pide_of(site).duplicate()
	var st := _stocks(at + Vector3(-20, 0, 0), {"nabo": 20})
	var pp := People.new()
	var p := _adult(pp, at + Vector3(4, 0, 4))
	var ctx := {"hour": 10.0, "camp": at + Vector3(-20, 0, 0), "from": p.position, "stocks": st, "sites": s, "harvest": h, "water": [], "tent": at + Vector3(-18, 0, 2), "day": Clock.day, "air": 15.0}
	var d := Decider.choose(p, ctx)
	assert_eq(String(d.why[0][0]), "cosechar", "primero tala lo que tapa la obra: %s" % str(d.why.slice(0, 3)))
	assert_false(d.why.any(func(w): return String(w[0]) == "construir"), "y no la levanta entre los árboles")
	h.gone[tree] = true
	h.marked.erase(tree)
	var d2 := Decider.choose(p, ctx)
	assert_eq(String(d2.why[0][0]), "construir", "limpio, la levanta: %s" % str(d2.why.slice(0, 3)))

func test_cancelar_desmarca_solo_lo_suyo() -> void:
	var s := Sites.new()
	var a := s.place("choza", Vector3(20, 0, 0))
	var b := s.place("choza", Vector3(30, 0, 0))
	s.set_clearing(a, [1, 2, 3], [1, 2])   # el 3 ya lo había marcado el jugador
	s.set_clearing(b, [2, 9], [9])          # el 2 también tapa la otra obra
	assert_eq(s.release_marks(a), [1], "ni lo que marcó el jugador ni lo que necesita la otra obra")
	assert_true(2 in s.get_site(b).marcados, "el 2 pasa a ser de la otra (el revisor: quedaba marcado sin dueño)")
	s.cancel(a)
	var rest := s.release_marks(b)
	rest.sort()
	assert_eq(rest, [2, 9], "cancelada la otra, se desmarca también el 2")

## Las marcas de las obras y de los caminos se ven (el revisor): la obra cancelada le pasa al camino lo que
## todavía lo tapa, y el camino que se quita le pasa a la obra lo que la tapa.
func test_obras_y_caminos_se_pasan_las_marcas() -> void:
	var s := Sites.new()
	var a := s.place("choza", Vector3(20, 0, 0))
	s.set_clearing(a, [4, 5], [4, 5])
	var rd := Roads.new()
	rd.roads.append({"id": 1, "tramos": [{"tapan": [5, 6]}], "marcados": [6]})
	var out := rd.adopt_marks(s.release_marks(a))
	assert_eq(out, [4], "el 5 lo necesita el camino: no se desmarca")
	assert_true(5 in rd.roads[0].marcados)
	var b := s.place("choza", Vector3(-30, 0, 0))
	s.set_clearing(b, [6], [])   # el 6 ya estaba marcado (por el camino)
	assert_eq(s.adopt_marks([6, 7]), [7], "al quitar el camino, la obra se queda con el 6")
	assert_true(6 in s.get_site(b).marcados)

func test_lo_que_tapa_a_las_casas() -> void:
	var s := Sites.new()
	var house := s.place("choza", Vector3(20, 0, 0))
	var shop := s.place("lenador", Vector3(-40, 0, 0))
	s.set_clearing(house, [1, 2], [1, 2])
	s.set_clearing(shop, [3], [3])
	assert_eq(s.house_clearing({1: true}), [2], "solo lo de las casas, y lo que sigue en pie")
	var h := s.get_site(house)
	h.estado = "lista"
	assert_eq(s.house_clearing({}), [], "terminada, ya no")

func test_la_huella_de_la_cantera_y_la_pila_girada() -> void:
	var at := Vector3(50, 0, 50)
	var info: Dictionary = Sites.BUILDINGS["cantera"]
	var c: Vector3 = Sites.solid_center(info)
	for yaw in [0.0, 0.7, PI * 0.5]:
		var wall: Vector3 = at + Basis(Vector3.UP, yaw) * (c - Vector3(0, 0, float(info.solido[1]) * 0.5 - 0.1))   # la pared de atrás: la planta va corrida hacia atrás (solido_c)
		var dirt_hz: float = float(info.solido[1]) * 0.5 + Sites.CLEAR_MARGIN + 0.45
		assert_gt(absf((Basis(Vector3.UP, -yaw) * (wall - at)).z), dirt_hz, "afuera de la tierra pisada centrada: lo que se escapaba")
		assert_true(Sites.clearing_hit("cantera", at, yaw, wall, 0.45), "la pared de atrás, girada %.1f" % yaw)
		assert_true(Sites.clearing_hit("cantera", at, yaw, at + Basis(Vector3.UP, yaw) * Vector3(float(info.radio) - 0.2, 0, 0), 0.45), "adentro del radio de siempre")
	var lodge: Dictionary = Sites.BUILDINGS["lenador"]
	var yaw := 0.9
	var pile_at: Vector3 = at + Basis(Vector3.UP, yaw) * (lodge.pilas[0][1] as Vector3)
	var yard: Array = Sites.yard_piles({"tipo": "lenador", "pos": at, "yaw": yaw})
	assert_almost_eq((yard[0][1] as Transform3D).origin.distance_to(pile_at), 0.0, 0.01, "el giro de la pila como lo pone el juego")
	var by_pile := pile_at + Basis(Vector3.UP, yaw) * Vector3(1.2, 0, 0)
	assert_true(Sites.clearing_hit("lenador", at, yaw, by_pile, 0.45), "al lado de la pila, girada")

func test_se_guarda() -> void:
	var s := Sites.new()
	var id := s.place("choza", Vector3(20, 0, 0))
	s.set_clearing(id, [4, 5], [5])
	var back := Sites.new()
	back.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	var h := back.get_site(id)
	assert_eq(h.get("talar", []), [4, 5])
	assert_eq(h.get("marcados", []), [5])
	assert_eq(back.next_build(Vector3.ZERO, 0.0, false, {4: true}), -1, "cargada, sigue esperando que talen el 5")

func test_lo_que_dice() -> void:
	assert_string_contains(Sites.clearing_text(3, 0), "espera que talen 3 árboles o rocas")
	assert_string_contains(Sites.clearing_text(1, 0), "un árbol o roca")
	assert_string_contains(Sites.clearing_text(3, 2), "2 árboles o rocas en su lugar que nadie marcó")
	assert_eq(Sites.slow_why(10.0, 2, false, "", 3, 0), "", "todavía no pasaron tres días")
	assert_string_contains(Sites.slow_why(80.0, 0, false, "", 3, 0), "no hay ninguno", "sin peones libres")
	assert_string_contains(Sites.slow_why(80.0, 2, true, "", 3, 0), "espera que talen", "con prioridad también lo dice: la prioridad no tala")
	assert_string_contains(Sites.slow_why(80.0, 2, false, "", 3, 1), "nadie marcó")
	assert_string_contains(Sites.slow_why(80.0, 2, false, "", 3, 0, 3), "junto a los lobos", "lo que nadie va a talar: lo dice")
	assert_string_contains(Sites.slow_why(80.0, 2, false, "", 3, 0, 1), "con otra cosa", "si se puede talar algo, no")

## Lo que tapa una obra se tala antes que lo demás que haya marcado, aunque quede más lejos (el año emulado
## del 6-dic: dos chozas en lotes con árboles, 16 días al 0 % detrás de las matas de bayas marcadas; la
## gente se heló en las carpas). Y lo de una obra con prioridad, antes que lo de las otras.
func test_lo_que_tapa_la_obra_se_tala_antes() -> void:
	var at := Vector3(200, 0, 200)
	var h := Harvest.new()
	h.build({"pine_large": [Transform3D(Basis(), at + Vector3(1.5, 0, 1.0)), Transform3D(Basis(), at + Vector3(40, 0, 0)), Transform3D(Basis(), at + Vector3(81.5, 0, 1.0))]})
	assert_lt(h.nodes[0].pos.distance_to(at), 3.0, "el 0, en el lugar de la obra")
	var s := Sites.new()
	var id := s.place("choza", at)
	var far := s.place("choza", at + Vector3(80, 0, 0))
	h.mark([0, 1, 2], true)   # el 1 lo marcó el jugador para leña, al lado del peón
	s.set_clearing(id, [0], [0])
	s.set_clearing(far, [2], [2])
	var st := _stocks(at + Vector3(-20, 0, 0), {"nabo": 20})
	var pp := People.new()
	var p := _adult(pp, at + Vector3(38, 0, 2))
	var ctx := {"hour": 10.0, "camp": at + Vector3(-20, 0, 0), "from": p.position, "stocks": st, "sites": s, "harvest": h, "water": [], "tent": at + Vector3(-18, 0, 2), "day": Clock.day, "air": 15.0}
	var d := Decider.choose(p, ctx)
	assert_eq(String(d.why[0][0]), "cosechar", str(d.why.slice(0, 3)))
	assert_eq(int(d.reserve_node), 0, "el que tapa una obra, y de esos el más cerca; no el marcado suelto que tiene al lado")
	s.set_priority(far, 1)
	var d2 := Decider.choose(p, ctx)
	assert_eq(int(d2.reserve_node), 2, "con prioridad, lo de esa obra antes que lo de la otra")
	assert_eq(s.obra_clearing({0: true}), [2], "lo que sigue en pie")
	s.get_site(far).estado = "lista"
	assert_eq(s.obra_clearing({}), [0], "terminada, ya no cuenta")

## La obra junto a los lobos o a un jabalí espera: nadie le lleva material ni la levanta (la aldea de muestra
## del 6-dic, semilla 314: una obra junto a un revolcadero y once muertos en tres días, uno detrás del otro).
func test_la_obra_en_peligro_espera() -> void:
	var s := Sites.new()
	var near := s.place("choza", Vector3(20, 0, 0))
	var far := s.place("choza", Vector3(200, 0, 0))
	var wallow := Vector3(22, 0, 0)
	var danger := func(q: Vector3) -> bool: return q.distance_to(wallow) < 20.0
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 10})[0], near, "sin peligro, la más cerca")
	assert_eq(s.next_haul(Vector3.ZERO, {"madera": 10}, 0.0, {}, false, danger)[0], far, "la que está junto al revolcadero espera")
	for id in [near, far]: s.get_site(id).llego = Sites.pide_of(s.get_site(id)).duplicate()
	assert_eq(s.next_build(Vector3.ZERO), near)
	assert_eq(s.next_build(Vector3.ZERO, 0.0, false, {}, danger), far, "y nadie la levanta")
	s.get_site(far).estado = "lista"
	assert_eq(s.next_build(Vector3.ZERO, 0.0, false, {}, danger), -1, "si solo queda la peligrosa, nada")
