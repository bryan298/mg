extends GutTest
## La reserva de la aldea (FoodReserve, 10-dic; H16-06 de la fase 16 de Gemini): el grano del molino y de las gallinas
## y las gavillas de las cabras no se comen, no van al mercado y no se trillan; el molino y los corrales sí las usan.

func _stocks(fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in fill:
		var c := Vector3(10.0 + k * 3.0, 0.0, 0.0)
		piles.append({"tipo": kind, "uso": c, "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size(): st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
	return st

func test_lo_que_guarda_cada_obra() -> void:
	var pens := [{"tipo": "gallinero", "estado": "lista"}, {"tipo": "corral_cabras", "estado": "lista", "comedero": 2.0}]
	var hens := int(ceil(float(Livestock.initial_flock("gallinero")) * float(Livestock.info("gallinero").come_por_dia) * GameClock.DAYS_PER_SEASON))
	var goats := int(ceil(float(Livestock.initial_flock("corral_cabras")) * float(Livestock.info("corral_cabras").come_por_dia) * GameClock.DAYS_PER_SEASON)) - 2
	assert_eq(String(Livestock.info("corral_cabras").come), "grano", "las cabras comen grano (decisión del usuario, 10-dic)")
	assert_eq(FoodReserve.feed(pens), {"grano": hens + goats}, "el invierno de las gallinas y de las cabras, menos su comedero")
	assert_eq(FoodReserve.held(pens), FoodReserve.feed(pens), "sin molino, no se come lo de los animales")
	var mill := {"tipo": "molino", "estado": "lista"}
	var bakery := {"tipo": "panaderia", "estado": "lista"}
	assert_eq(int(FoodReserve.held(pens + [mill, bakery]).grano), FoodReserve.ALL, "con molino y panadería terminados, todo el grano es del molino")
	assert_eq(int(FoodReserve.held(pens + [mill]).grano), hens + goats, "sin panadería no hay pan: el grano sigue siendo comida (el revisor)")
	assert_eq(int(FoodReserve.held(pens + [{"tipo": "molino", "estado": "obra"}, bakery]).grano), hens + goats, "con el molino en obra, todavía no")

func test_el_molino_no_muele_lo_de_los_animales() -> void:
	var st := _stocks({"grano": 38})
	st.feed_back = {"grano": 37}
	assert_eq(st.craft_spare("grano"), 1)
	var mill := {"id": 50, "tipo": "molino", "pos": Vector3(12, 0, 0)}
	var rc: Dictionary = Crafts.recipes("molino")[0]
	assert_true(String(Decider.craft_try(rc, mill, st).why).contains("de los animales"), "1 de sobra: no llega a una tanda (pide 2)")
	st.feed_back = {"grano": 30}
	assert_eq(String(Decider.craft_try(rc, mill, st).why), "", "con 8 de sobra, muele")

func test_sin_animales_no_se_guarda_para_ellos() -> void:
	assert_eq(FoodReserve.held([{"tipo": "gallinero", "estado": "lista", "animales": 0}]), {})

func test_la_gente_no_come_la_reserva() -> void:
	var st := _stocks({"grano": 10, "nabo": 5})
	assert_true("grano" in st.available())
	st.held_back = {"grano": 10}
	assert_false("grano" in st.available(), "todo el grano es del molino y las gallinas: no se come")
	assert_true("nabo" in st.available())
	st.held_back = {"grano": 7}
	assert_eq(int(st.free_by_kind().get("grano", 0)), 3, "lo que pasa de la reserva, sí")
	assert_eq(st.spare("grano"), 3)

func test_el_molino_y_el_gallinero_sacan_igual() -> void:
	var st := _stocks({"grano": 10})
	st.held_back = {"grano": 10}
	assert_eq(st.free_of(0), 10, "free_of (lo que miran el molino y el comedero) no cuenta la reserva")
	assert_eq(st.pile_of("grano", Vector3.ZERO), 0)

func test_el_mercader_no_lleva_la_reserva() -> void:
	var st := _stocks({"grano": 30})
	assert_gt(int(Market.supply(st).verduras), 0)
	st.held_back = {"grano": 30}
	assert_eq(int(Market.supply(st).verduras), 0, "el grano reservado no cuenta para los puestos")
	assert_eq(Market.food_choices({"tipo": "puesto", "rubro": "verduras", "pos": Vector3.ZERO}, st), [], "ni se lo lleva")

func test_el_mercader_respeta_la_reserva_a_medias() -> void:
	var st := _stocks({"grano": 30})
	st.held_back = {"grano": 20}
	assert_eq(int(Market.supply(st).verduras), 10, "cuenta solo lo que sobra de la reserva (30 − 20), no 30 − el piso")
	var ch := Market.food_choices({"tipo": "puesto", "rubro": "verduras", "pos": Vector3.ZERO}, st)
	assert_true(ch.is_empty() or ch == ["grano"])

func test_sin_otra_cosa_la_reserva_es_lo_ultimo_que_se_come() -> void:
	var st := _stocks({"grano": 10, "nabo": 4})
	st.held_back = {"grano": FoodReserve.ALL}
	assert_eq(Decider.nearest_food(st, Vector3.ZERO), "nabo", "con otra cosa, el grano es del molino")
	assert_eq(Decider.last_resort_food(st, Vector3.ZERO, {}, "nabo"), "nabo")
	st.piles[1].n = 0
	assert_eq(Decider.nearest_food(st, Vector3.ZERO), "")
	assert_eq(Decider.last_resort_food(st, Vector3.ZERO, {}, ""), "grano", "sin nada más, se come con cualquier hambre (el revisor: si no, oscilaban en 25 al lado del grano)")
