extends GutTest
## El ganado (Livestock): se compra en el muelle, llega en barco, se cría y produce.

const CAP := {"perro": 1, "gato": 2, "gallina": 6, "cerdo": 1, "cabra": 1, "oveja": 2, "vaca": 1, "buey": 0, "caballo": 0}

func test_los_gratis_salen_del_lugar_y_los_demas_de_lo_comprado() -> void:
	var vis := Livestock.shown({"gallina": 3, "vaca": 2}, CAP)
	assert_eq(vis.perro, 1, "el perro no se compra")
	assert_eq(vis.gato, 2)
	assert_eq(vis.gallina, 3, "las tres del naufragio")
	assert_eq(vis.vaca, 1, "sin pasar del lugar")
	assert_eq(vis.oveja, 0, "sin comprar no hay")

func test_para_comprar_hace_falta_muelle_lugar_y_oro() -> void:
	assert_ne(Livestock.why_not("vaca", {}, {}, CAP, 100, false), "", "sin muelle no llegan")
	assert_ne(Livestock.why_not("buey", {}, {}, CAP, 100, true), "", "sin leñador no hay lugar para el buey")
	assert_ne(Livestock.why_not("vaca", {}, {}, CAP, 5, true), "", "falta oro")
	assert_eq(Livestock.why_not("vaca", {}, {}, CAP, 100, true), "")
	assert_ne(Livestock.why_not("perro", {}, {}, CAP, 100, true), "", "el perro no se vende")

func test_lo_que_viene_en_camino_ocupa_lugar() -> void:
	assert_eq(Livestock.free_room("oveja", {"oveja": 1}, {"oveja": 1}, CAP), 0)
	assert_ne(Livestock.why_not("oveja", {"oveja": 1}, {"oveja": 1}, CAP, 100, true), "")

func test_el_barco_llega_a_los_tres_dias() -> void:
	var orders := [{"species": "vaca", "count": 1, "day": 10}, {"species": "oveja", "count": 2, "day": 12}]
	assert_eq(Livestock.arrivals(orders, 9), {})
	assert_eq(Livestock.arrivals(orders, 10), {"vaca": 1})
	assert_eq(Livestock.pending(orders, 10), {"oveja": 2})

func test_en_primavera_se_crian_si_hay_dos_y_lugar() -> void:
	var b := Livestock.births({"oveja": 2, "vaca": 1, "gallina": 3}, CAP, 0, 14)
	assert_false(b.has("oveja"), "dos ovejas ya llenan la granja")
	assert_false(b.has("vaca"), "una sola vaca no cría")
	b = Livestock.births({"gallina": 3}, CAP, 0, 15)
	assert_eq(b.get("gallina", 0), 1, "las gallinas cada cinco días")
	b = Livestock.births({"oveja": 2}, {"oveja": 4}, 0, 14)
	assert_eq(b.get("oveja", 0), 1)
	assert_eq(Livestock.births({"oveja": 2}, {"oveja": 4}, 2, 14), {}, "en otoño no")

func test_plurales() -> void:
	assert_eq(Livestock.count_text("vaca", 1), "1 vaca")
	assert_eq(Livestock.count_text("oveja", 2), "2 ovejas")
	assert_eq(Livestock.count_text("buey", 2), "2 bueyes")

func test_el_buey_ayuda_al_leñador() -> void:
	assert_almost_eq(Livestock.ox_factor("lumberjack", 1), 1.2, 0.001)
	assert_eq(Livestock.ox_factor("lumberjack", 0), 1.0, "sin buey, nada")
	assert_eq(Livestock.ox_factor("farmer", 2), 1.0, "solo leñadores y aserradores")

func test_producen_huevos_leche_vellon_y_carne() -> void:
	var p := Livestock.produce({"gallina": 4, "vaca": 1, "cabra": 1, "oveja": 2, "cerdo": 1}, 0, 20)
	assert_eq(p.egg, 2)
	assert_eq(p.milk, 3, "dos de la vaca y una de la cabra")
	assert_eq(p.hide, 2, "vellón cada cuatro días")
	assert_eq(p.raw_meat, 2, "carne cada cinco días")
	var inv := Livestock.produce({"gallina": 4, "oveja": 2}, 3, 20)
	assert_eq(inv.egg, 1, "en invierno ponen la mitad")
	assert_false(inv.has("hide"), "en invierno no se esquila")
