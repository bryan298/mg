extends GutTest
## Demoler una obra terminada (8-dic, pedido del usuario; docs/ALDEANOS.md 5.52; referencia
## docs/referencias/demoler/demoler_1.jpg): qué se puede demoler, qué vuelve y qué se pierde, que los peones la
## desarman como un trabajo de obra más, que el mercado se va con sus puestos y que todo se guarda.

func _v(x: float, z: float) -> Vector3:
	return Vector3(x, 0.0, z)

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	var x := s.get_site(id)
	x.llego = Sites.pide_of(x).duplicate()
	x.trabajo = Sites.work_of(x)
	x.estado = "lista"
	return id

func _empty_stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([])
	return st

func test_que_se_puede_demoler() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	assert_eq(Sites.demolish_why_not(s.get_site(hut)), "", "una casa terminada, sí")
	var half := s.place("choza", _v(20, 0))
	assert_eq(Sites.demolish_why_not(s.get_site(half)), "todavía es una obra: se cancela")
	assert_eq(Sites.demolish_why_not({}), "ya no está")
	var cem := s.place_cemetery(_v(40, 0), 0.0, 3, 2)
	s.get_site(cem).estado = "lista"
	assert_eq(Sites.demolish_why_not(s.get_site(cem)), "", "un cementerio vacío, sí")
	s.get_site(cem).tumbas[0] = 5
	assert_eq(Sites.demolish_why_not(s.get_site(cem)), "tiene tumbas", "con muertos enterrados no")
	var pit := _built(s, "fosa", _v(60, 0))
	s.get_site(pit)["cuerpos"] = 2
	assert_eq(Sites.demolish_why_not(s.get_site(pit)), "tiene cuerpos adentro")
	var mk := s.place_market([_v(100, 0), _v(126, 0), _v(126, 12), _v(100, 12)])
	s.get_site(mk).estado = "lista"
	var stalls := s.open_market(mk, ["verduras", "lena"])
	assert_gt(stalls.size(), 0)
	assert_eq(Sites.demolish_why_not(s.get_site(int(stalls[0]))), "es un puesto del mercado: se demuele el mercado entero")

## Lo que costó vuelve entero (como Manor Lords); lo guardado que todavía existe, también; lo gastado se pierde.
func test_lo_que_deja() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	var h := s.get_site(hut)
	h["despensa"] = {"pan": 3, "nabo": 2}
	h["lena"] = 2.6
	h["carbon"] = 1.4
	var y := Sites.demolish_yield(h)
	for k in Sites.pide_of(h): assert_eq(int(y.back.get(k, 0)), int(Sites.pide_of(h)[k]), "%s: vuelve todo lo que costó" % k)
	assert_eq(int(y.back.pan), 3)
	assert_eq(int(y.back.nabo), 2)
	assert_eq(int(y.back["leña"]), 2 + int(Sites.pide_of(h).get("leña", 0)), "los atados enteros de leña")
	assert_eq(int(y.back.carbon), 1)
	assert_almost_eq(float(y.resto["leña"]), 0.6, 0.001, "lo que no llega a un atado se cuenta quemado")
	assert_almost_eq(float(y.resto.carbon), 0.4, 0.001)
	assert_true(y.lost.is_empty(), "una casa no pierde nada")
	var salt := _built(s, "saladero", _v(20, 0))
	s.get_site(salt)["sal"] = 3.2
	assert_eq(int(Sites.demolish_yield(s.get_site(salt)).lost.sal), 3, "la sal guardada ya se contó gastada: se pierde")
	var kiln := _built(s, "carbonera", _v(40, 0))
	s.get_site(kiln)["carga"] = 5
	assert_eq(int(Sites.demolish_yield(s.get_site(kiln)).back.get("leña", 0)), 5 + int(Sites.pide_of(s.get_site(kiln)).get("leña", 0)), "la leña apilada en la carbonera vuelve")
	var hens := _built(s, "gallinero", _v(60, 0))
	assert_eq(int(Sites.demolish_yield(s.get_site(hens)).lost.animales), Livestock.count(s.get_site(hens)), "las gallinas se pierden con el gallinero")
	var half := Sites.demolish_yield(h, 0.5)
	var wood := int(Sites.pide_of(h).get("madera", 0))
	assert_eq(int(half.back.get("madera", 0)) + int(half.lost.get("madera", 0)), wood, "con media devolución, lo demás se pierde")

## Marcarla: solo terminada, sin una mejora a medias; desmarcarla la deja como estaba.
func test_marcar_y_desmarcar() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	s.get_site(hut)["prioridad"] = 1
	assert_true(s.mark_demolish(hut))
	assert_true(Sites.demolishing(s.get_site(hut)))
	assert_eq(int(s.get_site(hut).prioridad), 0, "no hereda la prioridad de cuando se construyó")
	assert_false(s.mark_demolish(hut), "una vez")
	assert_true(s.mark_demolish(hut, false))
	assert_false(Sites.demolishing(s.get_site(hut)))
	var half := s.place("choza", _v(20, 0))
	assert_false(s.mark_demolish(half), "una obra a medias se cancela, no se demuele")
	var other := _built(s, "choza", _v(40, 0))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_true(s.start_upgrade(other))
	assert_false(s.mark_demolish(other), "con la mejora a medias, primero se cancela la mejora")

## Los peones la desarman como una obra más: next_build la elige, el trabajo se suma y avisa una sola vez.
func test_la_desarman_los_peones() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	assert_eq(s.next_build(_v(0, 0)), -1, "terminada, no es trabajo de nadie")
	s.mark_demolish(hut)
	assert_eq(s.next_build(_v(0, 0)), hut, "marcada, es trabajo de obra")
	assert_eq(s.next_build(_v(0, 0), 0.0, true), -1, "el que solo levanta casas no la desarma")
	assert_true(s.reserve_build(hut, 7))
	watch_signals(s)
	var need := Sites.demolish_work(s.get_site(hut))
	assert_almost_eq(need, Sites.work_of(s.get_site(hut)) * Sites.DEMOLISH_SHARE, 0.01)
	assert_false(s.work(hut, need * 0.5, 7), "no es una obra terminada")
	assert_signal_not_emitted(s, "demolish_ready")
	assert_true(s.reserve_build(hut, 7))
	s.work(hut, need, 7)
	assert_signal_emit_count(s, "demolish_ready", 1)
	assert_eq(s.next_build(_v(0, 0)), -1, "desarmada del todo, nadie más va")
	s.work(hut, 5.0, 8)
	assert_signal_emit_count(s, "demolish_ready", 1, "avisa una sola vez")
	assert_false(s.get_site(hut).is_empty(), "sigue en la lista hasta que la saca quien orquesta")

## Sacarla de la lista: devuelve lo que deja (con la mejora a medias), suelta lo anotado por obra y avisa.
func test_demoler_la_saca() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	s.start_upgrade(hut)
	s.get_site(hut).mejora.llego["piedra"] = 4
	s.expect_food(hut, 3, 11)
	watch_signals(s)
	var r := s.demolish(hut)
	assert_eq(r.ids, [hut])
	assert_true(s.get_site(hut).is_empty())
	assert_eq(int(r.back.get("piedra", 0)), int(Sites.pide_of({"tipo": "choza"}).get("piedra", 0)) + 4, "con la piedra que le habían llevado a la mejora")
	assert_eq(s.food_coming(hut), 0, "la comida que venía en camino ya no se espera")
	assert_signal_emitted(s, "demolished")
	assert_signal_emitted_with_parameters(s, "removed", [hut])
	assert_eq(s.demolish(hut), {}, "una sola vez")

## El mercado se demuele entero, con sus puestos y lo que tenían.
func test_el_mercado_con_sus_puestos() -> void:
	var s := Sites.new()
	var mk := s.place_market([_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)])
	var m := s.get_site(mk)
	m.llego = Sites.pide_of(m).duplicate()
	m.estado = "lista"
	var stalls := s.open_market(mk, ["verduras", "lena"])
	s.get_site(int(stalls[0]))["despensa"] = {"pan": 4}
	var r := s.demolish(mk)
	assert_eq(r.ids.size(), 1 + stalls.size())
	assert_eq(s.stalls_of_market(mk), [])
	assert_eq(int(r.back.get("pan", 0)), 4, "lo del mostrador vuelve")

## Se guarda a medio desarmar; una desarmada del todo también (Main la termina al cargar).
func test_se_guarda() -> void:
	var s := Sites.new()
	var hut := _built(s, "choza", _v(0, 0))
	var other := _built(s, "choza", _v(20, 0))
	s.mark_demolish(hut)
	s.get_site(hut).demoler = 12.5
	var d := s.save_state()
	var s2 := Sites.new()
	s2.load_state(JSON.parse_string(JSON.stringify(d)))
	assert_true(Sites.demolishing(s2.get_site(hut)))
	assert_almost_eq(float(s2.get_site(hut).demoler), 12.5, 0.01)
	assert_false(Sites.demolishing(s2.get_site(other)))
	s.demolish(other)
	var s3 := Sites.new()
	s3.load_state(JSON.parse_string(JSON.stringify(s.save_state())))
	assert_true(s3.get_site(other).is_empty(), "la demolida no vuelve")

## Lo que tiene dónde ir: si un tipo no tiene otra pila abierta fuera de las suyas, no se demuele (se perdería).
func test_donde_va_lo_que_deja() -> void:
	var st := _empty_stocks()
	var own := st.add_pile("leña", Transform3D(Basis(), _v(0, 0)), _v(0, 1), 5)
	st.deposit_at(own, "leña", 8)
	assert_eq(Demolition.own_piles(st, [5]), [own])
	assert_eq(Demolition.piles_hold(st, [own]), {"leña": 8})
	assert_eq(Demolition.no_place(st, ["leña"], [own]), ["leña"], "solo estaba la suya")
	var other := st.add_pile("leña", Transform3D(Basis(), _v(30, 0)), _v(30, 1))
	assert_eq(Demolition.no_place(st, ["leña"], [own]), [], "con otra, sí")
	st.piles[other]["cerrada"] = true
	assert_eq(Demolition.no_place(st, ["leña"], [own]), ["leña"], "una cerrada no cuenta")

## Una pila de una obra demolida queda cerrada: al guardar y cargar no vuelve ni pisa a otra.
func test_la_pila_cerrada_se_guarda_bien() -> void:
	var st := _empty_stocks()
	var gone := st.add_pile("leña", Transform3D(Basis(), _v(0, 0)), _v(0, 1), 5)
	var keep := st.add_pile("leña", Transform3D(Basis(), _v(30, 0)), _v(30, 1), 9)
	st.deposit_at(keep, "leña", 6)
	st.piles[gone]["cerrada"] = true
	var d := st.save_state()
	var st2 := _empty_stocks()
	st2.add_pile("leña", Transform3D(Basis(), _v(30, 0)), _v(30, 1), 9)   # al cargar, solo la obra que sigue en pie arma sus pilas
	st2.load_state(JSON.parse_string(JSON.stringify(d)))
	assert_eq(int(st2.piles[0].n), 6, "la de la obra que sigue")

## Lo cargado en el horno se nombra por su receta (el revisor del 8-dic: decía "leña" también del carbón).
func test_lo_del_horno() -> void:
	var s := Sites.new()
	var oven := _built(s, "horno_metales", _v(0, 0))
	s.get_site(oven)["combustible"] = 3
	var lost: Dictionary = Sites.demolish_yield(s.get_site(oven)).lost
	assert_eq(lost.size(), 1)
	assert_string_contains(Demolition.goods_words(lost), "del horno")
	assert_false(Demolition.goods_words(lost).contains("leña"), "el horno de metales quema carbón")

## El cementerio que se desarma no recibe más muertos (el revisor: quedaba trabado con una tumba nueva); la choza que se
## desarma no se mejora; el tramo que se desarma no recibe un portón.
func test_lo_que_se_desarma_no_recibe_nada() -> void:
	var s := Sites.new()
	var cem := s.place_cemetery(_v(0, 0), 0.0, 3, 2)
	s.get_site(cem).estado = "lista"
	var b := Burials.new()
	assert_eq(int(b.destination({"pos": _v(5, 5)}, s).get("obra", -1)), cem)
	s.mark_demolish(cem)
	assert_true(b.destination({"pos": _v(5, 5)}, s).is_empty(), "marcado para demoler, ya no")
	var hut := _built(s, "choza", _v(30, 0))
	s.mark_demolish(hut)
	s.unlock_all = true   # sin ayuntamiento, la casa no crece (8-dic, TownHall): esta prueba es de la mejora
	assert_false(s.start_upgrade(hut), "la que se desarma no se mejora")

func test_las_palabras() -> void:
	assert_eq(Demolition.goods_words({}), "")
	assert_string_contains(Demolition.goods_words({"madera": 6, "piedra": 2}), " y ")
	var lines := Demolition.confirm_lines({"madera": 6}, {"sal": 3}, 2, 1)
	assert_eq(lines.size(), 4)
	assert_string_contains(lines[0], "Vuelve a las pilas")
	assert_string_contains(lines[1], "Se pierde")
	assert_string_contains(lines[2], "Viven 2")
	assert_string_contains(lines[3], "Trabaja 1")
	assert_string_contains(Demolition.done_text("la choza", {"madera": 6}, {}), "Se terminó de demoler la choza")
