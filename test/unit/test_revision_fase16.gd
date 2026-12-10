extends GutTest
## Los arreglos de la fase 16 de Gemini (10-dic, las fuentes de comida). H16-01 está en test_arco_devuelto.gd, H16-02
## en test_invierno_enfermo.gd y H16-06 (la reserva de grano) en test_reserva_comida.gd.

func _pile(st: Stocks, kind: String, n: int, owner: int = -1, at := Vector3(10, 0, 0)) -> int:
	var i := st.add_pile(kind, Transform3D(Basis(), at), at, owner)
	st.piles[i].n = n
	return i

func _stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([])
	return st

## H16-03: el puesto "verduras y pan" lleva pan (dura 8 días: antes pedía 10).
func test_el_puesto_lleva_pan() -> void:
	var st := _stocks()
	_pile(st, "pan", 20)
	assert_gt(int(Market.supply(st).verduras), 0, "el pan cuenta para el rubro")
	assert_true("pan" in Market.food_choices({"tipo": "puesto", "rubro": "verduras", "pos": Vector3.ZERO}, st), "y el mercader lo lleva")
	var fresh := _stocks()
	_pile(fresh, "pescado_fresco", 20)
	assert_eq(Market.food_choices({"tipo": "puesto", "rubro": "pescado", "pos": Vector3.ZERO}, fresh), [], "lo que se pudre en días sigue sin ir")

## H16-05: lo ya puesto se recoge aunque no quede ningún animal.
func test_sin_animales_se_recoge_lo_puesto() -> void:
	var g := {"tipo": "gallinero", "animales": 0, "producto": 12.0}
	assert_eq(Livestock.task(g, 0, 0, 0), "recoger")
	assert_eq(Livestock.task({"tipo": "gallinero", "animales": 0, "producto": 0.0}, 2, 0, 5), "", "sin animales ni nada puesto: nada")

## H16-07 (a): el corral sano no marca "sin insumo" mientras junta la leche; sí, sin sal o sin comida en invierno.
func test_el_cartel_del_corral_dice_lo_que_falta() -> void:
	var c := {"tipo": "corral_cabras", "pos": Vector3.ZERO, "comedero": 0.0}
	var st := _stocks()
	_pile(st, "leche", 3)
	_pile(st, "sal", 5)
	assert_false(SiteStatus.pen_missing(c, st, 0), "con 3 jarros de 4 y sal: está juntando, no le falta nada")
	var nosalt := _stocks()
	_pile(nosalt, "leche", 3)
	assert_true(SiteStatus.pen_missing(c, nosalt, 0), "sin sal para el queso: sí le falta")
	assert_true(SiteStatus.pen_missing(c, st, 3), "en invierno, sin gavillas y el comedero vacío: le falta la comida")
	_pile(st, "gavilla", 6)
	assert_false(SiteStatus.pen_missing(c, st, 3))

## H16-07 (b): el gallinero y el corral con la leche elegida también se llenan (el cartel y el aviso de puesto lleno).
func test_el_gallinero_se_llena() -> void:
	var st := _stocks()
	_pile(st, "huevos", Crafts.FULL, 7)
	assert_eq(String(Decider.full_output(st, {"id": 7, "tipo": "gallinero"}).get("tipo", "")), "huevos")
	var milk := _stocks()
	_pile(milk, "leche", Crafts.FULL, 8)
	assert_eq(String(Decider.full_output(milk, {"id": 8, "tipo": "corral_cabras", "receta": "leche"}).get("tipo", "")), "leche")

## H16-08: la ficha del pescador no cuenta los lugares agotados.
func test_la_zona_no_cuenta_lo_agotado() -> void:
	var h := Harvest.new()
	h.nodes = [{"tipo": "pesca", "pos": Vector3(3, 0, 0), "n": 3}]
	h.fish[0] = [0.0, 100.0]   # se pescó de más a la hora 100
	assert_eq(h.left_in(Vector3.ZERO, 10.0, "pesca", 4), 1, "sin la hora (como antes): parece lleno")
	assert_eq(h.left_in(Vector3.ZERO, 10.0, "pesca", 4, 101.0), 0, "con la hora: agotado")
	assert_eq(h.ids_in(Vector3.ZERO, 10.0, "pesca", 4, 101.0), [])
	var src := FileAccess.get_file_as_string("res://src/ui/site_card.gd")
	assert_true(src.contains("Clock.day, now_h)"), "la ficha le pasa la hora")

## H16-09: la segunda ración de una sentada no borra la comida más vieja del recuerdo de la variedad.
func test_la_segunda_racion_no_borra_la_mas_vieja() -> void:
	var p := Person.new()
	p.meals = ["queso", "pescado", "bayas", "habas", "carne", "nabo"]
	Needs.eat(p, "nabo", false)
	assert_eq(p.meals, ["queso", "pescado", "bayas", "habas", "carne", "nabo"], "las seis, intactas")
	Needs.eat(p, "pan")
	assert_eq(p.meals, ["pescado", "bayas", "habas", "carne", "nabo", "pan"], "una comida nueva sí se recuerda")

## H16-10: el aviso de las hierbas mojadas no promete un granero (las de la curandera no las mueve nadie).
func test_las_hierbas_mojadas_no_prometen_granero() -> void:
	assert_eq(Stocks.wet_shelter("hierbas"), "", "las de la curandera no las mueve nadie: no se promete el granero")
	assert_eq(Stocks.wet_shelter("harina"), "granero", "lo demás, como siempre")
	assert_false(Stocks.wet_words("hierbas", 2, Stocks.wet_shelter("hierbas")).contains("granero"))
