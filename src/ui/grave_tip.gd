class_name GraveTip
extends CanvasLayer
## El cartel de una tumba (paso 11.5·4c; docs/ALDEANOS.md 5.19): con el mouse quieto sobre una tumba
## de un cementerio, al lado del puntero, lo que dice su lápida ("Ilda Corvo · 71 años · de vejez").
## Sin ninguna herramienta activa (construir, cosechar, trazar un campo) ni el mouse sobre la interfaz;
## la fosa que se está cavando todavía no tiene lápida. Se mira cada CHECK_EVERY aunque el mouse esté
## quieto: la cámara se mueve sola con la rueda o con Q/E (el revisor: el cartel quedaba viejo).

const CHECK_EVERY: float = 0.12    ## s entre una mirada y otra (un rayo al suelo: no en cada cuadro)
const OFFSET := Vector2(18, 14)

var sites: Sites = null
var deaths: Deaths = null
var build_tool: BuildTool = null
var _panel: PanelContainer = null
var _label: Label = null
var _mouse := Vector2.INF       ## INF: el mouse está fuera de la ventana
var _t := 0.0

func setup(p_sites: Sites, p_deaths: Deaths, p_build: BuildTool) -> void:
	sites = p_sites
	deaths = p_deaths
	build_tool = p_build
	layer = 39
	_panel = PanelContainer.new()
	_panel.name = "CartelDeTumba"
	_panel.add_theme_stylebox_override("panel", UIStyle.parchment(6.0))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.add_theme_color_override("font_color", UIStyle.INK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_panel.visible = false
	add_child(_panel)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion: _mouse = event.position

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:   # el mouse salió de la ventana: ni cartel ni rayos
		_mouse = Vector2.INF
		if _panel: _panel.visible = false

func _process(delta: float) -> void:
	_t += delta
	if _t < CHECK_EVERY or _mouse == Vector2.INF: return
	_t = 0.0
	var quiet := not _tool_active() and get_viewport().gui_get_hovered_control() == null   # sobre un panel o con una herramienta, nada
	show_text(text_at(_ground(_mouse)) if quiet else "", _mouse)

## ¿Hay alguna herramienta activa? La de construir y las otras que ella conoce (cosechar, trazar un campo).
func _tool_active() -> bool:
	if build_tool == null: return false
	if build_tool.active: return true
	for t in build_tool.others:
		if t != null and "active" in t and bool(t.active): return true
	return false

## Lo que dice la tumba en el punto `at` del suelo (puro con los datos): "" si no hay una enterrada ahí.
func text_at(at: Vector3) -> String:
	if at == Vector3.INF or sites == null or deaths == null: return ""
	for s in sites.sites:
		if not bool(Sites.BUILDINGS[s.tipo].get("cementerio", false)) or String(s.estado) != "lista": continue
		if Vector2(s.pos.x - at.x, s.pos.z - at.z).length() > Sites.radius_of(s): continue
		var plot := Cemetery.plot_at(s, at)
		if plot < 0 or not (s.get("tumbas", {}) as Dictionary).has(plot): continue
		var rec := deaths.get_dead(int(s.tumbas[plot]))
		if not rec.is_empty() and int(rec.tumba) == plot: return Deaths.epitaph(rec)
	return ""

func show_text(text: String, at: Vector2) -> void:
	_panel.visible = text != ""
	if text == "": return
	_label.text = text
	_panel.reset_size()
	var view := _panel.get_viewport_rect().size
	_panel.position = (at + OFFSET).clamp(Vector2.ZERO, view - _panel.size)   # no se sale de la pantalla

func is_showing() -> bool:
	return _panel.visible

func _ground(at: Vector2) -> Vector3:
	if at == Vector2.INF: return Vector3.INF
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	var from := cam.project_ray_origin(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 2000.0)
	var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF
