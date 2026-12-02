extends GutTest
## Los del Segundo Barco: la economía de su aldea (SALMAR_GUERRA.md, fase 3).

func test_arranca_con_campamento_y_choza() -> void:
	var e := RivalLord.new_eco()
	assert_eq(RivalLord.total_built(e.built), 2)
	assert_eq(RivalLord.pop_cap(e.built), 9, "campamento 6 + choza 3")
	assert_eq(int(e.pop), 9)

func test_con_la_gente_al_tope_primero_techo() -> void:
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 1}, 9), "hut")
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 3}, 15), "house", "con tres chozas ya hace casas")

func test_sigue_el_orden_de_una_aldea_sensata() -> void:
	# Con lugar para la gente, lo que falta del orden: choza, leñador, campo...
	assert_eq(RivalLord.next_build({"camp": 1}, 0), "hut")
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 1}, 2), "lumberjack")
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 1, "lumberjack": 1}, 2), "farm")
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 5}, 2), "lumberjack", "las chozas de más no saltean el orden")

func test_tope_de_edificios() -> void:
	assert_eq(RivalLord.next_build({"camp": 1, "house": 23}, 0), "")

func test_la_comida_frena_la_gente() -> void:
	assert_true(RivalLord.food_ok({}, 7))
	assert_false(RivalLord.food_ok({}, 8), "sin campos, hasta 7")
	assert_true(RivalLord.food_ok({"farm": 2}, 21))

func test_un_mes_de_economia() -> void:
	var e := RivalLord.new_eco()
	var hechos: Array = []
	for i in 30:
		var t := RivalLord.day(e)
		if t != "": hechos.append(t)
	assert_eq(hechos[0], "hut", "lo primero es techo")
	assert_gt(hechos.size(), 6, "en un mes crece de verdad")
	assert_lt(hechos.size(), 20, "pero no de golpe")
	assert_gt(int(e.pop), 9, "y la gente crece")
	assert_true("barracks" in hechos, "en un mes ya levanta su cuartel")
	assert_gte(float(e.wealth), 0.0)

func test_nivel_de_su_aldea() -> void:
	assert_eq(RivalLord.tier_of({"camp": 1}, 9), 0)
	assert_eq(RivalLord.tier_of({"camp": 1, "hut": 6}, 14), 1)
	assert_eq(RivalLord.tier_of({"camp": 1, "house": 13}, 26), 2)

func test_anillos_alrededor_del_asiento() -> void:
	var s := RivalLord.ring_slots(Vector2(100, 100))
	assert_gt(s.size(), 200, "anillos tupidos: en tierra ondulada hace falta dónde elegir")
	assert_almost_eq(s[0].distance_to(Vector2(100, 100)), 13.0, 0.01)
	assert_almost_eq(s[s.size() - 1].distance_to(Vector2(100, 100)), 85.0, 0.01)
	for i in range(1, 8):
		assert_gte(s[i].distance_to(s[i - 1]), 9.0, "un lugar cada ~10 m de arco")

func test_guardado_sin_aldea() -> void:
	var r := RivalLord.new()
	add_child_autofree(r)
	var copia := RivalLord.new()
	add_child_autofree(copia)
	copia.deserialize(r.serialize())
	assert_false(copia.active)
	assert_eq(copia.buildings.size(), 0)

func test_donde_se_asienta() -> void:
	var c := [[200.0, 1, true], [320.0, 2, true], [250.0, 3, false], [180.0, 4, false]]
	c.sort_custom(RivalLord.seat_order)
	assert_eq(c[0][1], 3, "primero la que no toca a Salmar, la más lejana de esas")
	assert_eq(c[1][1], 4)
	assert_eq(c[2][1], 2, "después las vecinas, la más lejana primero")

func test_si_un_tipo_no_entra_sigue_con_el_resto() -> void:
	var b := {"camp": 1, "hut": 2, "lumberjack": 1}
	assert_eq(RivalLord.next_build(b, 2, {"farm": 9}), "well", "sin lugar para el campo, sigue con el pozo")
	assert_eq(RivalLord.next_build({"camp": 1, "hut": 1}, 9, {"hut": 9}), "house", "sin lugar para una choza, techo igual")
	var e := RivalLord.new_eco()
	e.day = 10
	e.blocked = {"farm": 10, "well": 14}
	RivalLord.unblock(e)
	assert_false(e.blocked.has("farm"), "a los días se vuelve a probar")
	assert_true(e.blocked.has("well"))

func test_lo_que_se_ve_de_su_aldea() -> void:
	assert_eq(RivalLord.summary(RivalLord.new_eco()), "Su campamento: 9 habitantes, 2 edificios.")
	assert_eq(RivalLord.summary({"pop": 15, "built": {"camp": 1, "hut": 5, "barracks": 1}}), "Su aldea: 15 habitantes, 7 edificios, con cuartel.")

func test_tope_de_soldados() -> void:
	assert_eq(RivalLord.soldier_cap({}, 30), 0, "sin cuartel, nadie en armas")
	assert_eq(RivalLord.soldier_cap({"barracks": 1}, 20), 7, "un tercio largo de 20")
	assert_eq(RivalLord.soldier_cap({"barracks": 1}, 60), 12, "12 por cuartel")

func test_que_recluta() -> void:
	var b := {"barracks": 1, "blacksmith": 0}
	assert_eq(RivalLord.next_recruit(b, 20, []), "lanceros", "primero lanceros")
	assert_eq(RivalLord.next_recruit(b, 20, [{"kind": "lanceros", "size": 6}]), "", "7 de tope: no entran 5 arqueros más")
	assert_eq(RivalLord.next_recruit(b, 32, [{"kind": "lanceros", "size": 6}]), "arqueros")
	assert_eq(RivalLord.next_recruit(b, 32, [{"kind": "lanceros", "size": 4}]), "refuerzo", "antes que nada, completar la que tiene bajas")
	var full := [{"kind": "lanceros", "size": 6}, {"kind": "arqueros", "size": 5}, {"kind": "lanceros", "size": 6}]
	assert_eq(RivalLord.next_recruit({"barracks": 3}, 90, full), "arqueros", "sin herrería, saltea a los espadachines")
	assert_eq(RivalLord.next_recruit({"barracks": 3, "blacksmith": 1}, 90, full), "espadachines")

func test_reclutar_cuesta() -> void:
	var e := {"built": {"barracks": 1}, "pop": 20, "wealth": 20.0, "companies": []}
	assert_eq(RivalLord.recruit(e), "", "6 lanceros cuestan 30")
	e.wealth = 40.0
	assert_eq(RivalLord.recruit(e), "lanceros")
	assert_eq(float(e.wealth), 10.0)
	e.companies[0].size = 5
	assert_eq(RivalLord.recruit(e), "refuerzo")
	assert_eq(int(e.companies[0].size), 6)

func test_un_mes_y_medio_con_ejercito() -> void:
	var e := RivalLord.new_eco()
	for i in 45:
		RivalLord.day(e)
		RivalLord.recruit(e)
	assert_gt(RivalLord.soldiers_in(e.companies), 0, "a mes y medio ya tiene una compañía")
	assert_lte(RivalLord.soldiers_in(e.companies), RivalLord.soldier_cap(e.built, int(e.pop)))
	assert_string_contains(RivalLord.summary(e), "en armas")

func test_influencia_del_rival() -> void:
	assert_eq(RivalLord.influence_per_day(0, 1), 1.25, "un cuarto más que Salmar: su señor se expande")
	assert_eq(RivalLord.influence_per_day(2, 3), (1.0 + 2 + 1.0) * 1.25)
	var e := RivalLord.new_eco()
	assert_eq(float(e.influence), 20.0)
	RivalLord.day(e)
	assert_eq(float(e.influence), 21.25)

func test_bono_al_subir_de_nivel() -> void:
	var e := RivalLord.new_eco()
	e.built = {"camp": 1, "hut": 6}
	e.pop = 14
	RivalLord.day(e)
	assert_eq(int(e.tier_seen), 1)
	assert_almost_eq(float(e.influence), 20.0 + 2.5 + 40.0, 0.001, "nivel 1: rinde 2,5 por día y suma 40 de una vez")
	var antes := float(e.influence)
	RivalLord.day(e)
	assert_almost_eq(float(e.influence), antes + 2.5, 0.001, "el bono es una sola vez")

func test_que_region_reclama() -> void:
	var regions := [
		{"id": 0, "owner": "player", "seed": Vector2(0, 0)},
		{"id": 1, "owner": "rival", "seed": Vector2(400, 0)},
		{"id": 2, "owner": "libre", "seed": Vector2(300, 0)},
		{"id": 3, "owner": "libre", "seed": Vector2(500, 100)},
		{"id": 4, "owner": "libre", "seed": Vector2(100, 300)},
	]
	var adj := {0: [2, 4], 1: [2, 3], 2: [0, 1], 3: [1], 4: [0]}
	assert_eq(RivalLord.pick_claim(regions, adj, Vector2(400, 0)), 2, "la libre vecina más cercana a su fogón")
	assert_eq(RivalLord.pick_claim(regions, adj, Vector2(400, 0), [2]), 3, "si una no tiene tierra pareja, la siguiente")
	assert_eq(RivalLord.pick_claim(regions, adj, Vector2(400, 0), [2, 3]), -1, "la 4 no toca ninguna suya")

func test_mas_regiones_mas_edificios() -> void:
	assert_eq(RivalLord.max_buildings(1), 24)
	assert_eq(RivalLord.max_buildings(3), 36)
	assert_eq(RivalLord.next_build({"camp": 1, "house": 23}, 0), "", "con una región, 24")
	assert_ne(RivalLord.next_build({"camp": 1, "house": 23}, 0, {}, RivalLord.max_buildings(2)), "", "con dos, sigue")

func test_hace_falta_gente_para_cada_region() -> void:
	assert_eq(RivalLord.region_allowance(9), 1)
	assert_eq(RivalLord.region_allowance(21), 1)
	assert_eq(RivalLord.region_allowance(22), 2)
	assert_eq(RivalLord.region_allowance(40), 3)
	assert_eq(RivalLord.region_allowance(46), 4)
