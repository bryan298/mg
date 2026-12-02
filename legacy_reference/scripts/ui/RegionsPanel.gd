class_name RegionsPanel
extends CanvasLayer
## Panel de regiones (tecla M): la influencia, cada región con lo que la distingue,
## de quién es, y el botón para reclamarla. Madera y bronce (UIStyle).

var _panel: PanelContainer = null
var _list: VBoxContainer = null
var _head: Label = null
var _gm: Node = null

func _ready() -> void:
	layer = 40
	add_to_group("regions_panel")
	_gm = get_node_or_null("/root/GameManager3D")
	if _gm and _gm.has_signal("day_changed"):
		_gm.day_changed.connect(func(_d): if _panel and _panel.visible: refresh())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if _panel == null: _build()
	_panel.visible = not _panel.visible
	if _panel.visible: refresh()

func _build() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(16, 90)
	_panel.custom_minimum_size = Vector2(440, 0)
	_panel.add_theme_stylebox_override("panel", UIStyle.wood_panel(4))
	add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)
	var title := UIStyle.title("Regiones de la isla", 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(title)
	_head = Label.new()
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_head.custom_minimum_size.x = 400
	_head.add_theme_font_size_override("font_size", 12)
	_head.add_theme_color_override("font_color", Color(0.90, 0.84, 0.68))
	vb.add_child(_head)
	vb.add_child(UIStyle.rule(0.5))
	var sc := ScrollContainer.new()
	UIStyle.style_scroll(sc)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(410, 420)
	vb.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	var close := Button.new()
	close.text = "Cerrar (M)"
	UIStyle.style_button(close)
	close.pressed.connect(func(): _panel.visible = false)
	vb.add_child(close)
	_panel.visible = false

## "Salmar", "Libre" o el nombre del señor rival.
static func owner_label(owner: String) -> String:
	match owner:
		"player": return "de Salmar"
		"rival": return "de Los del Segundo Barco"
	return "libre"

func refresh() -> void:
	var reg := IslandRegions.current
	if reg == null or _list == null: return
	var tier: int = SettlementTiers.current.tier if SettlementTiers.current else 0
	var ls := get_tree().get_first_node_in_group("lighthouse_system")
	var lit: int = int(ls.lit_count()) if ls and ls.has_method("lit_count") else 0
	var per_day := IslandRegions.daily_influence(tier, lit, reg.owned_count())
	_head.text = "Influencia: %d  (+%s por día). Se gana cada día (más con el nivel de la aldea, los faros y las regiones) y con hitos: subir de nivel, encender un faro, destruir un campamento de Saqueadores. Reclamar una región libre vecina cuesta %d. Solo se construye en regiones de Salmar." % [
		int(reg.influence), ("%.1f" % per_day).replace(".", ",").trim_suffix(",0"), IslandRegions.CLAIM_COST]
	var rv := RivalLord.current
	if rv and rv.active:
		_head.text += " %s tienen %d de influencia y también reclaman las libres que tocan las suyas." % [RivalLord.FACTION, int(rv.eco.get("influence", 0.0))]
	for c in _list.get_children(): c.queue_free()
	for r in reg.regions:
		_list.add_child(_card(reg, r))

func _card(reg: IslandRegions, r: Dictionary) -> Control:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.055, 0.032, 0.92)
	sb.set_border_width_all(1)
	sb.border_color = {"player": Color(0.80, 0.62, 0.30), "rival": Color(0.72, 0.30, 0.25)}.get(String(r.owner), Color(0.40, 0.33, 0.24))
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var name_lbl := Label.new()
	name_lbl.text = String(r.name)
	var f := UIStyle.title_font()
	if f: name_lbl.add_theme_font_override("font", f)
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.add_theme_color_override("font_color", UIStyle.GOLD)
	col.add_child(name_lbl)
	var det := Label.new()
	var kind_txt: String = String(IslandRegions.KIND_NAMES[r.kind])
	det.text = "%s  ·  %s ha  ·  %s" % [kind_txt.substr(0, 1).to_upper() + kind_txt.substr(1),
		("%.1f" % (float(r.area) / 10000.0)).replace(".", ","), owner_label(String(r.owner))]
	det.add_theme_font_size_override("font_size", 11)
	det.add_theme_color_override("font_color", Color(0.86, 0.79, 0.62))
	col.add_child(det)
	var rv := RivalLord.current
	if String(r.owner) == "rival" and rv and rv.active and int(r.id) == rv.region_id:
		var sub := Label.new()
		sub.text = RivalLord.summary(rv.eco)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.custom_minimum_size.x = 240
		sub.add_theme_font_size_override("font_size", 11)
		sub.add_theme_color_override("font_color", Color(0.93, 0.62, 0.52))
		col.add_child(sub)
	if String(r.owner) != "player":
		var prob := IslandRegions.claim_problem(String(r.owner), reg.influence, reg.adjacent_to_player(int(r.id)))
		var b := Button.new()
		b.text = "Reclamar · %d" % IslandRegions.claim_cost(String(r.owner))
		b.custom_minimum_size = Vector2(130, 30)
		b.add_theme_font_size_override("font_size", 12)
		UIStyle.style_button(b, UIStyle.GOLD)
		b.disabled = prob != ""
		b.tooltip_text = prob if prob != "" else "Pasa a ser de Salmar y se puede construir ahí."
		var rid: int = int(r.id)
		b.pressed.connect(func():
			var why := reg.claim(rid)
			if why != "" and _gm: _gm.game_notification.emit(why, "warning")
			refresh())
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return card
