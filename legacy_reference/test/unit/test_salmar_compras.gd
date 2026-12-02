extends GutTest
## Comprar a las islas con oro (TradePricing).

func test_lo_que_la_isla_produce_bien_sale_mas_barato() -> void:
	var fuerte := TradePricing.unit_price("iron_ore", 1.4, 0.2, false)
	var flojo := TradePricing.unit_price("iron_ore", 0.8, 0.2, false)
	assert_lt(fuerte, flojo)

func test_las_aliadas_hacen_descuento_y_las_recelosas_cobran_de_mas() -> void:
	var neutral := TradePricing.unit_price("tools", 1.0, 0.1, false)
	assert_lt(TradePricing.unit_price("tools", 1.0, 0.8, true), neutral)
	assert_gt(TradePricing.unit_price("tools", 1.0, -0.2, false), neutral)

func test_con_una_hostil_no_se_comercia() -> void:
	assert_false(TradePricing.can_buy_from(-0.8, true))
	assert_false(TradePricing.can_buy_from(-0.5, false))
	assert_true(TradePricing.can_buy_from(0.0, false))

func test_ofertas_solo_de_lo_que_produce() -> void:
	var o := TradePricing.offers({"leather": 1.2, "tools": 1.3}, 0.2, false)
	assert_eq(o.size(), 2)
	for x in o:
		assert_eq(x.total, x.price * x.amount)
	assert_eq(TradePricing.lot_size("tools"), 10, "lo caro, de a poco")
	assert_eq(TradePricing.lot_size("wood"), 30)

func test_al_vender_cada_cosa_vale_lo_suyo() -> void:
	var tablas := TradePricing.sell_total("planks", 30, 1.0)
	var herramientas := TradePricing.sell_total("tools", 30, 1.0)
	assert_gt(herramientas, tablas * 3, "una herramienta vale mucho más que una tabla")
	assert_gt(TradePricing.sell_total("gold_ingot", 10, 1.0), TradePricing.sell_total("wood", 10, 1.0) * 10)

func test_vender_paga_menos_que_comprar() -> void:
	var compro := TradePricing.unit_price("tools", 1.0, 0.1, false) * 10
	var vendo := TradePricing.sell_total("tools", 10, 1.0)
	assert_lt(vendo, compro)

func test_la_demanda_de_comida_vale_para_cualquier_comida() -> void:
	assert_eq(TradePricing.demand_key("bread", {"food": 1.6}), "food")
	assert_eq(TradePricing.demand_key("bread", {"bread": 1.5}), "bread")
	assert_eq(TradePricing.demand_key("planks", {"food": 1.6}), "planks")

func test_la_carga_respeta_lo_que_hay_y_la_capacidad() -> void:
	var c := TradePricing.clamp_cargo({"tools": 40, "planks": 200, "gold_ingot": 5}, {"tools": 12, "planks": 300, "gold_ingot": 5}, 150)
	assert_eq(c.tools, 12, "no más de lo que hay")
	assert_eq(c.planks, 138, "no más que la capacidad")
	assert_false(c.has("gold_ingot"), "ya no entraba")
