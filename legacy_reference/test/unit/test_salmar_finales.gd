extends GutTest
## Los tres finales: La Luz, La Sal y La Marea.

const BASE := {"lit": 0, "total_faros": 7, "conquered": 0, "islands": 4, "pop": 12, "boats": 0, "boat_capacity": 0}

func _s(over: Dictionary) -> Dictionary:
	var s := BASE.duplicate()
	s.merge(over, true)
	return s

func test_nada_al_empezar() -> void:
	assert_eq(Endings.newly_reached(BASE, []), [])

func test_la_luz_son_los_siete_faros() -> void:
	assert_eq(Endings.newly_reached(_s({"lit": 6}), []), [], "seis no alcanzan")
	assert_eq(Endings.newly_reached(_s({"lit": 7}), []), ["luz"])
	assert_eq(Endings.progress(_s({"lit": 3})).luz.line, "3 de 7 faros encendidos")

func test_la_sal_son_todas_las_islas() -> void:
	assert_eq(Endings.newly_reached(_s({"conquered": 3}), []), [])
	assert_eq(Endings.newly_reached(_s({"conquered": 4}), []), ["sal"])
	assert_eq(Endings.newly_reached(_s({"islands": 0, "conquered": 0}), []), [], "sin islas no hay imperio")

func test_la_marea_es_toda_la_gente_en_barcos() -> void:
	var grande := _s({"pop": 30, "boats": 4, "boat_capacity": 80})
	assert_eq(Endings.newly_reached(grande, []), ["marea"])
	assert_eq(Endings.newly_reached(_s({"pop": 30, "boats": 3, "boat_capacity": 80}), []), [], "faltan barcos")
	assert_eq(Endings.newly_reached(_s({"pop": 90, "boats": 4, "boat_capacity": 80}), []), [], "no entra toda la gente")
	assert_eq(Endings.newly_reached(_s({"pop": 12, "boats": 4, "boat_capacity": 80}), []), [], "un campamento no es una ciudad flotante")

func test_cada_final_se_ofrece_una_vez() -> void:
	var todo := _s({"lit": 7, "conquered": 4, "pop": 30, "boats": 5, "boat_capacity": 100})
	assert_eq(Endings.newly_reached(todo, []), ["luz", "sal", "marea"], "en orden")
	assert_eq(Endings.newly_reached(todo, ["luz"]), ["sal", "marea"])
	assert_eq(Endings.newly_reached(todo, ["luz", "sal", "marea"]), [])

func test_nombres_y_tarjeta() -> void:
	assert_eq(Endings.ending_name("marea"), "La Marea")
	const MM = preload("res://scripts/ui/MainMenu.gd")
	assert_eq(MM.slot_title({"slot": 1, "tier": 3, "endings": ["luz"]}), "Ranura 1  ·  Villa portuaria  ·  La Luz")
	assert_eq(MM.slot_title({"slot": 0, "tier": 1}), "Automático  ·  Aldea")
	assert_eq(MM.slot_title({"slot": 2, "tier": 2, "endings": ["luz", "sal"]}), "Ranura 2  ·  Pueblo  ·  La Luz y La Sal")

func test_la_sal_tambien_con_dos_islas_y_acero() -> void:
	assert_eq(Endings.newly_reached(_s({"conquered": 2, "steel": 29}), []), [], "falta acero")
	assert_eq(Endings.newly_reached(_s({"conquered": 2, "steel": 30}), []), ["sal"], "un imperio armado")
	assert_eq(Endings.newly_reached(_s({"conquered": 1, "steel": 90}), []), [], "con una sola isla no es imperio")

# ── El secreto de Ilda: quién narra el final ──────────────────────────────────

func test_quien_narra() -> void:
	assert_eq(StoryDirector.narrator({}), "ilda", "si nunca confesó, narra ella")
	assert_eq(StoryDirector.narrator({"ilda": "perdonada"}), "ilda")
	assert_eq(StoryDirector.narrator({"ilda": "desterrada"}), "teodric", "desterrada, la bitácora queda en manos de Teodric")
	for id in Endings.ORDER:
		assert_ne(Endings.text_for(id, "ilda"), Endings.text_for(id, "teodric"), "%s tiene dos voces" % id)
	assert_string_contains(Endings.text_for("luz", "ilda"), "Nerea")
	assert_string_contains(Endings.text_for("luz", "teodric"), "Teodric")

func test_sin_ilda_sus_frases_no_se_dicen() -> void:
	for use in ["faros", "acero", "brasero", "comercio"]:
		for i in 6:
			var r: Array = SaltCouncil.reaction(use, i, false)
			assert_ne(r[0], "Ilda", "%s: sin Ilda habla otro" % use)
	assert_eq(SaltCouncil.reaction("faros", 0, true)[0], "Ilda")
