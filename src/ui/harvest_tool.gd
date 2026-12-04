class_name HarvestTool
extends CanvasLayer
## La herramienta Cosechar (paso 9.1 de docs/ALDEANOS.md, 5.2), como la de Farthest Frontier:
## el botón o la tecla H la prende; se arrastra un recuadro sobre árboles, rocas y matas de bayas
## y quedan marcadas (Mayús desmarca); un clic solo marca lo que está debajo. Clic derecho o
## Esc la apagan. Los peones libres van solos a lo marcado (Decider "cosechar").
## También dibuja el ícono sobre cada cosa marcada (un MultiMesh con harvest_mark.gdshader).

const MAX_DIST: float = 320.0      ## más lejos que esto de la cámara no se marca (no se ve)
const CLICK_PX: float = 18.0       ## un clic sin arrastrar marca lo que está a esto

var harvest: Harvest = null
var terrain: TerrainData = null
var active := false
var _button: Button = null
var _hint: Label = null
var _box: Panel = null
var _drag_from := Vector2.INF
var _marks: MultiMeshInstance3D = null
var _dirty := true
var others: Array = []             ## las otras herramientas (se apagan al prender esta)

func setup(p_harvest: Harvest, p_terrain: TerrainData, world: Node3D) -> void:
	harvest = p_harvest
	terrain = p_terrain
	layer = 41
	_build()
	_marks = MultiMeshInstance3D.new()
	_marks.name = "IconosCosecha"
	var quad := QuadMesh.new()   # arriba el medallón, abajo la línea de puntos (harvest_mark.gdshader)
	quad.size = Vector2(1.0, 2.4)
	quad.center_offset = Vector3(0.0, -0.7, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://src/ui/harvest_mark.gdshader")
	for e in [["tex_tree", "pine"], ["tex_rock", "stone"], ["tex_berry", "berries"]]:
		var path := Toolbar.ICONS % e[1]
		if ResourceLoader.exists(path): mat.set_shader_parameter(e[0], load(path))
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 64
	mm.visible_instance_count = 0
	_marks.multimesh = mm
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w := terrain.world_size() if terrain else 2000.0
	_marks.custom_aabb = AABB(Vector3(-10, -50, -10), Vector3(w + 20, 200, w + 20))
	world.add_child(_marks)
	harvest.changed.connect(func(_id: int): _dirty = true)

func set_active(on: bool) -> void:
	active = on
	if on:
		for t in others:
			if t.get("active"): t.set_active(false)
	if _button: _button.set_pressed_no_signal(on)
	_hint.visible = on
	_box.visible = false
	_drag_from = Vector2.INF

## Marca o desmarca lo que hay en el recuadro (o, si es un clic, lo que está debajo). Devuelve
## cuántas cambiaron. Lo usan el mouse y las sondas.
func apply_rect(a: Vector2, b: Vector2, unmark: bool) -> int:
	var rect := Rect2(a, Vector2.ZERO).expand(b)
	if rect.size.length() < 6.0: rect = rect.grow(CLICK_PX)
	return harvest.mark(harvest.in_rect(rect, _project), not unmark)

func _project(pos: Vector3) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector2.INF
	var p := Vector3(pos.x, (terrain.ground_height(pos.x, pos.z) if terrain else pos.y) + 0.8, pos.z)
	if cam.is_position_behind(p) or cam.global_position.distance_to(p) > MAX_DIST: return Vector2.INF
	return cam.unproject_position(p)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			set_active(not active)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and active:
			set_active(false)
			get_viewport().set_input_as_handled()
		return
	if not active: return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			set_active(false)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_drag_from = event.position
			elif _drag_from != Vector2.INF:
				var n := apply_rect(_drag_from, event.position, event.shift_pressed)
				if n > 0: Events.say("%s %d." % ["Desmarcadas" if event.shift_pressed else "Marcadas para cosechar", n], "info")
				_drag_from = Vector2.INF
				_box.visible = false
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_from != Vector2.INF:
		var r := Rect2(_drag_from, Vector2.ZERO).expand(event.position)
		_box.position = r.position
		_box.size = r.size
		_box.visible = r.size.length() > 6.0

func _process(_delta: float) -> void:
	if active: _hint.text = "Cosechar: arrastrá sobre árboles, rocas o matas de bayas · Mayús desmarca · clic derecho sale · %d marcadas" % harvest.marked.size()
	if not _dirty or harvest == null: return
	_dirty = false
	var mm := _marks.multimesh
	var n := harvest.marked.size()
	if mm.instance_count < n: mm.instance_count = ((n + 63) / 64) * 64
	var i := 0
	for id in harvest.marked:
		var node: Dictionary = harvest.nodes[id]
		var pos: Vector3 = node.pos
		var lift: float = {"arbol": 4.2, "roca": 2.4 + float(node.r), "bayas": 2.4}[node.tipo]   # la línea baja hasta lo marcado
		var y := (terrain.ground_height(pos.x, pos.z) if terrain else pos.y) + lift
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(pos.x, y, pos.z)))
		mm.set_instance_custom_data(i, Color({"arbol": 0.0, "roca": 1.0, "bayas": 2.0}[node.tipo], 0, 0, 0))
		i += 1
	mm.visible_instance_count = n

func _build() -> void:
	# El botón lo pone la barra de herramientas (Toolbar); acá, la ayuda y el recuadro
	_hint = Label.new()
	_hint.name = "AyudaCosechar"
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.offset_left = -360.0
	_hint.offset_right = 360.0
	_hint.offset_top = TopBar.BAR_H + 18.0   # debajo de la barra de arriba (la tapaba: el revisor, 8.2)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", VillagerCard.INK)
	var hb := StyleBoxFlat.new()
	hb.bg_color = VillagerCard.PAPER
	hb.border_color = VillagerCard.WOOD
	hb.set_border_width_all(2)
	hb.set_corner_radius_all(4)
	hb.set_content_margin_all(8)
	_hint.add_theme_stylebox_override("normal", hb)
	_hint.visible = false
	add_child(_hint)
	_box = Panel.new()
	_box.name = "Recuadro"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(1.0, 0.85, 0.45, 0.12)
	bs.border_color = Color(1.0, 0.85, 0.45, 0.9)
	bs.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", bs)
	_box.visible = false
	add_child(_box)
