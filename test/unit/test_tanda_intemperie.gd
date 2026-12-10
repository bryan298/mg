extends GutTest
## Lo que se arruina a la intemperie (10-dic, decisión del usuario; los "exposed goods" de Manor Lords): lo que no es
## comida y no aguanta el agua, en una pila sin techo, se va perdiendo con lluvia, mojado o nieve (Stocks.expose,
## PeopleBalance.EXPOSED). En seco, bajo techo o lo que dura afuera, nada.

## Una pila de `kind` con `n`, de la obra 7: al aire, o bajo techo (como las del almacén y el granero).
func _pile(kind: String, n: int, roof: bool = false) -> Stocks:
	var st := Stocks.new()
	st.setup([])
	var i := st.add_pile(kind, Transform3D(), Vector3.ZERO, 7, roof)
	st.deposit_at(i, kind, n)
	return st

## Afuera con lluvia plena: en 10 días mojados se pierde la mitad, más o menos, de a uno entero, y nada se pierde de
## la cuenta (lo que queda + lo arruinado = lo que había).
func test_afuera_con_lluvia_se_arruina() -> void:
	var st := _pile("tablones", 40)
	for h in 24 * 10: st.expose(1.0, 1.0)
	var left := int(st.piles[0].n)
	assert_between(left, 18, 22, "la mitad en 10 días mojados: %d" % left)
	assert_eq(left + int(st.spoiled_items.get("tablones", 0)), 40, "lo que queda + lo arruinado = lo que había")
	assert_false(st.spoiled.has("tablones"), "la cuenta de la comida no se toca")
	assert_almost_eq(PeopleBalance.exposed_per_day("tablones", 40, 1.0), 40.0 * log(2.0) / PeopleBalance.EXPOSED_HALF_DAYS, 0.0001)
	assert_almost_eq(PeopleBalance.exposed_per_day("tablones", 40, 0.5), 0.5 * PeopleBalance.exposed_per_day("tablones", 40, 1.0), 0.0001, "con menos agua, en proporción")

## Nevando también (la nieve no moja: lo que llega es lo mayor entre lluvia, mojado y nevada, que arma people_sim).
func test_la_nevada_tambien() -> void:
	var snowing := PeopleBalance.exposed_wet({"rain": 0.0, "snowfall": 1.0}, 0.0)
	assert_eq(snowing, 1.0, "nevando llega el agua aunque la lluvia y lo mojado estén en 0")
	assert_eq(PeopleBalance.exposed_wet({"rain": 0.0, "snowfall": 0.0}, 0.4), 0.4, "lo mojado, después de llover")
	assert_eq(PeopleBalance.exposed_wet({"rain": 0.7, "snowfall": 0.0}, 0.2), 0.7, "lo que llueve")
	assert_eq(PeopleBalance.exposed_wet({}, 0.0), 0.0, "seco (o sin clima): nada")
	var st := _pile("piel", 20)
	st.expose(24.0 * 5.0, snowing)   # cinco días nevando
	assert_lt(int(st.piles[0].n), 20, "nevando se arruina")

## En seco no pasa nada, aunque pase un año entero; y lo que tenía a medias no junta.
func test_sin_lluvia_no() -> void:
	var st := _pile("tablones", 40)
	for h in 24 * 28: st.expose(1.0, 0.0)
	assert_eq(int(st.piles[0].n), 40, "seco: nada")
	assert_true(st.spoiled_items.is_empty())
	assert_eq(st.expose_rate(0, 0.0), 0.0)

## Bajo techo (el almacén, el granero, el puesto de paños) no se arruina, aunque llueva todo el año.
func test_bajo_techo_no() -> void:
	var st := _pile("tablones", 40, true)
	for h in 24 * 28: st.expose(1.0, 1.0)
	assert_eq(int(st.piles[0].n), 40, "bajo techo: nada")
	assert_eq(st.expose_rate(0, 1.0), 0.0, "el panel tampoco dice que se arruina")
	var out := _pile("tablones", 40)
	assert_gt(out.expose_rate(0, 1.0), 0.0, "al aire, sí")

## Lo que dura a la intemperie (madera, piedra, leña, arcilla, mineral, tejas, lingote) no se arruina.
func test_lo_que_dura_no() -> void:
	for k in ["madera", "piedra", "leña", "arcilla", "mineral", "tejas", "lingote"]:
		assert_false(PeopleBalance.is_exposed(k), "%s dura afuera" % k)
		assert_eq(PeopleBalance.exposed_per_day(k, 30, 1.0), 0.0, "%s: la cuenta da 0" % k)
		var st := _pile(k, 30)
		assert_eq(st.expose_rate(0, 1.0), 0.0, "%s: el panel no dice que se arruina" % k)
		for h in 24 * 28: st.expose(1.0, 1.0)
		assert_eq(int(st.piles[0].n), 30, "%s: nada" % k)

## La lista: todo existe en el catálogo, no es comida y no tiene `vida` (si la tuviera, se pudriría también bajo techo
## y en seco, y la gente del almacén lo apuraría como comida: Storage.urgency). La gavilla sigue con lo suyo.
func test_la_lista() -> void:
	for k in PeopleBalance.EXPOSED:
		assert_true(PeopleBalance.ITEMS.has(k), "%s está en ITEMS" % k)
		assert_false(PeopleBalance.FOODS.has(k), "%s no es comida" % k)
		assert_false(PeopleBalance.ITEMS[k].has("vida"), "%s no tiene vida" % k)
		assert_eq(Storage.urgency({"tipo": k}), 0.0, "%s no se apura como comida" % k)
	assert_false(PeopleBalance.is_exposed("gavilla"), "la gavilla se pudre por su vida, no por esto")
	assert_false(PeopleBalance.is_exposed("galleta"))

## Lo de antes no cambia: rot() con lluvia no toca los tablones, y expose() no toca la comida ni las gavillas.
func test_lo_de_antes_no_cambia() -> void:
	var st := _pile("tablones", 40)
	for h in 24 * 10: st.rot(1.0, 25.0, 1.0)
	assert_eq(int(st.piles[0].n), 40, "rot no arruina los tablones")
	var food := _pile("pescado_fresco", 24)
	for h in 48: food.expose(1.0, 1.0)
	assert_eq(int(food.piles[0].n), 24, "expose no pudre la comida")
	var sheaves := _pile("gavilla", 20)
	for h in 48: sheaves.expose(1.0, 1.0)
	assert_eq(int(sheaves.piles[0].n), 20, "ni las gavillas")

## Lo que alguien ya reservó (lo lleva a un taller o al almacén) no se arruina en el camino.
func test_lo_reservado_no() -> void:
	var st := _pile("tela", 2)
	assert_true(st.reserve(0, 1, 2))
	for h in 24 * 28: st.expose(1.0, 1.0)
	assert_eq(int(st.piles[0].n), 2, "las reservadas siguen")

## El aviso: una vez por pila y por día, con la cuenta; el almacén solo se promete si lo guarda.
func test_el_aviso() -> void:
	var st := Stocks.new()
	st.setup([])
	var a := st.add_pile("tablones", Transform3D(), Vector3.ZERO, 7)
	var b := st.add_pile("tablones", Transform3D(), Vector3(30, 0, 0), 8)
	var c := st.add_pile("harina", Transform3D(), Vector3(60, 0, 0), 9)
	st.deposit_at(a, "tablones", 40)
	st.deposit_at(b, "tablones", 40)
	st.deposit_at(c, "harina", 40)
	for h in 24 * 2: st.expose(1.0, 1.0)
	var news := st.take_wet_news()
	assert_eq(news.size(), 3, "una entrada por pila")
	var lost := 0
	for e in news: lost += int(e[1])
	var spoiled := 0
	for k in st.spoiled_items: spoiled += int(st.spoiled_items[k])
	assert_eq(lost, spoiled, "la cuenta del aviso es la de lo arruinado")
	assert_true(st.take_wet_news().is_empty(), "se vacía al preguntar")
	assert_eq(Stocks.wet_words("tablones", 3, "almacén"), "Se mojaron 3 tablones a la intemperie: un almacén los guarda.")
	assert_eq(Stocks.wet_words("tablones", 1, "almacén"), "Se mojó un tablón a la intemperie: un almacén lo guarda.")
	assert_eq(Stocks.wet_words("piel", 2, "almacén"), "Se mojaron 2 pieles a la intemperie: un almacén las guarda.")
	assert_eq(Stocks.wet_words("harina", 2), "Se mojaron 2 sacos de harina a la intemperie.", "sin techo que lo guarde, no se promete")
	assert_eq(Stocks.wet_words("tablones", 0, "almacén"), "")

## Se guarda: lo que una pila tenía a medio arruinar, lo arruinado y lo que el aviso de la noche todavía no dijo.
func test_se_guarda() -> void:
	var st := _pile("tablones", 40)
	for h in 30: st.expose(1.0, 1.0)
	assert_gt(int(st.piles[0].get("mojadas", 0)), 0, "ya se arruinó alguno")
	var back := _pile("tablones", 0)
	back.load_state(JSON.parse_string(JSON.stringify(st.save_state())))
	assert_eq(int(back.piles[0].n), int(st.piles[0].n))
	assert_eq(back.spoiled_items, st.spoiled_items)
	assert_almost_eq(float(back.piles[0].podre), float(st.piles[0].podre), 0.001)
	assert_eq(back.take_wet_news(), st.take_wet_news(), "el aviso de la noche las cuenta igual")
	var old := _pile("tablones", 0)
	old.load_state({"pilas": [{"tipo": "tablones", "n": 5, "obra": 7}]})   # una partida de antes: sin "mojadas"
	assert_true(old.take_wet_news().is_empty())

## El libro de cuentas lo cuenta como podrido.
func test_el_libro_lo_cuenta() -> void:
	var st := _pile("tablones", 40)
	for h in 24 * 5: st.expose(1.0, 1.0)
	var lost := int(st.spoiled_items.get("tablones", 0))
	assert_gt(lost, 0)
	assert_eq(int(Ledger.counters(st, null).podrido.get("tablones", 0)), lost)

## En el bucle (PeopleSim.step, con el clima de verdad): con lluvia y nevando, la pila de afuera baja y la de techo no;
## en seco, ninguna. Vigila el cableado de people_sim (lo que llega a Stocks.expose).
func test_en_el_bucle() -> void:
	for kind in ["lluvia", "nevada", "despejado"]:
		var st := Stocks.new()
		st.setup([])
		var out := st.add_pile("tablones", Transform3D(), Vector3(10, 0, 0), 7)
		var roof := st.add_pile("tablones", Transform3D(), Vector3(-10, 0, 0), 8, true)
		st.deposit_at(out, "tablones", 200)
		st.deposit_at(roof, "tablones", 200)
		var ws := WeatherState.new(1234)
		ws.force(kind)
		ws.day = Clock.day
		ws.hour = Clock.hour
		ws.settle()
		if kind == "nevada": assert_eq(ws.rain, 0.0, "nevando la lluvia es 0 (y lo mojado la sigue)")
		var sim := PeopleSim.new()
		sim.setup(People.new(), null, RID(), Vector3.ZERO)
		sim.stocks = st
		sim.weather_state = ws
		add_child_autofree(sim)
		for f in 240: sim.step(1.0)   # 240 s de juego: 12 horas
		if kind == "despejado":
			assert_eq(int(st.piles[out].n), 200, "en seco, nada")
		else:
			assert_lt(int(st.piles[out].n), 200, "%s: afuera se arruina" % kind)
		assert_eq(int(st.piles[roof].n), 200, "%s: bajo techo, nada" % kind)
