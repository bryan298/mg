extends GutTest
## Expediciones a la Bruma (BrumaExpeditions).

func test_un_viaje_nuevo() -> void:
	var v := BrumaExpeditions.new_voyage(3, "La Gaviota", "larga", ["ballena", "canto"])
	assert_eq(v.risk, 0.15)
	assert_eq(v.loot.get("gold"), 25)
	assert_eq(v.survivors, 0)
	assert_eq(BrumaExpeditions.encounter_days("larga"), [1, 3])
	assert_eq(BrumaExpeditions.encounter_days("corta"), [1])

func test_escenas_al_azar_sin_repetir() -> void:
	var a := BrumaExpeditions.pick_encounters(2, 7)
	assert_eq(a.size(), 2)
	assert_ne(a[0], a[1])
	assert_eq(BrumaExpeditions.pick_encounters(2, 7), a, "misma semilla, mismas escenas")
	for id in a:
		assert_false(BrumaExpeditions.encounter(id).is_empty())

func test_cada_escena_tiene_decisiones() -> void:
	for e in BrumaExpeditions.ENCOUNTERS:
		assert_true(e.options.size() >= 2, "%s ofrece al menos dos caminos" % e.id)
		for o in e.options:
			assert_true(o.has("label") and o.has("fx"), "%s: cada opción dice qué hace" % e.id)

func test_rescatar_naufragos() -> void:
	var v := BrumaExpeditions.new_voyage(1, "X", "corta", ["naufragos"])
	var e := BrumaExpeditions.encounter("naufragos")
	BrumaExpeditions.apply_choice(v, e.options[0])
	assert_eq(v.survivors, 3)
	assert_almost_eq(float(v.risk), 0.13, 0.001)
	assert_string_contains(BrumaExpeditions.story(v), "náufragos")

func test_pagar_peaje_parte_el_botin() -> void:
	var v := BrumaExpeditions.new_voyage(1, "X", "larga", ["velas_negras"])
	var e := BrumaExpeditions.encounter("velas_negras")
	BrumaExpeditions.apply_choice(v, e.options[1])
	assert_eq(v.loot.gold, 12, "25 / 2")
	assert_eq(v.loot.whale_oil, 6)

func test_el_riesgo_tiene_tope() -> void:
	var v := BrumaExpeditions.new_voyage(1, "X", "larga", [])
	for i in 10:
		BrumaExpeditions.apply_choice(v, {"fx": {"risk": 0.25}})
	assert_eq(v.risk, BrumaExpeditions.MAX_RISK, "siempre queda alguna chance de volver")
	BrumaExpeditions.apply_choice(v, {"fx": {"risk": -5.0}})
	assert_eq(v.risk, 0.0)

func test_vuelve_o_no() -> void:
	assert_true(BrumaExpeditions.returns(0.15, 0.5))
	assert_false(BrumaExpeditions.returns(0.15, 0.1))
	assert_true(BrumaExpeditions.returns(0.0, 0.0), "sin riesgo vuelve siempre")

func test_guardado() -> void:
	var b := BrumaExpeditions.new()
	b.voyages = [BrumaExpeditions.new_voyage(4, "La Gaviota", "corta", ["ballena"])]
	b.voyages[0].elapsed = 1
	var b2 := BrumaExpeditions.new()
	b2.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))
	assert_eq(b2.voyages.size(), 1)
	assert_eq(b2.voyages[0].boat_id, 4)
	assert_eq(b2.voyages[0].elapsed, 1)
	assert_eq(b2.voyage_of(4).boat_name, "La Gaviota")
	b.free()
	b2.free()
