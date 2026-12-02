extends GutTest
## IA de las facciones (IslandAI) y rutas por agua (NavalRoutes): lógica pura.

func _isla(aggr: float, eco: float = 0.5, exp: float = 0.5) -> IslandState:
	return IslandState.from_preset({"id": 1, "lord": "Clan de Prueba", "biome": "forest",
		"aggression": aggr, "economy": eco, "expansion": exp, "center": Vector2(0.15, 0.15)}, 1400)

func _rng(seed_val: int = 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_val
	return r

func test_la_defensa_se_regenera_hasta_su_tope() -> void:
	var s := _isla(0.5)
	s.defense_hp = 50
	IslandAI.daily_tick(s, {"day": 1}, _rng())
	assert_gt(s.defense_hp, 50, "un asedio tiene que ser sostenido: la defensa se repara")
	for d in 60:
		IslandAI.daily_tick(s, {"day": 2 + d}, _rng(d))
	assert_eq(s.defense_hp, s.max_defense_hp, "no pasa del tope")
	assert_lte(s.max_defense_hp, IslandAI.defense_cap(s))

func test_la_riqueza_arma_la_flota_segun_la_agresion() -> void:
	var dura := _isla(0.9)
	var pacifica := _isla(0.1)
	for d in 40:
		IslandAI.daily_tick(dura, {"day": d}, _rng(d))
		IslandAI.daily_tick(pacifica, {"day": d}, _rng(d))
	assert_gt(dura.fleet, pacifica.fleet, "la facción agresiva arma más barcos")
	assert_lte(dura.fleet, IslandAI.MAX_FLEET)

func test_no_hay_incursiones_en_la_semana_de_gracia() -> void:
	var s := _isla(1.0)
	s.relation = -1.0
	s.fleet = 3
	for d in IslandAI.GRACE_DAYS:
		var ev := IslandAI.daily_tick(s, {"day": d}, _rng(d))
		for e in ev:
			assert_ne(e.type, "raid_warning", "día %d" % d)
		s.relation = -1.0

func test_la_incursion_avisa_un_dia_antes_y_zarpa() -> void:
	var s := _isla(1.0)
	s.fleet = 3
	var warned_day := -1
	var launched := false
	for d in range(IslandAI.GRACE_DAYS, IslandAI.GRACE_DAYS + 30):
		s.relation = -1.0            # sigue hostil
		var ev := IslandAI.daily_tick(s, {"day": d}, _rng(d))
		for e in ev:
			if e.type == "raid_warning" and warned_day < 0:
				warned_day = d
				assert_true(s.raid_prepared)
				assert_eq(s.intent, "incursion")
			elif e.type == "raid_launch":
				assert_eq(d, warned_day + 1, "zarpa el día después del aviso")
				assert_gt(int(e.size), 1)
				launched = true
		if launched: break
	assert_true(launched, "una facción hostil con flota termina atacando")

func test_la_relacion_vuelve_a_su_caracter_y_el_faro_la_mejora() -> void:
	var s := _isla(0.2)
	s.relation = -0.9
	for d in 80:
		IslandAI.daily_tick(s, {"day": d}, _rng(d))
	assert_almost_eq(s.relation, IslandAI.baseline_relation(s), 0.021)
	var antes := IslandAI.baseline_relation(s)
	s.faro_bonus_applied = true
	assert_almost_eq(IslandAI.baseline_relation(s), antes + IslandAI.FARO_RELATION_BONUS, 0.001)

func test_la_flota_recibe_antes_que_la_defensa() -> void:
	var s := _isla(0.5)
	s.fleet = 1
	var def0 := s.defense_hp
	var r1 := IslandAI.apply_volley(s, 100)
	assert_eq(s.defense_hp, def0, "con flota, la costa no recibe")
	assert_false(r1.fleet_sunk)
	var r2 := IslandAI.apply_volley(s, 40)
	assert_true(r2.fleet_sunk, "120 de daño hunden un barco")
	assert_eq(s.fleet, 0)
	IslandAI.apply_volley(s, 30)
	assert_lt(s.defense_hp, def0, "sin flota, recibe la defensa")

func test_conquista_solo_sin_flota_ni_defensa() -> void:
	var s := _isla(0.5)
	s.fleet = 0
	s.defense_hp = 30
	var r := IslandAI.apply_volley(s, 40)
	assert_true(r.conquered)
	assert_eq(s.intent, "sometida")
	assert_eq(IslandAI.return_fire(s), 0, "sometida no dispara")

func test_el_presente_tiene_tope() -> void:
	assert_almost_eq(IslandAI.gift_relation_gain(10), 0.03, 0.001)
	assert_almost_eq(IslandAI.gift_relation_gain(10000), 0.25, 0.001)

func test_guardado_de_la_ia() -> void:
	var s := _isla(0.7)
	s.wealth = 77.0
	s.fleet = 2
	s.raid_prepared = true
	s.faro_bonus_applied = true
	var t := IslandState.deserialize(s.serialize())
	assert_eq(t.fleet, 2)
	assert_almost_eq(t.wealth, 77.0, 0.01)
	assert_true(t.raid_prepared, "el aviso de incursión sobrevive a la carga")
	assert_true(t.faro_bonus_applied)

# ── Rutas por agua ─────────────────────────────────────────────────────────

## Mar de 400 m con una pared de tierra en x = 180–220, salvo un paso en z > 320.
func _mar_con_pared(x: float, z: float) -> bool:
	if x > 180.0 and x < 220.0 and z < 320.0:
		return false
	return true

func test_la_ruta_rodea_la_tierra() -> void:
	var nr := NavalRoutes.new()
	nr.build(400.0, _mar_con_pared, 16.0)
	var path := nr.find_path(Vector3(40, 0, 40), Vector3(360, 0, 40))
	assert_false(path.is_empty(), "hay ruta por el paso del norte")
	var prev := Vector2(40, 40)
	var cruza_por_el_paso := false
	for p in path:
		var q := Vector2(p.x, p.z)
		assert_true(nr.line_of_water(prev, q), "cada tramo va por agua: %s → %s" % [prev, q])
		if q.y > 300.0: cruza_por_el_paso = true
		prev = q
	assert_true(cruza_por_el_paso, "pasa por el hueco de la pared")

func test_destino_en_tierra_va_a_la_costa() -> void:
	var nr := NavalRoutes.new()
	nr.build(400.0, _mar_con_pared, 16.0)
	var c := nr.nearest_water(nr.cell_of(Vector3(200, 0, 100)))
	assert_true(nr.is_water_cell(c))
	var cc := nr.center_of(c.x, c.y)
	assert_lt(absf(cc.x - 200.0), 40.0, "la costa más cercana, no la otra punta del mar")

func test_un_lago_tierra_adentro_no_es_mar() -> void:
	# Isla en el centro (100–300) con un lago (180–220) bajo el nivel del mar.
	var agua := func(x: float, z: float) -> bool:
		var en_isla := x > 100.0 and x < 300.0 and z > 100.0 and z < 300.0
		var en_lago := x > 180.0 and x < 220.0 and z > 180.0 and z < 220.0
		return (not en_isla) or en_lago
	var nr := NavalRoutes.new()
	nr.build(400.0, agua, 16.0)
	assert_false(nr.is_water_cell(nr.cell_of(Vector3(200, 0, 200))), "el lago no se navega")
	var c := nr.nearest_water(nr.cell_of(Vector3(200, 0, 200)))
	var cc := nr.center_of(c.x, c.y)
	assert_true(cc.x < 110.0 or cc.x > 290.0 or cc.y < 110.0 or cc.y > 290.0, "la costa más cercana es el mar, fuera de la isla")

func test_sometida_pierde_lealtad_y_se_rebela() -> void:
	var s := _isla(0.7)
	s.fleet = 0
	s.defense_hp = 10
	IslandAI.apply_volley(s, 40)
	assert_true(s.is_conquered)
	assert_eq(IslandAI.tribute_factor(s), 1.0, "recién conquistada paga entero")
	var hubo_disturbios := false
	var rebelion := false
	for d in 60:
		for e in IslandAI.daily_tick(s, {"day": 20 + d}, _rng(d)):
			if e.type == "unrest": hubo_disturbios = true
			if e.type == "rebellion": rebelion = true
		if rebelion: break
	assert_true(hubo_disturbios, "avisa antes de rebelarse")
	assert_true(rebelion, "descuidada, se rebela")
	assert_false(s.is_conquered)
	assert_true(s.is_hostile())
	assert_gt(s.defense_hp, 10, "se levanta con lo que reconstruyó")

func test_la_patrulla_restaura_la_lealtad() -> void:
	var s := _isla(0.5)
	s.is_conquered = true
	s.loyalty = 0.2
	assert_eq(IslandAI.tribute_factor(s), 0.0, "con lealtad baja no paga")
	IslandAI.patrol(s)
	assert_eq(s.loyalty, 1.0)
	assert_eq(IslandAI.tribute_factor(s), 1.0)

func test_la_aliada_manda_cargamentos() -> void:
	var s := _isla(0.2, 0.9)
	s.relation = 0.9
	var regalos := 0
	for d in 40:
		s.relation = 0.9
		for e in IslandAI.daily_tick(s, {"day": d}, _rng(d)):
			if e.type == "ally_gift":
				regalos += 1
				assert_gt(int(e.amount), 0)
	assert_gt(regalos, 0, "una aliada rica manda cargamentos")
	assert_eq(IslandAI.intent_of(s), "aliada")
