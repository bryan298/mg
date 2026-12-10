extends GutTest
## La tanda de almacenes (10-dic, decisiones del usuario; como Manor Lords y Farthest Frontier):
##   1. elegir qué guarda cada granero, almacén o depósito (casillas por producto, se guarda en la partida);
##   2. el depósito con su gente, que vacía las pilas del leñador y la cantera (el patio de Farthest Frontier);
##   3. el granero y el almacén grandes, por mejora (tope 200 → 400);
##   4. que todo tenga dónde guardarse (huevos, leche, grano, harina, hierbas y gavilla al granero; sal, lino,
##      arcilla, mineral, arco y flechas al almacén), con su pila dentro de la planta;
##   5. hasta dónde va a buscar (el círculo de HAUL_MAX_M y, en el granero, el de PERISH_HAUL_M).

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

## Un edificio terminado con sus pilas, como lo arma main al terminarse (con su tope).
func _with_piles(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := _built(s, tipo, at)
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3], Storage.cap_of(s.get_site(id)))
	return id

func _pile_of(st: Stocks, id: int, kind: String) -> int:
	for i in st.piles.size():
		if int(st.piles[i].get("obra", -1)) == id and st.piles[i].tipo == kind: return i
	return -1

func _empty_stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([])
	return st

func _adult(pp: People, job: int = -1) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.job = job
	return p

# ── 1. Elegir qué guarda ────────────────────────────────────────────────────────────────────────────────

## Por defecto guarda toda su lista; apagado, no se trae más, y lo que ya estaba se queda.
func test_lo_apagado_no_se_trae_y_lo_que_estaba_se_queda() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var yard := _with_piles(s, st, "lenera", Vector3(60, 0, 0))
	st.piles[_pile_of(st, yard, "leña")].n = 40
	st.piles[_pile_of(st, store, "leña")].n = 12
	var ss := s.get_site(store)
	for k in Storage.kinds_of(ss): assert_true(Storage.accepts(ss, String(k)), "%s: de entrada guarda toda su lista" % k)
	assert_eq(String(Storage.next_haul(ss, st, s).get("tipo", "")), "leña", "prendida, la trae")
	assert_true(s.set_store_kind(store, "leña", false))
	ss = s.get_site(store)
	assert_false(Storage.accepts(ss, "leña"))
	assert_true(Storage.next_haul(ss, st, s).is_empty(), "apagada, no la trae más")
	assert_eq(Storage.skip_why(ss, st, s, _pile_of(st, yard, "leña")), "apagado")
	assert_eq(int(st.piles[_pile_of(st, store, "leña")].n), 12, "lo que ya estaba se queda: no se vacía a la fuerza")
	assert_eq(st.pile_of("leña", Vector3(0, 0, 0)), _pile_of(st, store, "leña"), "y se sigue sacando de ahí (la más cerca)")
	for k in Storage.kinds_of(ss): s.set_store_kind(store, String(k), false)
	assert_string_contains(Storage.wait_why(s.get_site(store), st, s), "todo apagado", "con todo apagado, la ficha lo dice")
	for k in Storage.kinds_of(ss): s.set_store_kind(store, String(k), true)
	assert_true(s.set_store_kind(store, "leña", false))
	assert_true(s.set_store_kind(store, "leña", true))
	assert_eq(String(Storage.next_haul(s.get_site(store), st, s).get("tipo", "")), "leña", "prendida de nuevo, la vuelve a traer")
	assert_false(s.set_store_kind(store, "pan", false), "lo que no está en su lista no se apaga")
	assert_false(s.set_store_kind(yard, "leña", false), "un taller no tiene casillas")

## El que cosecha o produce tampoco deja lo apagado ahí si hay otra pila de ese tipo (nada se pierde si no hay otra).
func test_el_que_deja_no_usa_la_pila_apagada() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "deposito", Vector3(0, 0, 0))
	st.drop_refuse = func(owner: int, kind: String) -> bool:   # como main
		var o := s.get_site(owner)
		return Storage.is_store(o) and not Storage.accepts(o, kind)
	assert_eq(st.drop_pile("madera", Vector3(1, 0, 0)), _pile_of(st, store, "madera"))
	s.set_store_kind(store, "madera", false)
	assert_eq(st.drop_pile("madera", Vector3(1, 0, 0)), _pile_of(st, store, "madera"), "si no hay otra pila de troncos, entra igual")
	var lodge := _with_piles(s, st, "lenador", Vector3(50, 0, 0))
	assert_eq(st.drop_pile("madera", Vector3(1, 0, 0)), _pile_of(st, lodge, "madera"), "con otra, va a la otra aunque quede más lejos")
	assert_eq(st.drop_pile("piedra", Vector3(1, 0, 0)), _pile_of(st, store, "piedra"), "lo prendido, como siempre")

## Se guarda en la partida: lo apagado sigue apagado al cargar; lo que no es de su lista se descarta.
func test_lo_apagado_se_guarda_en_la_partida() -> void:
	var s := Sites.new()
	var g := _built(s, "granero", Vector3(0, 0, 0))
	var d := _built(s, "deposito", Vector3(30, 0, 0))
	s.set_store_kind(g, "galleta", false)
	s.set_store_kind(g, "huevos", false)
	s.set_store_kind(d, "piedra", false)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(s.save_state()))
	(saved.obras[0] as Dictionary)["no_guarda"].append("leña")   # una partida tocada a mano: no es del granero
	var s2 := Sites.new()
	s2.load_state(saved)
	assert_eq(Storage.off_kinds(s2.get_site(g)), ["galleta", "huevos"])
	assert_eq(Storage.off_kinds(s2.get_site(d)), ["piedra"])
	assert_false(s2.get_site(g).get("no_guarda", []).has("leña"), "lo que no guarda no se carga")
	var s3 := Sites.new()   # una partida de antes: todo prendido
	var old: Dictionary = JSON.parse_string(JSON.stringify(s.save_state()))
	for o in old.obras: (o as Dictionary).erase("no_guarda")
	s3.load_state(old)
	assert_true(Storage.off_kinds(s3.get_site(g)).is_empty())

## La ficha: el casillero dice qué hace el clic; la sonda lo prende y lo apaga con toggle_store_kind.
func test_la_ficha_prende_y_apaga() -> void:
	assert_string_contains(SiteCard.store_cell_tip("leña", true), "Clic para no traerlo más")
	assert_string_contains(SiteCard.store_cell_tip("leña", false), "apagado")
	var st := _empty_stocks()
	var s := Sites.new()
	var store := _with_piles(s, st, "almacen", Vector3(0, 0, 0))
	var card := SiteCard.new()
	card.stocks = st
	card.sites = s
	card.selected = store
	card.toggle_store_kind("tejas")
	assert_false(Storage.accepts(s.get_site(store), "tejas"))
	card.toggle_store_kind("tejas")
	assert_true(Storage.accepts(s.get_site(store), "tejas"))
	card.free()

# ── 2. El depósito con su gente ─────────────────────────────────────────────────────────────────────────

## Sus acopiadores traen los troncos del leñador y la piedra de la cantera; el depósito sigue sin tope.
func test_el_deposito_vacia_las_pilas_del_lenador_y_la_cantera() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var dep := _with_piles(s, st, "deposito", Vector3(0, 0, 0))
	var lodge := _with_piles(s, st, "lenador", Vector3(60, 0, 0))
	var quarry := _with_piles(s, st, "cantera", Vector3(-40, 0, 0))
	var ds := s.get_site(dep)
	assert_eq(int(Sites.BUILDINGS.deposito.puestos), 2)
	assert_eq(Storage.cap_of(ds), 0, "sin tope, como siempre")
	assert_eq(Storage.room(ds, st, s), Storage.NO_CAP_ROOM)
	st.piles[_pile_of(st, lodge, "madera")].n = 24
	var h := Storage.next_haul(ds, st, s)
	assert_eq(String(h.get("tipo", "")), "madera")
	assert_eq(int(h.origen), _pile_of(st, lodge, "madera"))
	assert_eq(int(h.destino), _pile_of(st, dep, "madera"))
	st.piles[_pile_of(st, lodge, "madera")].n = 0
	st.piles[_pile_of(st, quarry, "piedra")].n = 10
	assert_eq(String(Storage.next_haul(ds, st, s).get("tipo", "")), "piedra")
	assert_eq(Storage.wait_why(ds, st, s), "")
	assert_true(Storage.no_keepers_text(ds).begins_with("El depósito no tiene acopiadores"))
	assert_eq(SiteCard.store_note("deposito", 0, 0, ""), "Sin acopiadores: nadie trae nada. Sumá gente con el +.")
	st.piles[_pile_of(st, quarry, "piedra")].n = 0
	assert_eq(Storage.wait_why(ds, st, s), "no hay troncos ni piedra que traer de los puestos")
	assert_string_contains(SiteCard.store_role_text("deposito"), "troncos del leñador")

## Los troncos que una leñera de al lado parte se quedan (la regla del insumo de Storage).
func test_el_deposito_deja_los_troncos_de_la_lenera() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var dep := _with_piles(s, st, "deposito", Vector3(0, 0, 0))
	var lodge := _with_piles(s, st, "lenador", Vector3(60, 0, 0))
	st.piles[_pile_of(st, lodge, "madera")].n = 24
	_built(s, "lenera", Vector3(70, 0, 8))
	assert_eq(Storage.skip_why(s.get_site(dep), st, s, _pile_of(st, lodge, "madera")), "insumo")

## El automático le da gente al final: con pocos adultos, no le saca peones al leñador ni a los KEEP_FREE.
func test_el_automatico_le_da_gente_al_deposito_al_final() -> void:
	var s := Sites.new()
	var dep := _built(s, "deposito", Vector3(0, 0, 0))
	var lodge := _built(s, "lenador", Vector3(40, 0, 0))
	var places := Jobs.workplaces(s)
	assert_eq(int(places[places.size() - 1].id), dep, "el depósito, el último aunque se hizo primero")
	var want := Jobs.cupos(places, 4, 0)
	assert_eq(int(want[lodge]), 2, "el leñador primero")
	assert_eq(int(want[dep]), 0, "al depósito no le queda nadie: quedan los KEEP_FREE")
	want = Jobs.cupos(places, 6, 0)
	assert_eq(int(want[dep]), 2, "con adultos de sobra, sí")
	assert_eq(BuildTool.far_text("deposito", Vector3(500, 0, 0), [Vector3.ZERO]), "", "no avisa lejos: su gente es lo último")

## Sin troncos ni piedra que traer, la gente del depósito ayuda como peón (como el boyero); la del almacén y el
## granero espera en su puesto.
func test_el_deposito_sin_nada_que_traer_ayuda_como_peon() -> void:
	assert_true(Decider.store_idle_helps({"tipo": "deposito"}, false))
	assert_false(Decider.store_idle_helps({"tipo": "deposito"}, true), "con algo que traer, lo trae")
	assert_false(Decider.store_idle_helps({"tipo": "almacen"}, false))
	assert_false(Decider.store_idle_helps({"tipo": "granero"}, false))

# ── 3. El granero y el almacén grandes ─────────────────────────────────────────────────────────────────

func test_la_mejora_sube_el_tope_a_400() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var g := _with_piles(s, st, "granero", Vector3(0, 0, 0))
	var gs := s.get_site(g)
	assert_eq(Storage.cap_of(gs), 200)
	assert_false(Storage.can_grow(s.get_site(_built(s, "deposito", Vector3(40, 0, 0)))), "el depósito no se mejora")
	assert_true(s.start_store_upgrade(g))
	assert_false(s.start_store_upgrade(g), "una sola vez")
	assert_eq(Sites.asks_of(s.get_site(g)), {"tablones": 6, "piedra": 4}, "PROPUESTO: 6 tablones y 4 piedras")
	assert_eq(Sites.work_need(s.get_site(g)), Storage.UPGRADE_SECONDS)
	assert_eq(Storage.cap_of(s.get_site(g)), 200, "mientras se hace, el de antes")
	# Se le lleva el material y se levanta, como la casa
	var m: Dictionary = s.get_site(g).mejora
	m.llego = {"tablones": 6, "piedra": 4}
	var up := [-1, -1]
	s.upgraded.connect(func(id: int, lvl: int): up[0] = id; up[1] = lvl)
	s.work(g, Storage.UPGRADE_SECONDS + 1.0, 1)
	assert_eq(up, [g, 2])
	assert_true(Storage.is_big(s.get_site(g)))
	assert_eq(Storage.cap_of(s.get_site(g)), Storage.BIG_CAP)
	st.set_owner_cap(g, Storage.cap_of(s.get_site(g)))   # como main al oír `upgraded`
	assert_eq(int(st.piles[_pile_of(st, g, "pan")].tope), 400, "el tope de sus pilas también (owner_full)")
	var a := _built(s, "almacen", Vector3(80, 0, 0))
	s.start_store_upgrade(a)
	assert_eq(Sites.asks_of(s.get_site(a)), {"tablones": 8, "piedra": 4})
	# Se guarda: grande y a medio mejorar
	var s2 := Sites.new()
	s2.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_eq(Storage.cap_of(s2.get_site(g)), 400, "grande al cargar")
	assert_eq(int(s2.get_site(g).llego.get("tablones", 0)), 6, "el material de la mejora sigue adentro al cargar (la conservación)")
	assert_eq(int(s2.get_site(g).llego.get("piedra", 0)), 4)
	assert_true(s2.get_site(a).has("mejora"), "la mejora en curso, también")
	assert_false(SiteCard.store_grow_text(s2.get_site(g)).puede, "ya grande: no se mejora más")
	assert_true(SiteCard.store_grow_text(s2.get_site(a)).puede)

# ── 4. Todo tiene dónde guardarse ───────────────────────────────────────────────────────────────────────

func test_todo_tiene_donde_guardarse() -> void:
	for k in ["huevos", "leche", "grano", "harina", "hierbas", "gavilla"]: assert_true(k in Sites.BUILDINGS.granero.almacena, "%s: al granero" % k)
	for k in ["sal", "lino", "arcilla", "mineral", "arco", "flechas"]: assert_true(k in Sites.BUILDINGS.almacen.almacena, "%s: al almacén" % k)
	for tipo in ["granero", "almacen", "deposito"]:
		var info: Dictionary = Sites.BUILDINGS[tipo]
		assert_eq(info.pilas.size(), info.almacena.size(), "%s: una pila por cosa" % tipo)
		for i in info.almacena.size(): assert_eq(String(info.pilas[i][0]), String(info.almacena[i]), "%s: en el mismo orden (el índice es el id)" % tipo)

## Las pilas nuevas, dentro de la planta de antes y sin encimarse entre ellas ni con las carretillas.
func test_las_pilas_nuevas_no_se_enciman() -> void:
	var limit := {"granero": 3.83, "almacen": 4.08}   # la pila más lejana de antes de la tanda
	for tipo in ["granero", "almacen"]:
		var pp: Array = Sites.BUILDINGS[tipo].pilas
		for i in pp.size():
			var a: Vector3 = pp[i][1]
			assert_true(a.length() <= limit[tipo], "%s %s: dentro de la planta (%.2f m)" % [tipo, pp[i][0], a.length()])
			for j in range(i + 1, pp.size()):
				assert_true(a.distance_to(pp[j][1]) >= 0.79, "%s: %s y %s no se enciman" % [tipo, pp[i][0], pp[j][0]])
			for sl in Barrows.SLOTS[tipo]: assert_true(a.distance_to(sl) >= 0.9, "%s %s: lejos de las carretillas" % [tipo, pp[i][0]])
			var stand: Vector3 = Barrows.stand_point({"tipo": tipo, "pos": Vector3.ZERO, "yaw": 0.0})
			assert_true(a.distance_to(stand) >= 1.0, "%s %s: no tapa donde se para el de la carretilla" % [tipo, pp[i][0]])

## La regla del insumo vale para lo nuevo: la gavilla junto a la granja, las hierbas de la curandera, los arcos del
## cazador y la arcilla junto al horno de tejas se quedan; la arcilla de un barrero lejos de todo se trae.
func test_lo_nuevo_respeta_el_insumo_de_al_lado() -> void:
	var st := _empty_stocks()
	var s := Sites.new()
	var g := _with_piles(s, st, "granero", Vector3(0, 0, 0))
	var a := _with_piles(s, st, "almacen", Vector3(0, 0, 30))
	var farm := _with_piles(s, st, "granja", Vector3(60, 0, 0))
	var healer := _with_piles(s, st, "curandera", Vector3(-60, 0, 0))
	var lodge := _with_piles(s, st, "cazador", Vector3(0, 0, -60))
	var clay := _with_piles(s, st, "barrero", Vector3(60, 0, 60))
	for k in [[farm, "gavilla"], [healer, "hierbas"]]:
		st.piles[_pile_of(st, k[0], k[1])].n = 20
		assert_eq(Storage.skip_why(s.get_site(g), st, s, _pile_of(st, k[0], k[1])), "insumo", "%s: es de su edificio" % k[1])
	for k in ["arco", "flechas"]:
		st.piles[_pile_of(st, lodge, k)].n = 5
		assert_eq(Storage.skip_why(s.get_site(a), st, s, _pile_of(st, lodge, k)), "insumo", "%s del cazador: son para cazar" % k)
	st.piles[_pile_of(st, clay, "arcilla")].n = 20
	assert_eq(Storage.skip_why(s.get_site(a), st, s, _pile_of(st, clay, "arcilla")), "", "la arcilla de un barrero solo se trae")
	_built(s, "horno_tejas", Vector3(70, 0, 66))
	assert_eq(Storage.skip_why(s.get_site(a), st, s, _pile_of(st, clay, "arcilla")), "insumo", "con el horno de tejas al lado, se queda")
	st.piles[_pile_of(st, farm, "grano")].n = 20
	assert_eq(Storage.skip_why(s.get_site(g), st, s, _pile_of(st, farm, "grano")), "", "el grano de la granja, al granero")
	assert_true("grano" in Storage.inputs_of({"tipo": "gallinero"}), "las gallinas comen grano")
	assert_true("hierbas" in Storage.inputs_of({"tipo": "curandera"}))
	assert_true("madera" in Storage.inputs_of({"tipo": "lenera"}), "la leñera parte troncos")
	_built(s, "molino", Vector3(66, 0, 10))
	assert_eq(Storage.skip_why(s.get_site(g), st, s, _pile_of(st, farm, "grano")), "insumo", "con el molino al lado, se queda")

# ── 5. Hasta dónde va a buscar ─────────────────────────────────────────────────────────────────────────

func test_los_circulos_de_hasta_donde_busca() -> void:
	assert_eq(Storage.reach_of("almacen"), [Storage.HAUL_MAX_M])
	assert_eq(Storage.reach_of("deposito"), [Storage.HAUL_MAX_M])
	assert_eq(Storage.reach_of("granero"), [Storage.HAUL_MAX_M, Storage.PERISH_HAUL_M], "el granero, también lo que se pudre")
	assert_eq(Storage.reach_of("lenador"), [], "lo que no guarda, ninguno")
