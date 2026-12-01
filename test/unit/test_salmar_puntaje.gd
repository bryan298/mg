extends GutTest
## Los 21 Saberes de los Fareros y el puntaje de la partida.

var sab: Saberes = null

func before_each() -> void:
	sab = Saberes.new()
	add_child_autofree(sab)

func test_son_veintiuno_siete_por_rama() -> void:
	assert_eq(Saberes.CATALOG.size(), 21)
	var per := {}
	for s in Saberes.CATALOG:
		per[s.branch] = int(per.get(s.branch, 0)) + 1
		assert_true(Saberes.BRANCHES.has(s.branch), "rama conocida: %s" % s.branch)
	assert_eq(per, {"piedra": 7, "luz": 7, "sal": 7})

func test_cada_saber_nuevo_cambia_algo() -> void:
	assert_eq(Saberes.dike_mult(), 1.0)
	sab.owned = ["diques_de_cantera", "pilotes_de_roble", "gradas", "espejos_de_cobre", "carbon_de_faro",
		"cartas_de_la_bruma", "braseros_largos", "forja_de_sal"]
	assert_eq(Saberes.dike_mult(), 1.3)
	assert_eq(FloodDefense.stilt_cost(), {"wood": 6}, "los pilotes cuestan la mitad")
	assert_almost_eq(Saberes.shipyard_time_mult(), 0.7, 0.001)
	assert_almost_eq(Saberes.faro_protection_mult(), 1.2, 0.001)
	assert_almost_eq(Saberes.charcoal_faro_protection(), 0.75, 0.001)
	var v := BrumaExpeditions.new_voyage(1, "La Gaviota", "corta", [])
	assert_almost_eq(float(v.risk), float(BrumaExpeditions.LENGTHS.corta.risk) * 0.7, 0.0001, "la Bruma se vuelve menos peligrosa")
	assert_eq(Saberes.brazier_houses(3), 5)
	assert_eq(Saberes.steel_per_crystal(3), 4)

func test_bonos_de_oficio() -> void:
	sab.owned = ["canteros", "fanal_de_taller", "ahumado", "curtido"]
	assert_almost_eq(Saberes.work_bonus("miner"), 1.3, 0.001)
	assert_almost_eq(Saberes.work_bonus("baker"), 1.25, 0.001, "el fanal sirve a dos oficios")
	assert_almost_eq(Saberes.work_bonus("cook"), 1.25, 0.001)
	assert_almost_eq(Saberes.work_bonus("smoker"), 1.4, 0.001)
	assert_almost_eq(Saberes.work_bonus("tanner"), 1.5, 0.001)
	assert_eq(Saberes.work_bonus("lumberjack"), 1.0, "a los demás no les toca")

func test_puntaje_y_presagios() -> void:
	var s := {"day": 100, "pop": 30, "tier": 2, "faros": 3, "islands": 1, "saberes": 4, "endings": 0, "presages": []}
	var r := Score.compute(s)
	assert_eq(r.base, 200 + 300 + 500 + 450 + 120 + 240)
	assert_eq(r.total, r.base, "sin presagios no hay multiplicador")
	s.presages = ["invierno_eterno", "sin_faros"]
	var r2 := Score.compute(s)
	assert_almost_eq(float(r2.mult), 1.7, 0.001)
	assert_eq(r2.total, int(round(r.base * 1.7)), "más riesgo, más puntaje")
	s.endings = 1
	assert_eq(Score.compute(s).base, r.base + 1500, "un final suma mucho")

func test_como_se_escribe() -> void:
	assert_eq(Score.fmt(2340), "2.340")
	assert_eq(Score.fmt(1234567), "1.234.567")
	assert_eq(Score.fmt(980), "980")
	assert_eq(Score.line({"total": 3627, "mult": 1.55}), "Puntaje: 3.627 (×1,55 por los Presagios)")
	assert_eq(Score.line({"total": 2340, "mult": 1.0}), "Puntaje: 2.340")
	const MM = preload("res://scripts/ui/MainMenu.gd")
	assert_eq(MM.slot_detail({"day": 3, "season": "Verano", "hour": 8, "population": 9, "score": 1290}), "Día 3, verano, 08:00  ·  9 habitantes  ·  1.290 puntos")

# ── La sal como moneda (cuarto uso de la sal-de-luz) ─────────────────────────

func test_la_sal_se_vende_solo_con_el_decreto_de_comercio() -> void:
	assert_false(TradePricing.can_sell("sal_de_luz", "faros"), "con faros, la sal está reservada")
	assert_false(TradePricing.can_sell("sal_de_luz", "acero"))
	assert_true(TradePricing.can_sell("sal_de_luz", "comercio"))
	assert_true(TradePricing.can_sell("wood", "faros"), "lo demás se vende siempre")
	assert_gt(TradePricing.sell_total("sal_de_luz", 1, 1.0), TradePricing.sell_total("tools", 5, 1.0), "un cristal vale más que cinco herramientas")
	var ids: Array = SaltCouncil.POLICIES.map(func(p): return p.id)
	assert_eq(ids, ["faros", "acero", "brasero", "comercio"], "los cuatro usos del GDD")

# ── Adónde fue la sal: reacciones y veredicto del final ──────────────────────

func test_el_libro_de_la_sal() -> void:
	var sp := {"faros": 4, "acero": 2, "brasero": 0, "comercio": 1}
	assert_eq(SaltCouncil.ledger_line(sp), "La sal-de-luz se fue en: 4 a los faros, 2 al acero, 1 al comercio.")
	assert_eq(SaltCouncil.ledger_line({}), "Todavía no se usó sal-de-luz.")
	assert_eq(SaltCouncil.dominant(sp), "faros")
	assert_eq(SaltCouncil.dominant({"faros": 1, "acero": 5}), "acero")
	assert_eq(SaltCouncil.dominant({}), "", "sin sal no hay veredicto")
	assert_string_contains(SaltCouncil.verdict({"acero": 3}), "Teodric")
	assert_eq(SaltCouncil.verdict({}), "")

func test_los_personajes_reaccionan() -> void:
	for use in ["faros", "acero", "brasero", "comercio"]:
		var r: Array = SaltCouncil.reaction(use, 0)
		assert_eq(r.size(), 2, "%s tiene quién lo comente" % use)
	assert_ne(SaltCouncil.reaction("faros", 0), SaltCouncil.reaction("faros", 1), "no repite la misma frase")

func test_cada_uso_se_anota() -> void:
	var c := SaltCouncil.new()
	add_child_autofree(c)
	SaltCouncil.record_use("faros")
	SaltCouncil.record_use("comercio", 3)
	SaltCouncil.record_use("nada")
	assert_eq(c.spent, {"faros": 1, "acero": 0, "brasero": 0, "comercio": 3})
	var c2 := SaltCouncil.new()
	add_child_autofree(c2)
	c2.deserialize(c.serialize())
	assert_eq(c2.spent, c.spent, "se guarda con la partida")
