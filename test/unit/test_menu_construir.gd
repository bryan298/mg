extends GutTest
## El menú de construir por categorías (8-dic, pedido del usuario; docs/referencias/menu_construir/menu_construir_1.jpg):
## cada edificio en una sola pestaña, ninguno afuera, cada uno con su nota y su medallón.

func _options() -> Array:
	return BuildTool.OPTIONS.map(func(o): return String(o[0]))

func test_cada_edificio_en_una_sola_pestana() -> void:
	var seen := {}
	for c in BuildMenu.CATEGORIES:
		for tipo in c[2]:
			assert_false(seen.has(tipo), "%s en dos pestañas" % tipo)
			seen[tipo] = true
			assert_true(Sites.BUILDINGS.has(tipo), "%s no es un edificio" % tipo)
	for tipo in _options(): assert_true(seen.has(tipo), "%s no está en ninguna pestaña" % tipo)
	for tipo in seen: assert_true(_options().has(tipo), "%s está en una pestaña pero no se construye" % tipo)
	assert_eq(BuildMenu.CATEGORIES.size(), 7, "las siete de la referencia")

func test_la_pestana_de_cada_uno() -> void:
	assert_eq(BuildMenu.category_of("choza"), "vivienda")
	assert_eq(BuildMenu.category_of("pescador"), "comida")
	assert_eq(BuildMenu.category_of("lenera"), "materiales")
	assert_eq(BuildMenu.category_of("empalizada"), "defensa")
	assert_eq(BuildMenu.category_of("no_existe"), "")
	assert_eq(BuildMenu.category_name("almacenes"), "Almacenes y transporte")
	for c in BuildMenu.CATEGORIES: assert_lte((c[2] as Array).size(), 12, "%s: entra en tres filas de cuatro" % c[0])

func test_cada_uno_dice_lo_que_hace() -> void:
	for tipo in _options(): assert_ne(BuildMenu.blurb(tipo), "", "%s sin nota" % tipo)
	assert_string_contains(BuildMenu.blurb("molino"), "harina", "la de un taller sale de su receta")
	assert_string_contains(BuildMenu.blurb("panaderia"), "leña", "con su combustible")

func test_los_medallones() -> void:
	for c in BuildMenu.CATEGORIES: assert_true(ResourceLoader.exists(Toolbar.BUILDING_ICONS % ("cat_" + String(c[0]))), "falta el medallón de %s" % c[0])
	assert_true(ResourceLoader.exists(Toolbar.ICONS % "demolish"), "el de demoler")

## El candado y el aviso (8-dic, el revisor: no tenían prueba).
func test_el_candado_y_el_aviso() -> void:
	var s := Sites.new()
	s.unlock_all = true   # esta prueba es de las vetas y los materiales (el ayuntamiento: test_ayuntamiento)
	s.deposits.add("hierro", Vector3(10, 0, 10), 40)
	assert_eq(BuildMenu.locked_why("mina_hierro", s), "", "con hierro en una veta, se puede")
	s.deposits.list[0].queda = 0
	assert_string_contains(BuildMenu.locked_why("mina_hierro", s), "se agotaron")
	var none := Sites.new()
	none.unlock_all = true
	assert_string_contains(BuildMenu.locked_why("mina_hierro", none), "No hay vetas", "una isla sin vetas no dice que se agotaron")
	assert_eq(BuildMenu.locked_why("choza", s), "", "lo demás nunca tiene candado")
	assert_eq(BuildMenu.locked_why("mina_hierro", null), "", "sin datos, sin candado")
	var st := Stocks.new()
	st.setup([])
	assert_string_contains(BuildMenu.waits_for("arqueria", s, st), "tablones", "pide tablones y nadie los hace")
	var pile := st.add_pile("tablones", Transform3D(), Vector3.ZERO)
	st.deposit_at(pile, "tablones", 1)
	assert_string_contains(BuildMenu.waits_for("arqueria", s, st), "no alcanzan", "hay uno y pide dos")
	st.deposit_at(pile, "tablones", 5)
	assert_eq(BuildMenu.waits_for("arqueria", s, st), "", "alcanza lo que hay")
	st.piles[pile].n = 0
	s.place("aserradero", Vector3(50, 0, 50))
	assert_eq(BuildMenu.waits_for("arqueria", s, st), "", "con un aserradero (aunque sea obra), ya alguien los va a hacer")
	assert_eq(BuildMenu.waits_for("choza", s, st), "", "la choza pide troncos: nadie avisa")

## El ayuntamiento manda primero (8-dic): sin él, la mina tiene el candado del nivel, no el de las vetas.
func test_el_candado_del_ayuntamiento() -> void:
	var s := Sites.new()
	assert_string_contains(BuildMenu.locked_why("mina_hierro", s), "nivel 4")
	assert_eq(BuildMenu.locked_why("choza", s), "", "la choza, siempre")
	var th := s.place("ayuntamiento", Vector3.ZERO)
	assert_string_contains(BuildMenu.locked_why("cazador", s), "casa comunal", "en obra todavía no cuenta")
	s.get_site(th).estado = "lista"
	assert_eq(BuildMenu.locked_why("cazador", s), "", "terminada la casa comunal, el cazador")
	assert_string_contains(BuildMenu.locked_why("ayuntamiento", s), "Ya hay un ayuntamiento")
