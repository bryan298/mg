extends GutTest
## Interfaz de madera y bronce (UIStyle) y el menú de pausa.

func test_las_texturas_del_tema_existen() -> void:
	for f in ["ui_madera.png", "ui_seccion.png", "ui_viga.png", "ui_boton.png", "ui_pergamino.png", "ui_tira.png"]:
		assert_true(ResourceLoader.exists(UIStyle.THEME_DIR + f), "falta %s" % f)
	assert_true(UIStyle.wood_panel() is StyleBoxTexture, "el panel de madera es la textura, no el color de reserva")

func test_iconos_de_necesidades_pintados() -> void:
	for k in ["health", "energy", "hunger", "thirst", "happiness", "warmth", "male", "female"]:
		assert_true(ResourceLoader.exists("res://assets/ui/icons/stats/icon_%s.png" % k), "falta icon_%s" % k)
	assert_true(ResourceLoader.exists("res://assets/ui/buildings/camp.png"), "el campamento tiene su medallón")

func test_el_brillo_de_las_barras_es_uno_solo() -> void:
	# Todas las barras comparten la misma textura: cambiar de color no crea nada nuevo.
	assert_same(UIStyle.meter_sheen(), UIStyle.meter_sheen())
	var tr := UIStyle.meter_track() as StyleBoxFlat
	assert_not_null(tr)
	assert_eq(tr.content_margin_top, 0.0, "el canal no empuja el relleno")

func test_titulo_en_cinzel() -> void:
	var l := UIStyle.title("Pausa", 24)
	assert_eq(l.text, "Pausa")
	assert_eq(l.get_theme_font_size("font_size"), 24)
	assert_true(l.has_theme_font_override("font"), "el título va en Cinzel")
	l.free()

func test_deslizador_con_perilla_de_bronce() -> void:
	var sl := HSlider.new()
	UIStyle.style_slider(sl)
	assert_true(sl.has_theme_icon_override("grabber"))
	assert_true(sl.has_theme_stylebox_override("slider"))
	sl.free()

func test_la_estacion_sin_emoji() -> void:
	var pm := HUDPauseMenu.new(null)
	assert_eq(pm._season_word("🌸 Primavera"), "primavera")
	assert_eq(pm._season_word("❄️ Invierno"), "invierno")
	assert_eq(pm._season_word("Otoño"), "otoño")

# ── Muelle y menú principal ────────────────────────────────────────────────────

func test_iconos_de_barcos() -> void:
	for t in ["merchant_boat", "warship"]:
		assert_true(ResourceLoader.exists("res://assets/ui/icons/boats/icon_%s.png" % t), "falta el ícono de %s" % t)

func test_texto_sin_emojis() -> void:
	assert_eq(UIStyle.plain("😠 Hostil: arma su flota"), "Hostil: arma su flota")
	assert_eq(UIStyle.plain("Neutral 😐"), "Neutral")
	assert_eq(UIStyle.plain("🌸 Primavera"), "Primavera")
	assert_eq(UIStyle.plain("Flota: 2 · su faro arde\n⚓ 3 barcos"), "Flota: 2 · su faro arde\n3 barcos", "respeta renglones y separadores")

func test_casilla_de_bronce() -> void:
	var c := CheckBox.new()
	UIStyle.style_check(c)
	assert_true(c.has_theme_icon_override("checked"))
	assert_true(c.has_theme_icon_override("unchecked"))
	assert_ne(c.get_theme_icon("checked"), c.get_theme_icon("unchecked"))
	c.free()

func test_recurso_pintado_o_emoji() -> void:
	var a := UIStyle.resource_icon("planks", 18)
	assert_true(a is TextureRect, "las tablas tienen ícono pintado")
	a.free()
	var b := UIStyle.resource_icon("no_existe", 18)
	assert_true(b is Label, "sin imagen, queda el texto")
	b.free()

func test_fila_de_costos_marca_lo_que_falta() -> void:
	var row := UIStyle.amount_row([["planks", "40", false], ["tools", "3", true]])
	assert_eq(row.get_child_count(), 2)
	var falta: Label = row.get_child(0).get_child(1)
	var alcanza: Label = row.get_child(1).get_child(1)
	assert_gt(falta.get_theme_color("font_color").r - falta.get_theme_color("font_color").g, 0.3, "lo que falta va en rojo")
	assert_lt(absf(alcanza.get_theme_color("font_color").r - alcanza.get_theme_color("font_color").g), 0.2)
	row.free()

func test_tarjeta_de_partida() -> void:
	const MM = preload("res://scripts/ui/MainMenu.gd")
	assert_eq(MM.slot_name(0), "Automático")
	assert_eq(MM.slot_name(5), "Guardado rápido")
	assert_eq(MM.slot_name(2), "Ranura 2")
	assert_eq(MM.slot_date("2026-03-30T18:22:10"), "30/03/2026")
	var info := {"day": 14, "season": "🍂 Otoño", "hour": 6, "population": 1, "presages": ["mareas_vivas"]}
	assert_eq(MM.slot_detail(info), "Día 14, otoño, 06:00  ·  1 habitante  ·  Mareas vivas")
	info.population = 23; info.presages = []
	assert_eq(MM.slot_detail(info), "Día 14, otoño, 06:00  ·  23 habitantes")

# ── Panel lateral, registro y minimapa ─────────────────────────────────────────

func test_cada_oficio_tiene_el_medallon_de_su_taller() -> void:
	for job in HUDPanelHelper.JOB_BUILDING:
		var t: String = HUDPanelHelper.JOB_BUILDING[job]
		assert_true(ResourceLoader.exists("res://assets/ui/buildings/%s.png" % t), "%s → %s sin medallón" % [job, t])

func test_registro_fecha_y_cinta() -> void:
	assert_eq(HUDPauseMenu.log_when({"day": 3, "hour": 9}), "Día 3, 09:00")
	assert_eq(HUDPauseMenu.log_when({}), "Día 1, 09:00", "sin datos, el primer día")
	var peligro := HUDPauseMenu.log_ribbon("danger")
	assert_gt(peligro.r, peligro.g + 0.3, "el peligro va en rojo")
	assert_eq(HUDPauseMenu.log_ribbon("death"), peligro, "una muerte, como un peligro")
	assert_ne(HUDPauseMenu.log_ribbon("info"), peligro)

# ── Tema global (UITheme) ─────────────────────────────────────────────────────

func test_el_tema_global_es_de_madera_y_pergamino() -> void:
	var ui := get_node_or_null("/root/UITheme")
	assert_not_null(ui, "UITheme es autoload")
	if ui == null: return
	var t: Theme = ui.theme
	assert_true(t.get_stylebox("panel", "TooltipPanel") is StyleBoxTexture, "los carteles de ayuda son tiras de pergamino")
	assert_eq(t.get_color("font_color", "TooltipLabel"), UIStyle.INK, "escritos en tinta")
	assert_true(t.get_stylebox("normal", "Button") is StyleBoxTexture, "los botones sin estilo propio son de madera")
	assert_true(t.get_stylebox("separator", "HSeparator") is StyleBoxLine, "las rayas son de bronce")
	assert_same(get_tree().root.theme, t, "el tema está en la ventana raíz: lo hereda todo")

func test_las_cajas_del_naufragio_dicen_lo_que_traen() -> void:
	var herr: Dictionary = OpeningScenario.CHOICES[0]
	var items := OpeningScenario.crate_items(herr)
	assert_eq(items[0], ["wood", "60"], "las pilas, con su cantidad")
	var sem: Dictionary = OpeningScenario.CHOICES[2]
	assert_eq(OpeningScenario.crate_items(sem), [["wheat_grain", "20 de trigo"], ["vegetable", "38 de huerta"]], "las semillas se agrupan")
