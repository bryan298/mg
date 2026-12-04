extends GutTest
## El paso 11c: la comida que se pudre (docs/ALDEANOS.md 5.6).

func _fish_pile(n: int) -> Stocks:
	var st := Stocks.new()
	st.setup([])
	var i := st.add_pile("pescado_fresco", Transform3D(), Vector3.ZERO, 7)
	st.deposit_at(i, "pescado_fresco", n)
	return st

## La curva: igual a 15 °C, el doble cada 10 °C más, casi nada helado, y la lluvia la apura.
func test_el_calor_y_el_frío() -> void:
	assert_almost_eq(PeopleBalance.rot_factor(15.0), 1.0, 0.001)
	assert_almost_eq(PeopleBalance.rot_factor(25.0), 2.0, 0.001, "con calor, el doble")
	assert_almost_eq(PeopleBalance.rot_factor(5.0), 0.5, 0.001, "con fresco, la mitad")
	assert_almost_eq(PeopleBalance.rot_factor(-4.0), PeopleBalance.ROT_FROZEN, 0.001, "helado casi no se pudre")
	var thaw := PeopleBalance.rot_factor(1.5)
	assert_true(thaw > PeopleBalance.ROT_FROZEN and thaw < PeopleBalance.rot_factor(PeopleBalance.ROT_THAW_C), "el deshielo, parejo")
	assert_almost_eq(PeopleBalance.rot_factor(40.0), PeopleBalance.ROT_MAX, 0.001, "con un tope")
	assert_almost_eq(PeopleBalance.rot_factor(15.0, 1.0), 1.0 + PeopleBalance.ROT_WET, 0.001, "mojado, más")

## Lo salado y la galleta duran meses; el pescado fresco, un par de días.
func test_cada_comida_dura_distinto() -> void:
	assert_true(PeopleBalance.rot_per_day("pescado_fresco", 24, 15.0) > 7.0, "la mitad de 24 pescados en dos días: ~8 el primero")
	assert_true(PeopleBalance.rot_per_day("galleta", 50, 15.0) < 0.2)
	assert_true(PeopleBalance.rot_per_day("pescado", 40, 15.0) < 0.2, "la sal lo conserva")
	assert_eq(PeopleBalance.rot_per_day("madera", 12, 30.0), 0.0, "lo que no es comida no se pudre")
	for k in PeopleBalance.FOODS:
		assert_true(float(PeopleBalance.FOODS[k].get("vida", 0.0)) > 0.0, "%s tiene su vida" % k)

## Una pila de pescado fresco: en dos días a 15 °C se pudre más o menos la mitad, y nada se
## pierde de la cuenta (lo que queda + lo podrido = lo que había).
func test_una_pila_se_pudre_de_a_una() -> void:
	var st := _fish_pile(24)
	for h in 48: st.rot(1.0, 15.0)
	var left: int = st.piles[0].n
	assert_between(left, 10, 14, "la mitad, más o menos: %d" % left)
	assert_eq(left + st.spoiled_total(), 24, "lo que queda + lo podrido = lo que había")
	assert_eq(int(st.spoiled.get("pescado_fresco", 0)), 24 - left)

## En invierno (helado) casi no se pudre; con calor y lluvia, mucho más rápido.
func test_helado_y_con_calor() -> void:
	var cold := _fish_pile(24)
	var hot := _fish_pile(24)
	for h in 48:
		cold.rot(1.0, -5.0)
		hot.rot(1.0, 26.0, 1.0)
	assert_true(int(cold.piles[0].n) >= 22, "helado: %d" % cold.piles[0].n)
	assert_true(int(hot.piles[0].n) <= 4, "con calor y lluvia: %d" % hot.piles[0].n)

## Lo que alguien ya reservó para comer no se pudre en el camino.
func test_lo_reservado_no_se_pudre() -> void:
	var st := _fish_pile(2)
	assert_true(st.reserve(0, 1))
	assert_true(st.reserve(0, 2))
	for h in 240: st.rot(1.0, 30.0, 1.0)
	assert_eq(int(st.piles[0].n), 2, "las dos reservadas siguen")
	assert_eq(st.take(0, 1), "pescado_fresco")

## El aviso del día y cómo se dice.
func test_el_aviso() -> void:
	assert_eq(Stocks.rot_words({}), "")
	assert_eq(Stocks.rot_words({"pescado_fresco": 1}), "Se pudrió un pescado.")
	assert_eq(Stocks.rot_words({"pescado_fresco": 5}), "Se pudrieron 5 pescados frescos.")
	assert_eq(Stocks.rot_words({"pescado_fresco": 5, "bayas": 2, "queso": 1}), "Se pudrieron 5 pescados frescos, 2 puñados de bayas y un queso.")
	var st := _fish_pile(24)
	for h in 24: st.rot(1.0, 20.0)
	var news := st.take_rot_news()
	assert_true(int(news.get("pescado_fresco", 0)) > 0)
	assert_true(st.take_rot_news().is_empty(), "se vacía al preguntar")
	assert_eq(SiteCard.rot_note(0.2), "")
	assert_eq(SiteCard.rot_note(1.0), " · se pudre uno por día")
	assert_eq(SiteCard.rot_note(6.4), " · se pudren unos 6 por día")

## Se guarda: lo podrido y lo que una pila ya tenía a medio pudrir.
func test_se_guarda() -> void:
	var st := _fish_pile(24)
	for h in 30: st.rot(1.0, 18.0)
	var saved := st.save_state()
	var back := _fish_pile(0)
	back.load_state(JSON.parse_string(JSON.stringify(saved)))
	assert_eq(int(back.piles[0].n), int(st.piles[0].n))
	assert_eq(back.spoiled, st.spoiled)
	assert_almost_eq(float(back.piles[0].podre), float(st.piles[0].podre), 0.001)
	assert_eq(back.take_rot_news(), st.take_rot_news(), "lo que se pudrió desde la mañana también: el aviso de la noche lo cuenta (el revisor)")
	assert_eq(Stocks.count_words("bayas", 4), "4 puñados de bayas", "una sola unidad para las bayas")

## Lo que se ve (CampView): el pescado fresco en verano se ve podrido y con la nube de moscas; la
## galleta, nada; helado, nada; de noche las moscas no vuelan; la pila vacía, tampoco.
func test_lo_que_se_ve() -> void:
	assert_eq(CampView.rot_look("pescado_fresco", 25.0, 0.0), 1.0, "el pescado fresco en verano, del todo")
	assert_true(CampView.rot_look("galleta", 25.0, 0.0) < CampView.FLIES_FEW, "la galleta no")
	assert_true(CampView.rot_look("pescado_fresco", -3.0, 0.0) < CampView.FLIES_FEW, "helado, no")
	assert_true(CampView.rot_look("bayas", 25.0, 1.0) > CampView.rot_look("bayas", 25.0, 0.0), "con lluvia, más")
	assert_eq(CampView.flies_for(1.0, 0.0, 10), 10, "la nube")
	assert_eq(CampView.flies_for(0.2, 0.0, 10), 4, "unas pocas")
	assert_eq(CampView.flies_for(0.05, 0.0, 10), 0)
	assert_eq(CampView.flies_for(1.0, 0.9, 10), 0, "de noche no vuelan")
	assert_eq(CampView.flies_for(1.0, 0.0, 0), 0, "la pila vacía, tampoco")
	for k in PeopleBalance.FOODS:
		assert_true(CampView.ROT_COLOR.has(k), "%s tiene su color de podrido" % k)
