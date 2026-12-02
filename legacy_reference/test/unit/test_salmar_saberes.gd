extends GutTest
## Saberes de los Fareros (Saberes).

func test_el_catalogo() -> void:
	var ids: Array = Saberes.CATALOG.map(func(s): return s.id)
	assert_eq(ids.size(), 21, "los 21 del GDD")
	for b in Saberes.BRANCHES:
		assert_eq(Saberes.CATALOG.filter(func(s): return s.branch == b).size(), 7, "siete por rama: %s" % b)
	var unique := {}
	for id in ids: unique[id] = true
	assert_eq(unique.size(), 21, "sin ids repetidos")
	for s in Saberes.CATALOG:
		assert_true(s.text.length() > 20, "%s dice qué hace" % s.id)

func test_se_ofrecen_tres_de_ramas_distintas() -> void:
	var o := Saberes.offer([], 3, 42)
	assert_eq(o.size(), 3)
	var ramas: Array = o.map(func(id): return Saberes.info(id).branch)
	assert_eq(ramas.size(), 3)
	assert_true("piedra" in ramas and "luz" in ramas and "sal" in ramas, "una de cada rama")
	assert_eq(Saberes.offer([], 3, 42), o, "misma semilla, misma oferta")

func test_no_se_ofrece_lo_que_ya_se_sabe() -> void:
	var have := ["muros_de_marea", "cimientos", "redes"]
	var o := Saberes.offer(have, 3, 1)
	for id in o:
		assert_false(id in have)
	assert_eq(o.size(), 3, "si una rama se agotó, completa con las otras")
	var todos: Array = Saberes.CATALOG.map(func(s): return s.id)
	assert_eq(Saberes.offer(todos, 3, 1), [], "ya se sabe todo")

func test_efectos_sin_saberes() -> void:
	var prev = Saberes.current
	Saberes.current = null
	assert_eq(Saberes.work_bonus("builder"), 1.0)
	assert_eq(Saberes.crecida_mult(), 1.0)
	assert_eq(Saberes.fuel_mult(), 1.0)
	assert_false(Saberes.has("haz_largo"))
	Saberes.current = prev

func test_efectos_con_saberes() -> void:
	var prev = Saberes.current
	var s := Saberes.new()
	Saberes.current = s
	s.owned = ["cimientos", "redes", "lampara_frugal", "conservas", "haz_largo"]
	assert_eq(Saberes.work_bonus("builder"), 1.15)
	assert_eq(Saberes.work_bonus("fisher"), 1.3)
	assert_eq(Saberes.work_bonus("miner"), 1.0, "a quien no le toca, nada")
	assert_eq(Saberes.fuel_mult(), 0.5)
	assert_eq(Saberes.spoil_mult(), 0.5)
	assert_eq(Saberes.light_mult(), 1.25)
	assert_eq(LighthouseSystem.fuel_need(10), 5, "la lámpara frugal: 10 de carbón → 5")
	assert_eq(LighthouseSystem.fuel_need(1), 1, "nunca cero")
	Saberes.current = prev
	s.free()

func test_la_expedicion_trae_un_fragmento() -> void:
	var v := BrumaExpeditions.new_voyage(1, "X", "corta", ["faro_muerto"])
	BrumaExpeditions.apply_choice(v, BrumaExpeditions.encounter("faro_muerto").options[0])
	assert_eq(v.fragments, 1)

func test_guardado() -> void:
	var s := Saberes.new()
	s.owned = ["conservas"]
	var s2 := Saberes.new()
	s2.deserialize(JSON.parse_string(JSON.stringify(s.serialize())))
	assert_eq(s2.owned, ["conservas"])
	s.free()
	s2.free()
