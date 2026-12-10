extends GutTest
## El almacén con su gente (docs/ALDEANOS.md 5.35, pedido del usuario; como el Storehouse de Manor Lords): qué
## guarda, de dónde lo traen sus almaceneros (la pila más cargada; no de otro almacén; no el insumo que un taller
## tiene al lado) y que el mercader saque del granero y del almacén.

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## Un edificio terminado con sus pilas, como lo arma main al terminarse.
func _with_piles(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := _built(s, tipo, at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3], Storage.cap_of(s.get_site(id)))   # como main (5.35: con su tope)
	return id

func _pile_of(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id and st.piles[i].tipo == kind: return i
	return -1

func _empty_stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([])
	return st

func test_que_guarda_el_almacen() -> void:
	var kinds: Array = Sites.BUILDINGS.almacen.almacena
	for k in ["leña", "tablones", "tejas", "piel", "abrigo", "tela", "ropa", "zapatos"]: assert_true(k in kinds, k)
	for k in ["sal", "lino", "arcilla", "mineral", "arco", "flechas"]: assert_true(k in kinds, "%s: tiene dónde guardarse (la tanda de almacenes)" % k)
	for k in ["madera", "piedra", "harina", "grano", "gavilla"]: assert_false(k in kinds, "%s: va al depósito o al granero" % k)
	for k in kinds: assert_false(Stocks.is_food(k), "%s: la comida va al granero" % k)
	assert_eq(Sites.BUILDINGS.almacen.pilas.size(), kinds.size(), "una pila por cosa")
	assert_eq(int(Sites.BUILDINGS.almacen.puestos), 2)
	assert_eq(Barrows.capacity_of({"tipo": "almacen", "estado": "lista"}), 2, "con sus dos carretillas")
	assert_true(Storage.is_store({"tipo": "almacen"}) and Storage.is_store({"tipo": "granero"}))
	assert_true(Storage.is_store({"tipo": "deposito"}), "el depósito tiene su gente (la tanda de almacenes, como el patio de Farthest Frontier)")
	assert_eq(Storage.cap_of({"tipo": "deposito"}), 0, "y sigue sin tope")

## La leña de la leñera lejos, al almacén cerca de las casas (lo que más mataba: 5.32).
func test_trae_la_lena_de_la_lenera() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var yard := _with_piles(s, st, "lenera", Vector3(60, 0, 0))
	st.piles[_pile_of(st, yard, "leña")].n = 40
	var h := Storage.next_haul(s.get_site(store), st, s)
	assert_eq(String(h.get("tipo", "")), "leña")
	assert_eq(int(h.origen), _pile_of(st, yard, "leña"))
	assert_eq(int(h.destino), _pile_of(st, store, "leña"))
	assert_eq(int(h.n), Storage.CARRY)
	# Con dos pilas llenas, la más cerca; con una más cargada lejos, esa (hasta lo que se lleva)
	var near := _with_piles(s, st, "aserradero", Vector3(30, 0, 0))
	st.piles[_pile_of(st, near, "tablones")].n = 40
	assert_eq(String(Storage.next_haul(s.get_site(store), st, s).tipo), "tablones", "las dos dan un viaje entero: la más cerca")
	st.piles[_pile_of(st, near, "tablones")].n = 2
	assert_eq(String(Storage.next_haul(s.get_site(store), st, s, Barrows.load_for(Storage.CARRY)).tipo), "leña", "con la carretilla, la que la llena")

## No el insumo que un taller tiene al lado (la piel junto a la curtiduría: 5.28, cada taller junto a su insumo).
func test_deja_el_insumo_junto_a_su_taller() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var lodge := _with_piles(s, st, "cazador", Vector3(60, 0, 0))
	st.piles[_pile_of(st, lodge, "piel")].n = 8
	assert_eq(String(Storage.next_haul(s.get_site(store), st, s).get("tipo", "")), "piel", "sin curtiduría al lado, se la lleva")
	_built(s, "curtiduria", Vector3(66, 0, 10))
	assert_true(Storage.next_haul(s.get_site(store), st, s).is_empty(), "con la curtiduría al lado, la piel se queda")
	assert_true(Storage.input_users(s).has("piel"))
	assert_true(Storage.input_users(s)["piel"].size() == 1)

## No de otro almacén ni del granero (no se pasan cosas entre ellos), y el tope cuenta lo que viene.
func test_no_saca_de_otro_almacen_y_respeta_el_tope() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var a := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var b := _with_piles(s, st, "almacen", Vector3(150, 0, 0))
	st.piles[_pile_of(st, b, "tablones")].n = 50
	assert_true(Storage.next_haul(s.get_site(a), st, s).is_empty(), "los tablones del otro almacén no se tocan")
	var mill := _with_piles(s, st, "aserradero", Vector3(-70, 0, 0))
	st.piles[_pile_of(st, mill, "tablones")].n = 50
	s.expect_granary(a, "tablones", Storage.cap_of(s.get_site(a)) - 3, 9)
	assert_eq(int(Storage.next_haul(s.get_site(a), st, s).n), 3, "lo que viene en camino cuenta: entran 3")
	s.release(9)


## El almacenero en el Decider: con la carretilla de su almacén, lo de cuatro viajes de una vez.
func test_el_almacenero_va_con_la_carretilla() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var yard := _with_piles(s, st, "lenera", Vector3(70, 0, 0))
	st.piles[_pile_of(st, yard, "leña")].n = 40
	var pp := People.new()
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	p.position = Barrows.stand_point(s.get_site(store))
	p.job = store
	var ctx := {"hour": 9.0, "camp": Vector3(-40, 0, 0), "from": p.position, "stocks": st, "sites": s, "day": Clock.day, "air": 15.0, "job": s.get_site(store)}
	var d := Decider.choose(p, ctx)
	assert_eq(d.why[0][0], "oficio")
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "carretilla", "ir", "tomar", "ir", "dejar", "ir", "carretilla"])
	assert_eq(int(d.plan[3].n), Barrows.load_for(Storage.CARRY))
	assert_eq(int(d.plan[5].pila), _pile_of(st, store, "leña"), "la deja en la pila del almacén")
	assert_eq(d.reserve_barrow, store)

## El mercader saca del granero y del almacén (antes los evitaba: con la comida en el granero, el puesto se vaciaba).
func test_el_mercader_saca_del_granero() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var g := _with_piles(s, st, "granero", Vector3(30, 0, 0))
	st.piles[_pile_of(st, g, "queso")].n = 40
	var stall := _built(s, "puesto", Vector3(0, 0, 0))
	var job := Market.fill_job(s.get_site(stall), s, st, [])
	assert_eq(String(job.get("que", "")), "comida")
	assert_eq(int(job.get("pila", -1)), _pile_of(st, g, "queso"), "del granero")
	# Y el despensero no saca del puesto (el puesto no es una pila): no hay ida y vuelta
	assert_true(Storage.next_haul(s.get_site(g), st, s).is_empty(), "no hay de dónde traer")

## El tope es del edificio entero y vale para todos (5.35, medido: el que cosechaba al lado del granero lo dejaba
## en sus pilas y llegó a 214 de 200): con el almacén lleno, lo que se deja va a la otra pila de su tipo; si no
## hay otra, igual entra (nada se pierde).
func test_lleno_no_recibe_mas_si_hay_otra_pila() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var mine := _pile_of(st, store, "tablones")
	var near := Vector3(1, 0, 1)
	assert_eq(st.drop_pile("tablones", near), mine, "la única pila de tablones")
	st.piles[_pile_of(st, store, "leña")].n = Storage.cap_of(s.get_site(store))
	assert_true(st.owner_full(store))
	assert_eq(st.drop_pile("tablones", near), mine, "lleno, pero no hay otra pila: entra igual")
	var mill := _with_piles(s, st, "aserradero", Vector3(60, 0, 0))
	assert_eq(st.drop_pile("tablones", near), _pile_of(st, mill, "tablones"), "lleno: va a la del aserradero aunque quede más lejos")
	st.piles[_pile_of(st, store, "leña")].n = Storage.cap_of(s.get_site(store)) - 1
	assert_false(st.owner_full(store))
	assert_eq(st.drop_pile("tablones", near), mine, "con lugar, la más cerca")
	assert_false(st.owner_full(mill), "un taller no tiene tope")

## Los avisos de la referencia de la interfaz (5.35): lleno, y sin su gente.
func test_los_avisos_dicen_cual_y_que_hacer() -> void:
	assert_eq(Storage.full_text({"tipo": "almacen"}), "El almacén está lleno: hacé otro.")
	assert_eq(Storage.full_text({"tipo": "granero"}), "El granero está lleno: hacé otro.")
	assert_true(Storage.no_keepers_text({"tipo": "almacen"}).begins_with("El almacén no tiene almaceneros"))
	assert_true(Storage.no_keepers_text({"tipo": "granero"}).begins_with("El granero no tiene despenseros"))

## La nota de la ficha del taller sigue la misma regla que los almaceneros (5.36, el revisor): el cazador tiene
## carne y pieles; con la curtiduría al lado, las pieles se quedan y la nota lo dice, cosa por cosa.
func test_la_nota_del_taller_sigue_la_regla() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var granary := _with_piles(s, st, "granero", Vector3(14, 0, 30))
	var lodge := _with_piles(s, st, "cazador", Vector3(60, 0, 0))
	var pp := People.new()
	for job in [store, granary]:
		var p := pp.add(Person.new())
		p.born = Person.born_for(30.0, Clock.day)
		p.job = job
	var card := SiteCard.new()
	card.stocks = st
	card.sites = s
	card.people = pp
	assert_eq(card.store_pickup_note(s.get_site(lodge)), " — los despenseros llevan carne al granero; los almaceneros llevan pieles al almacén.")
	_built(s, "curtiduria", Vector3(66, 0, 10))
	assert_eq(card.store_pickup_note(s.get_site(lodge)), " — los despenseros llevan carne al granero; pieles quedan para el taller de al lado.")
	assert_eq(Storage.skip_why(s.get_site(store), st, s, _pile_of(st, lodge, "piel")), "insumo")
	assert_eq(Storage.skip_why(s.get_site(store), st, s, _pile_of(st, lodge, "carne")), "no la guarda")
	var mill := _with_piles(s, st, "aserradero", Vector3(-60, 0, 0))
	assert_eq(card.store_pickup_note(s.get_site(mill)), " — los almaceneros lo llevan al almacén.", "una sola cosa: la frase corta")
	card.free()

## El tope cuenta lo que ya traen los almaceneros (5.36, el revisor): el que cosecha no llena ese lugar; y el que
## ya llegó deja donde está parado aunque se haya llenado mientras caminaba (no aparece en otra pila lejos).
func test_el_tope_cuenta_lo_que_viene() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	st.coming_of = s.store_coming
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var mill := _with_piles(s, st, "aserradero", Vector3(60, 0, 0))
	var mine := _pile_of(st, store, "tablones")
	var near := Vector3(1, 0, 1)
	st.piles[_pile_of(st, store, "leña")].n = Storage.cap_of(s.get_site(store)) - 6
	assert_eq(st.drop_pile("tablones", near), mine, "quedan 6 lugares")
	s.expect_granary(store, "leña", 6, 77)
	assert_true(st.owner_full(store), "los 6 ya vienen en camino")
	assert_eq(st.drop_pile("tablones", near), _pile_of(st, mill, "tablones"), "el que cosecha va a la otra")
	assert_eq(st.drop_pile("tablones", near, false), mine, "el que ya llegó deja donde está")
	s.release(77)
	assert_false(st.owner_full(store))

## Lo que se pudre, primero (la auditoría del cazador, 6-dic): la carne de la cabaña antes que la galleta del
## campamento, aunque la galleta esté más cerca y más cargada; bajo techo ya no apura.
func test_el_granero_trae_primero_lo_que_se_pudre() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var g := _with_piles(s, st, "granero", Vector3(0, 0, 0))
	var lodge := _with_piles(s, st, "cazador", Vector3(60, 0, 0))
	st.piles[_pile_of(st, lodge, "carne")].n = 20
	var camp := st.add_pile("galleta", Transform3D(Basis(), Vector3(15, 0, 0)), Vector3(15, 0, 0))
	st.piles[camp].n = 200
	assert_eq(String(Storage.next_haul(s.get_site(g), st, s).tipo), "carne", "la carne se pudre en 3 días; la galleta dura 240")
	assert_gt(Storage.urgency(st.piles[_pile_of(st, lodge, "carne")]), Storage.urgency({"tipo": "bayas"}), "la carne antes que las bayas")
	assert_eq(Storage.urgency({"tipo": "carne", "techo": true}), 0.0, "bajo techo ya no apura")
	assert_eq(Storage.urgency({"tipo": "leña"}), 0.0, "lo que no se pudre, no")
	st.piles[_pile_of(st, lodge, "carne")].n = Storage.PERISH_MIN - 1
	assert_eq(String(Storage.next_haul(s.get_site(g), st, s).tipo), "galleta", "con muy poca, no vale apurarse")

## No van a buscar a más de HAUL_MAX_M (la auditoría del 7-dic: la despensera iba al pescado de la costa a 130 m,
## tardaba cinco horas y terminaba con el hambre en 0). La espera y la ficha del taller lo dicen.
func test_no_van_a_buscar_lejos() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var yard := _with_piles(s, st, "lenera", Vector3(170, 0, 0))
	st.piles[_pile_of(st, yard, "leña")].n = 40
	assert_true(Storage.next_haul(s.get_site(store), st, s).is_empty(), "la leña a 170 m, no")
	assert_eq(Storage.skip_why(s.get_site(store), st, s, _pile_of(st, yard, "leña")), "lejos")
	assert_string_contains(Storage.wait_why(s.get_site(store), st, s), "hacé otro almacén")
	var yard2 := _with_piles(s, st, "lenera", Vector3(0, 0, 110))   # la leña a 110 m, sí: para eso está el almacén
	st.piles[_pile_of(st, yard2, "leña")].n = 20
	assert_eq(int(Storage.next_haul(s.get_site(store), st, s).get("origen", -1)), _pile_of(st, yard2, "leña"))
	st.piles[_pile_of(st, yard2, "leña")].n = 0
	var pp := People.new()
	var p := pp.add(Person.new())
	p.job = store
	var card := SiteCard.new()
	card.stocks = st
	card.sites = s
	card.people = pp
	assert_string_contains(card.store_pickup_note(s.get_site(yard)), "queda lejos del almacén")
	card.free()

## Lo que se pudre al aire se lleva aunque el granero esté al lado (bajo techo dura el doble), y lo del campamento
## no se aleja de donde come la gente (la auditoría del 7-dic: la carne quedaba en la cabaña porque el granero
## estaba a 8 m, y el granero nuevo de la recolectora se llenó con 196 galletas traídas del campamento).
func test_lo_que_se_pudre_aunque_este_al_lado_y_el_campamento_no_se_aleja() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var g := _with_piles(s, st, "granero", Vector3(0, 0, 0))
	var lodge := _with_piles(s, st, "cazador", Vector3(6, 0, 0))
	st.piles[_pile_of(st, lodge, "carne")].n = 20
	var meat := _pile_of(st, lodge, "carne")
	assert_lt(Vector2(st.piles[meat].uso.x - st.piles[_pile_of(st, g, "carne")].uso.x, st.piles[meat].uso.z - st.piles[_pile_of(st, g, "carne")].uso.z).length(), Storage.MIN_M, "está al lado")
	assert_eq(Storage.skip_why(s.get_site(g), st, s, meat), "", "pero se pudre: se lleva")
	# Lo del campamento: el granero a 40 m del campamento y sin casas cerca, no lo trae (lo alejaría de donde se come)
	st.piles[meat].n = 0
	var camp := st.add_pile("galleta", Transform3D(Basis(), Vector3(-40, 0, 0)), Vector3(-40, 0, 0))
	st.piles[camp].n = 100
	assert_false(Storage.serves_people(s.get_site(g), st, s))
	assert_true(Storage.next_haul(s.get_site(g), st, s).is_empty(), "lo del campamento a 40 m: no se aleja")
	var hut := s.place("choza", Vector3(10, 0, 12))   # con una casa al lado, sí (la mudanza: la aldea nueva)
	s.get_site(hut).estado = "lista"
	assert_true(Storage.serves_people(s.get_site(g), st, s))
	assert_eq(String(Storage.next_haul(s.get_site(g), st, s).get("tipo", "")), "galleta")
	# Y solo hasta las tres cuartas partes: el resto queda para lo que se produce
	st.piles[_pile_of(st, g, "queso")].n = int(Storage.cap_of(s.get_site(g)) * Storage.CAMP_FILL)
	assert_true(Storage.next_haul(s.get_site(g), st, s).is_empty(), "lleno de lo del campamento hasta CAMP_FILL")
