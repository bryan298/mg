extends GutTest
## Las fichas de los edificios (10-dic, la auditoría que pidió el usuario con las capturas de las 33 fichas): la barra
## de la meta mueve sus marcas al cambiar "parar en", la pila dice su tope cuando para al llenarse, y qué para con la
## pila llena (el tope por puesto del 9-dic, como Manor Lords).

func test_la_marca_de_parar_en_se_mueve() -> void:
	var at40 := 40.0 / SiteCard.limit_span(0.0, 40)
	var at45 := 45.0 / SiteCard.limit_span(0.0, 45)
	assert_gt(at45, at40, "con + la marca de «parar en» se corre a la derecha (antes quedaba siempre en el mismo lugar)")
	assert_eq(SiteCard.limit_span(0.0, 40), SiteCard.LIMIT_SCALE, "la escala no se mueve con cada clic")
	assert_almost_eq(SiteCard.limit_span(0.0, 200), 250.0, 0.001, "con un tope alto, crece para que entre")
	assert_gte(SiteCard.limit_span(590.0, 60), 590.0, "y con más guardado que la escala, también: se ve todo lo que hay")
	var low10 := 10.0 / SiteCard.limit_span(0.0, 40)
	var low20 := 20.0 / SiteCard.limit_span(0.0, 40)
	assert_gt(low20, low10, "lo mismo con «volver bajo»")

func test_la_pila_dice_su_tope() -> void:
	assert_eq(SiteCard.pile_words("pescado_fresco", 3, true), "3 de %d pescados frescos" % Crafts.FULL)
	assert_eq(SiteCard.pile_words("pescado_fresco", 3, false), Stocks.count_words("pescado_fresco", 3), "lo que no para al llenarse, como siempre")

func test_que_para_con_la_pila_llena() -> void:
	assert_eq(Decider.capped_outputs({"tipo": "pescador"}), ["pescado_fresco"], "los oficios con tope: su primera pila")
	assert_eq(Decider.capped_outputs({"tipo": "recolectora"}), ["bayas"])
	assert_eq(Decider.capped_outputs({"tipo": "carbonera"}), ["carbon"], "la carbonera no abre el montículo con su pila llena")
	assert_eq(Decider.capped_outputs({"tipo": "secadero"}), ["pescado_seco"])
	assert_true("huevos" in Decider.capped_outputs({"tipo": "gallinero"}), "lo que dan los animales")
	assert_true("harina" in Decider.capped_outputs({"tipo": "molino"}), "lo que hace un taller")
	assert_eq(Decider.capped_outputs({"tipo": "granja"}), [], "la cosecha no espera")
	assert_eq(Decider.capped_outputs({"tipo": "lenera"}), [], "la leñera tiene su meta de leña")
	# Y el aviso de la pila llena sale de lo mismo
	var st := Stocks.new()
	st.setup([])
	var s := Sites.new()
	var id := s.place("carbonera", Vector3.ZERO)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	assert_true(Decider.full_output(st, s.get_site(id)).is_empty())
	for i in st.piles.size(): if int(st.piles[i].get("obra", -1)) == id: st.piles[i].n = Crafts.FULL
	assert_eq(String(Decider.full_output(st, s.get_site(id)).get("tipo", "")), "carbon", "la carbonera llena avisa, como los demás")

## El historial de avisos limpia los emojis con UIStyle.plain: el "+" de los botones se queda (la partida jugada del
## 10-dic: "Sumá gente con el +." se leía "Sumá gente con el").
func test_plain_deja_el_mas_y_el_menos() -> void:
	assert_eq(UIStyle.plain("Sumá gente con el +."), "Sumá gente con el +.")
	assert_eq(UIStyle.plain("bajalo con el − y subilo con +"), "bajalo con el − y subilo con +")
	assert_eq(UIStyle.plain("😠 Hostil: arma su flota"), "Hostil: arma su flota", "los emojis se siguen yendo")

## La ayuda de construir: el aviso va en su renglón, no al final de los controles (la partida jugada del 10-dic: "…clic
## derecho sale · LEJOS: a 71 m de donde vive la ge").
func test_la_ayuda_de_construir_pone_el_aviso_abajo() -> void:
	var lejos := BuildTool.far_text("pescador", Vector3(150, 0, 0), [Vector3.ZERO])
	var t := BuildTool.hint_text("Choza del pescador (pide 4 troncos) · clic pone la obra", ["NO: mucha pendiente", "", lejos])
	var lines := t.split("\n")
	assert_eq(lines.size(), 2, t)
	assert_eq(lines[0], "Choza del pescador (pide 4 troncos) · clic pone la obra")
	assert_true(lines[1].begins_with("NO: mucha pendiente · LEJOS: a 150 m"), lines[1])
	assert_eq(BuildTool.hint_text("Choza (pide 6 troncos)", ["", ""]), "Choza (pide 6 troncos)", "sin avisos, un renglón")
