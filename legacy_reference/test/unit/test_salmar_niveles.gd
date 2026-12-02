extends GutTest
## Campamento → Aldea → Pueblo → Villa portuaria (SettlementTiers).

func test_se_sube_con_gente_y_con_el_hito() -> void:
	assert_eq(SettlementTiers.reachable(8, [], 0), 0, "el naufragio es un campamento")
	assert_eq(SettlementTiers.reachable(25, [], 0), 0, "con gente pero sin granero, no")
	assert_eq(SettlementTiers.reachable(25, ["granary"], 0), 1, "aldea")
	assert_eq(SettlementTiers.reachable(70, ["granary"], 0), 1, "sin templo no es pueblo")
	assert_eq(SettlementTiers.reachable(70, ["granary", "tide_temple"], 0), 2, "pueblo")
	assert_eq(SettlementTiers.reachable(200, ["granary", "tide_temple", "dock"], 0), 3, "villa portuaria")

func test_nunca_baja() -> void:
	assert_eq(SettlementTiers.reachable(5, [], 2), 2, "una peste no te devuelve a campamento")

func test_que_se_construye_en_cada_nivel() -> void:
	assert_eq(SettlementTiers.tier_of_building("hut"), 0)
	assert_eq(SettlementTiers.tier_of_building("granary"), 0, "el hito de la aldea se construye desde el campamento")
	assert_eq(SettlementTiers.tier_of_building("house"), 1)
	assert_eq(SettlementTiers.tier_of_building("tide_temple"), 1, "el hito del pueblo, desde la aldea")
	assert_eq(SettlementTiers.tier_of_building("dock"), 1, "el hito de la villa, desde la aldea")
	assert_eq(SettlementTiers.tier_of_building("stone_house"), 2)
	assert_eq(SettlementTiers.tier_of_building("algo_nuevo"), 0, "lo que no está en la lista, siempre")

func test_cada_hito_se_puede_construir_antes_de_necesitarlo() -> void:
	for i in range(1, SettlementTiers.TIERS.size()):
		var m: String = SettlementTiers.TIERS[i].milestone
		if m == "": continue
		assert_true(SettlementTiers.tier_of_building(m) < i, "%s se construye antes del nivel que pide" % m)

func test_edictos() -> void:
	assert_eq(SettlementTiers.tier_of_edict("raciones"), 0)
	assert_eq(SettlementTiers.tier_of_edict("leva"), 1)

func test_meta_siguiente() -> void:
	var t := SettlementTiers.next_goal(0, 8, [])
	assert_string_contains(t, "Aldea")
	assert_string_contains(t, "hay 8")
	assert_string_contains(t, "un granero (falta)")
	assert_string_contains(SettlementTiers.next_goal(3, 200, []), "villa portuaria")

func test_sin_sistema_todo_se_puede() -> void:
	var prev = SettlementTiers.current
	SettlementTiers.current = null
	assert_true(SettlementTiers.can_build("stone_house"))
	assert_true(SettlementTiers.can_sign("leva"))
	SettlementTiers.current = prev

func test_con_articulo() -> void:
	assert_eq(SettlementTiers.with_article(1), "una aldea")
	assert_eq(SettlementTiers.with_article(2), "un pueblo")
	assert_eq(SettlementTiers.with_article(3), "una villa portuaria")
