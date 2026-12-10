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
	var sites := [{"tipo": "molino", "estado": "lista"}, {"tipo": "gallinero", "estado": "lista"},
		{"tipo": "corral_cabras", "estado": "lista", "comedero": 2.0}, {"tipo": "molino", "estado": "obra"}]
	var h := FoodReserve.held(sites)
	var hens := int(ceil(float(Livestock.initial_flock("gallinero")) * float(Livestock.info("gallinero").come_por_dia) * GameClock.DAYS_PER_SEASON))
	var goats := int(ceil(float(Livestock.initial_flock("corral_cabras")) * float(Livestock.info("corral_cabras").come_por_dia) * GameClock.DAYS_PER_SEASON)) - 2
	assert_eq(int(h.get("grano", 0)), FoodReserve.MILL_KEEP + hens, "el molino terminado y el invierno de las gallinas (el molino en obra, no)")
	assert_eq(int(h.get(String(Livestock.info("corral_cabras").come), 0)), goats, "el invierno de las cabras, menos lo que tienen en el comedero")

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

func test_las_gavillas_de_las_cabras_no_se_trillan() -> void:
	var st := _stocks({"gavilla": 12})
	assert_true(Decider.threshes(st), "sin corrales, se trilla todo")
	st.held_back = {"gavilla": 14}
	assert_false(Decider.threshes(st), "las 12 son de las cabras: no se trillan")
	st.held_back = {"gavilla": 4}
	assert_true(Decider.threshes(st), "las que pasan de la reserva, sí")

func test_el_mercader_respeta_la_reserva_a_medias() -> void:
	var st := _stocks({"grano": 30})
	st.held_back = {"grano": 20}
	assert_eq(int(Market.supply(st).verduras), 10, "cuenta solo lo que sobra de la reserva (30 − 20), no 30 − el piso")
	var ch := Market.food_choices({"tipo": "puesto", "rubro": "verduras", "pos": Vector3.ZERO}, st)
	assert_true(ch.is_empty() or ch == ["grano"])

func test_con_hambre_y_nada_mas_se_come_la_reserva() -> void:
	var st := _stocks({"grano": 10})
	st.held_back = {"grano": 10}
	assert_eq(Decider.nearest_food(st, Vector3.ZERO), "", "sin hambre fuerte, el grano es del molino")
	assert_eq(Decider.nearest_food(st, Vector3.ZERO, {}, true), "grano", "en el hambre se come (el revisor: si no, se morían al lado del grano)")

func test_los_dias_que_alcanza_no_cuentan_la_reserva() -> void:
	var st := _stocks({"grano": 20, "nabo": 10})
	assert_eq(st.edible_total(), 30)
	st.held_back = {"grano": 20}
	assert_eq(st.edible_total(), 10, "el grano del molino no alimenta a nadie: la emulación no lo cuenta como raciones a mano")
	assert_eq(st.total(), 30, "las pilas siguen teniendo todo (la cuenta de la comida no cambia)")
	st.held_back = {"grano": 50}
	assert_eq(st.edible_total(), 10, "la reserva no resta más de lo que hay")
