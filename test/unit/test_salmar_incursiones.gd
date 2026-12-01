extends GutTest
## Incursiones con objetivo concreto (RaidPlanner).

func test_botin_de_cada_edificio() -> void:
	assert_eq(RaidPlanner.loot_of("granary", {"bread": 10, "fish": 4}, false), 10 * 2.0 + 4 * 1.5)
	assert_eq(RaidPlanner.loot_of("saltworks", {"salt": 10, "sal_de_luz": 2}, false), 10 * 1.5 + 2 * 20.0,
		"un cristal de sal-de-luz vale mucho")
	assert_eq(RaidPlanner.loot_of("granary", {"reserved_bread": 50}, false), 0.0, "lo reservado no cuenta")
	assert_eq(RaidPlanner.loot_of("lighthouse", {"charcoal": 30}, true), RaidPlanner.LIT_FARO_VALUE, "un faro encendido")
	assert_eq(RaidPlanner.loot_of("lighthouse", {"charcoal": 30}, false), 0.0, "apagado no les interesa")

func _cands() -> Array:
	return [
		{"type": "granary", "loot": 40.0, "pos": Vector3(20, 0, 0)},
		{"type": "storehouse", "loot": 60.0, "pos": Vector3(30, 0, 0)},
		{"type": "lighthouse", "loot": 60.0, "pos": Vector3(90, 0, 0)},
		{"type": "house", "loot": 30.0, "pos": Vector3(5, 0, 0)},
	]

func test_los_saqueadores_van_por_la_luz() -> void:
	var p := RaidPlanner.pick(_cands(), Vector3.ZERO, "saqueadores")
	assert_eq(p.type, "lighthouse", "aunque esté más lejos, el faro encendido les importa más")

func test_una_isla_viene_por_la_riqueza() -> void:
	var p := RaidPlanner.pick(_cands(), Vector3.ZERO, "isla")
	assert_eq(p.type, "storehouse")

func test_no_el_mas_cercano() -> void:
	var p := RaidPlanner.pick(_cands(), Vector3.ZERO, "saqueadores")
	assert_ne(p.type, "house", "la casa más cercana no es el objetivo")

func test_sin_nada_que_valga() -> void:
	var cands := [{"type": "granary", "loot": 0.0, "pos": Vector3.ZERO}, {"type": "road", "loot": 50.0, "pos": Vector3.ZERO}]
	assert_eq(RaidPlanner.pick(cands, Vector3.ZERO, "saqueadores"), {}, "vacío o que no se ataca")

func test_la_distancia_pesa() -> void:
	var cerca := {"type": "granary", "loot": 50.0, "pos": Vector3(10, 0, 0)}
	var lejos := {"type": "granary", "loot": 50.0, "pos": Vector3(200, 0, 0)}
	assert_true(RaidPlanner.score(cerca, Vector3.ZERO, "saqueadores") > RaidPlanner.score(lejos, Vector3.ZERO, "saqueadores"))

func test_nombres() -> void:
	assert_eq(RaidPlanner.name_of("saltworks"), "la salina")
	assert_eq(RaidPlanner.name_of("cualquiera"), "la aldea")

func test_se_llevan_lo_mas_valioso() -> void:
	var orden := RaidPlanner.by_value(["wood", "salt", "sal_de_luz", "tools"])
	assert_eq(orden[0], "sal_de_luz")
	assert_eq(orden[1], "tools")
	assert_eq(orden[-1], "wood")
