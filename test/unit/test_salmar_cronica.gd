extends GutTest
## Crónica de Salmar (Chronicle), duelo y funerales (Mourning).

func test_fecha_de_la_cronica() -> void:
	assert_eq(Chronicle.date_label(1), "Año 1 · primavera, día 1")
	assert_eq(Chronicle.date_label(7), "Año 1 · primavera, día 7")
	assert_eq(Chronicle.date_label(8), "Año 1 · verano, día 1")
	assert_eq(Chronicle.date_label(17), "Año 1 · otoño, día 3")
	assert_eq(Chronicle.date_label(29), "Año 2 · primavera, día 1")
	assert_eq(Chronicle.date_label(0), "Año 1 · primavera, día 1", "un día 0 no rompe")

func test_historia_de_una_persona() -> void:
	var list := [
		{"day": 1, "kind": "llegada", "who": ["Ana", "Bruno"], "text": "Llegaron."},
		{"day": 9, "kind": "nacimiento", "who": ["Clara", "Ana"], "text": "Nació Clara, hija de Ana."},
		{"day": 12, "kind": "edicto", "who": [], "text": "Raciones escasas."},
	]
	assert_eq(Chronicle.entries_of(list, "Ana").size(), 2)
	assert_eq(Chronicle.entries_of(list, "Bruno").size(), 1)
	var lines := Chronicle.last_lines(list, "Ana", 5)
	assert_eq(lines.size(), 2)
	assert_string_contains(lines[0], "Nació Clara", "la más nueva primero")
	assert_string_contains(lines[0], "Año 1 · verano, día 2")
	assert_eq(Chronicle.last_lines(list, "Ana", 1).size(), 1, "respeta el tope")

func _gente() -> Array:
	return [
		{"name": "Ana", "mother": "", "home": 1},
		{"name": "Clara", "mother": "Ana", "home": 1},
		{"name": "Dario", "mother": "Ana", "home": 2},
		{"name": "Eva", "mother": "", "home": 2},
		{"name": "Fito", "mother": "", "home": 3},
		{"name": "Gala", "mother": "", "home": null},
	]

func test_quien_llora_a_quien() -> void:
	var g := _gente()
	var kin := Mourning.kin_of({"name": "Clara", "mother": "Ana", "home": 1}, g)
	assert_true("Ana" in kin, "la madre")
	assert_true("Dario" in kin, "el hermano")
	assert_false("Eva" in kin, "la que vive con el hermano no es familia de Clara")
	assert_false("Clara" in kin, "uno no se llora a sí mismo")
	var kin_ana := Mourning.kin_of({"name": "Ana", "mother": "", "home": 1}, g)
	assert_eq(kin_ana.size(), 2, "sus dos hijos")
	var kin_eva := Mourning.kin_of({"name": "Eva", "mother": "", "home": 2}, g)
	assert_eq(kin_eva, ["Dario"] as Array[String], "quien vivía con ella")
	assert_eq(Mourning.kin_of({"name": "Gala", "mother": "", "home": null}, g).size(), 0,
		"sin casa no se cuenta a todos los sin casa como familia")

func test_familia_para_el_panel() -> void:
	var f := Mourning.family_of("Ana", "", _gente())
	assert_eq(f.children.size(), 2)
	assert_eq(f.siblings.size(), 0)
	var c := Mourning.family_of("Clara", "Ana", _gente())
	assert_eq(c.mother, "Ana")
	assert_eq(c.siblings, ["Dario"] as Array[String])

func test_funeral_hoy_o_manana() -> void:
	assert_eq(Mourning.funeral_day_for(5, 9.0), 5, "a la mañana, el funeral es hoy")
	assert_eq(Mourning.funeral_day_for(5, 15.0), 6, "a la tarde, mañana")
	assert_eq(Mourning.work_end_for(18.0, 5, 5), 16.0, "el día del funeral se deja a las 16")
	assert_eq(Mourning.work_end_for(18.0, 5, 6), 18.0, "al otro día, normal")
	assert_eq(Mourning.work_end_for(15.0, 5, 5), 15.0, "no alarga a nadie")

func test_presidir_o_no() -> void:
	var si := Mourning.grief_plan(true)
	var no := Mourning.grief_plan(false)
	assert_true(si.kin[0] > no.kin[0], "presidido, el duelo pesa menos")
	assert_true(si.kin[1] < no.kin[1], "y dura menos")
	assert_true(si.village[1] > 0.0 and no.village[1] < 0.0, "la aldea en paz o de luto")

func test_quien_vio_morir_no_toma_las_armas() -> void:
	assert_true(Mourning.is_violent("lobo"))
	assert_true(Mourning.is_violent("herida en un ataque"))
	assert_false(Mourning.is_violent("vejez"))
	assert_false(Mourning.is_violent("inanición"))
	var fears := {"Dario": 60}
	assert_true(Mourning.refuses_arms("Dario", fears, 60))
	assert_false(Mourning.refuses_arms("Dario", fears, 61), "a los dos años se le pasa")
	assert_false(Mourning.refuses_arms("Eva", fears, 10))

func test_como_se_cuenta_la_causa() -> void:
	assert_eq(Mourning.cause_phrase("lobo"), "por el ataque de un lobo")
	assert_eq(Mourning.cause_phrase("inanición"), "de hambre")
	assert_eq(Mourning.cause_phrase("desconocida"), "sin que se sepa de qué")
	assert_eq(Mourning.cause_phrase("peste"), "de peste", "una causa nueva se lee igual")

func test_los_chicos_son_mas_chicos() -> void:
	assert_almost_eq(Villager3D.age_scale(0.0), 0.55, 0.001, "un bebé, poco más de la mitad")
	assert_almost_eq(Villager3D.age_scale(7.0), 0.775, 0.001)
	assert_eq(Villager3D.age_scale(14.0), 1.0, "a los 14, tamaño de adulto")
	assert_eq(Villager3D.age_scale(40.0), 1.0)

func test_nombres_del_animo() -> void:
	assert_eq(MoodLabels.label("edicto_raciones_escasas"), "Raciones escasas")
	assert_eq(MoodLabels.label("duelo_Ana"), "Duelo por Ana")
	assert_eq(MoodLabels.label("favorite_food"), "Su comida favorita")
	assert_eq(MoodLabels.label("algo_nuevo"), "Algo Nuevo", "lo desconocido se lee igual")

func test_guardado() -> void:
	var c := Chronicle.new()
	c.entries = [{"day": 3, "kind": "muerte", "who": ["Ana"], "text": "Murió Ana."}]
	c.faros_lit = ["Faro de la Llegada"]
	var c2 := Chronicle.new()
	c2.deserialize(JSON.parse_string(JSON.stringify(c.serialize())))
	assert_eq(c2.entries.size(), 1)
	assert_eq(int(c2.entries[0].day), 3, "el día vuelve entero aunque JSON lo haga float")
	assert_eq(c2.faros_lit, ["Faro de la Llegada"])
	var m := Mourning.new()
	m.funeral_day = 7
	m.fears = {"Dario": 60}
	var m2 := Mourning.new()
	m2.deserialize(JSON.parse_string(JSON.stringify(m.serialize())))
	assert_eq(m2.funeral_day, 7)
	assert_eq(m2.fears.get("Dario"), 60)
	for n in [c, c2, m, m2]: n.free()
