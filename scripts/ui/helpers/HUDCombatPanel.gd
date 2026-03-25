class_name HUDCombatPanel
extends RefCounted

var _hud: CanvasLayer = null

var _combat_panel: PanelContainer = null
var _combat_alarm_lbl: Label = null
var _combat_militia_lbl: Label = null
var _combat_bandits_lbl: Label = null
var _combat_wave_lbl: Label = null
var _combat_alarm_btn: Button = null

var _alarm_flash_timer: float = 0.0

func _init(hud: CanvasLayer) -> void:
	_hud = hud
	_build_combat_panel()

func _build_combat_panel() -> void:
	"""Panel de combate — esquina superior izquierda."""
	_combat_panel = PanelContainer.new()
	_combat_panel.name = "CombatPanel"
	_combat_panel.anchors_preset = Control.PRESET_TOP_LEFT
	_combat_panel.offset_left = 10
	_combat_panel.offset_top = 64
	_combat_panel.offset_right = 220
	_combat_panel.offset_bottom = 260
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.04, 0.02, 0.88)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.65, 0.45, 0.15, 0.7)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_combat_panel.add_theme_stylebox_override("panel", style)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	_combat_panel.add_child(vbox)
	
	var title := Label.new()
	title.text = "⚔️ DEFENSA"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.95, 0.80, 0.35))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	
	var sep := HSeparator.new()
	sep.add_theme_color_override("separator", Color(0.5, 0.4, 0.2, 0.5))
	vbox.add_child(sep)
	
	_combat_alarm_lbl = Label.new()
	_combat_alarm_lbl.text = "🔕 Sin alarma"
	_combat_alarm_lbl.add_theme_font_size_override("font_size", 12)
	_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
	vbox.add_child(_combat_alarm_lbl)
	
	_combat_militia_lbl = Label.new()
	_combat_militia_lbl.text = "🛡️ Milicia: 0/0"
	_combat_militia_lbl.add_theme_font_size_override("font_size", 11)
	_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.8, 0.5))
	vbox.add_child(_combat_militia_lbl)
	
	_combat_bandits_lbl = Label.new()
	_combat_bandits_lbl.text = "🏴 Bandidos: 0"
	_combat_bandits_lbl.add_theme_font_size_override("font_size", 11)
	_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.8, 0.5, 0.4))
	vbox.add_child(_combat_bandits_lbl)
	
	_combat_wave_lbl = Label.new()
	_combat_wave_lbl.text = "📊 Oleada: 0"
	_combat_wave_lbl.add_theme_font_size_override("font_size", 11)
	_combat_wave_lbl.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	vbox.add_child(_combat_wave_lbl)
	
	var sep2 := HSeparator.new()
	sep2.add_theme_color_override("separator", Color(0.5, 0.4, 0.2, 0.3))
	vbox.add_child(sep2)
	
	_combat_alarm_btn = Button.new()
	_combat_alarm_btn.text = "🔔 Alarma Manual [B]"
	_combat_alarm_btn.add_theme_font_size_override("font_size", 10)
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.15, 0.12, 0.05, 0.9)
	btn_style.set_corner_radius_all(6)
	btn_style.set_border_width_all(1)
	btn_style.border_color = Color(0.6, 0.5, 0.2, 0.5)
	btn_style.content_margin_left = 6
	btn_style.content_margin_right = 6
	btn_style.content_margin_top = 4
	btn_style.content_margin_bottom = 4
	_combat_alarm_btn.add_theme_stylebox_override("normal", btn_style)
	_combat_alarm_btn.pressed.connect(_on_alarm_btn_pressed)
	vbox.add_child(_combat_alarm_btn)
	
	_hud.add_child(_combat_panel)
	_combat_panel.visible = false

func refresh(delta: float) -> void:
	"""Actualizar panel de combate cada 0.5s (o cada tick necesario)."""
	var alarm = _hud._alarm_system
	var bm = _hud._panel_helper._bm
	var bdm = _hud._bandit_manager
	
	var has_barracks: bool = false
	if bm and bm.has_method("get_built_types"):
		has_barracks = "barracks" in bm.get_built_types()
	var has_bandits: bool = bdm != null and bdm.get_bandit_count() > 0
	
	_combat_panel.visible = has_barracks or has_bandits
	if not _combat_panel.visible: return
	
	var is_alarm: bool = alarm != null and alarm.is_alarm_active
	if is_alarm:
		_alarm_flash_timer += delta
		var alpha: float = 0.7 + sin(_alarm_flash_timer * 6.0) * 0.3
		_combat_alarm_lbl.text = "🔔 ¡¡ALARMA ACTIVA!!"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.2, alpha))
		_combat_alarm_btn.text = "🔕 Desactivar Alarma [B]"
	else:
		_alarm_flash_timer = 0.0
		_combat_alarm_lbl.text = "🔕 Sin alarma"
		_combat_alarm_lbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.6))
		_combat_alarm_btn.text = "🔔 Alarma Manual [B]"
	
	var militia_count: int = 0
	var militia_slots: int = 0
	if alarm:
		if alarm.has_method("get_militia_count"):
			militia_count = alarm.get_militia_count()
		if alarm.has_method("get_militia_slots"):
			militia_slots = alarm.get_militia_slots()
	_combat_militia_lbl.text = "🛡️ Milicia: %d/%d" % [militia_count, militia_slots]
	if militia_count > 0:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4))
	else:
		_combat_militia_lbl.add_theme_color_override("font_color", Color(0.5, 0.7, 0.5))
	
	var bandit_count: int = bdm.get_bandit_count() if bdm and bdm.has_method("get_bandit_count") else 0
	_combat_bandits_lbl.text = "🏴 Bandidos: %d" % bandit_count
	if bandit_count > 0:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(1.0, 0.4, 0.3))
	else:
		_combat_bandits_lbl.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	
	var wave: int = bdm.wave_count if bdm and "wave_count" in bdm else 0
	_combat_wave_lbl.text = "📊 Oleada: %d" % wave

func _on_alarm_btn_pressed() -> void:
	var alarm = _hud.get_tree().root.get_node_or_null("Main/AlarmSystem")
	if alarm and alarm.has_method("toggle_alarm"):
		alarm.toggle_alarm()
