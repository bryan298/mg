extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La interfaz de la siembra en el juego (siembra, parte 3: docs/referencias/fase11/siembra_6_interfaz.jpg):
## el panel de la granja (semillas, gavillas, trazar un campo), la herramienta de trazar de cuatro
## esquinas (docs/SIEMBRA.md, sección 8: el frente, el paralelogramo hacia el mouse, la figura con sus
## esquinas para arrastrar, verde con la fertilidad pintada, roja si una esquina queda hacia adentro, en
## el agua o lejos de una granja, la esquina que se pega a otro campo, el clic derecho que borra la
## última), un campo torcido trazado de verdad, el panel del campo (rotación, línea del año,
## fertilidad, rinde con su porqué, prioridad, "Cosechar ya") y los avisos con sus íconos.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_campo_ui.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/campo_ui/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var farm := -1
var field := -1
var quad: Array = []
var zoom0 := 0.0

## Un trapecio torcido (las esquinas alrededor del centro, el frente primero).
const QUAD := [Vector2(-14, -11), Vector2(13, -14), Vector2(15, 12), Vector2(-11, 13)]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = center + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Un lugar donde la herramienta deja trazar el trapecio torcido, cerca de la granja: sus esquinas.
func _quad_spot(near: Vector3) -> Array:
	for ring in range(14, 44, 2):
		for k in 32:
			var q := near + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * float(ring)
			var pts: Array = QUAD.map(func(v): return q + Vector3(v.x, 0.0, v.y))
			if m.field_tool.check_quad(pts) == "": return pts
	return []

func _center(pts: Array) -> Vector3:
	var c := Vector3.ZERO
	for p in pts: c += Vector3(p)
	return c / 4.0

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "field_tool" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.0)
			var q := _spot("granja", t.spawn, 30, 120)
			_check("hay lugar para una granja", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "granja"
			farm = m.build_tool.place_at(q)
			var s = m.sites.get_site(farm)
			s.llego = m.sites.BUILDINGS["granja"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["granja"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(farm)
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == farm and m.stocks.piles[i].tipo == "gavilla":
					m.stocks.piles[i].n = 12
					m.stocks.changed.emit(i)
			m.site_card.select(farm)
			_focus_on(q, 20.0)
			_next()
		1:
			if _wait(2000): return false
			var box = m.site_card._farm_box
			_check("el panel de la granja muestra las semillas", box.visible and m.site_card._seed_n.size() == 4, "visible %s, filas %d" % [str(box.visible), m.site_card._seed_n.size()])
			_check("y las gavillas que esperan la era", m.site_card._sheaf_n.text == "12", m.site_card._sheaf_n.text)
			_check("sin campos invita a trazar uno", "Sin campos" in m.site_card._zone_text.text, m.site_card._zone_text.text)
			_shot("ui_01_granja.png")
			# El botón: cierra el panel y prende la herramienta
			var btn: Button = m.site_card._farm_box.find_child("TrazarCampo", true, false)
			btn.pressed.emit()
			_check("el botón prende la herramienta de trazar", m.field_tool.active and m.site_card.selected == -1)   # cerrada: la ficha se esfuma 0,1 s (10-dic), el estado cambia en el acto
			_check("y la ayuda pide la primera esquina del frente", "primera esquina del frente" in m.field_tool._hint.text, m.field_tool._hint.text)
			quad = _quad_spot(q_of_farm())
			_check("hay lugar para un campo torcido", not quad.is_empty())
			# Dos esquinas (el frente) y el mouse hacia adentro: el paralelogramo
			m.field_tool.mark(quad[0])
			m.field_tool.mark(quad[1])
			m.field_tool.aim = quad[2]
			_focus_on(_center(quad), 50.0)
			_next()
		2:
			if _wait(1800): return false
			var p: Array = m.field_tool.plan
			_check("con dos esquinas se ve el paralelogramo hacia el mouse", p.size() == 4 and Vector3(p[3]).distance_to(Vector3(quad[0]) + Vector3(quad[2]) - Vector3(quad[1])) < 0.01, str(p.size()))
			_check("y pide la tercera", "tercera esquina" in m.field_tool._hint.text, m.field_tool._hint.text)
			_shot("ui_02a_dos_esquinas.png")
			m.field_tool.mark(quad[2])
			m.field_tool.mark(quad[3])
			_next()
		3:
			if _wait(1800): return false
			var p: Array = m.field_tool.plan
			_check("con las cuatro queda la figura para ajustar", m.field_tool.pts.size() == 4 and p.size() == 4)
			_check("verde donde se puede", m.field_tool.valid, m.field_tool.why_not)
			_check("dice las celdas en el medio", m.field_tool._size.visible and m.field_tool._size.text.ends_with("celdas"), m.field_tool._size.text)
			_check("las cuatro esquinas se ven para arrastrarlas", m.field_tool._handles.multimesh.visible_instance_count == 4)
			_check("y la ayuda dice cómo trazarlo", "Enter o clic adentro" in m.field_tool._hint.text, m.field_tool._hint.text)
			_shot("ui_02_trazar_bien.png")
			# Una esquina arrastrada hacia adentro: rojo y dice por qué
			m.field_tool.pts[2] = _center(quad).lerp(quad[0], 0.5)   # pasada la diagonal: la esquina queda hacia adentro
			m.field_tool._key = ""
			_next()
		4:
			if _wait(1500): return false
			_check("una esquina hacia adentro sale roja y dice por qué", not m.field_tool.valid and "hacia adentro" in m.field_tool.why_not, m.field_tool.why_not)
			_shot("ui_02b_esquina_adentro.png")
			m.field_tool.pts[2] = quad[2]
			m.field_tool._key = ""
			# Contra el agua: no se traza y dice por qué
			var wet := Vector3.INF
			for r in range(10, 400, 4):
				for k in 24:
					var w: Vector3 = q_of_farm() + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * float(r)
					if t.is_water(w.x, w.z):
						wet = w
						break
				if wet != Vector3.INF: break
			var wet_quad: Array = QUAD.map(func(v): return wet + Vector3(v.x, 0.0, v.y))
			var why_wet: String = m.field_tool.check_quad(wet_quad)
			_check("contra el agua no se traza y dice por qué", why_wet != "", why_wet)
			# La rueda sigue haciendo zoom con la herramienta prendida (el revisor)
			zoom0 = m.camera_rig.target_zoom
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
			ev.pressed = true
			ev.position = Vector2(800, 450)
			Input.parse_input_event(ev)
			_next()
		5:
			if _wait(1500): return false
			_check("con la herramienta prendida, la rueda aleja la cámara", m.camera_rig.target_zoom > zoom0 + 0.01, "%.1f → %.1f" % [zoom0, m.camera_rig.target_zoom])
			# Sobre una mata de bayas tampoco (el revisor: quedaban entre los surcos)
			var bush := Vector3.INF
			for i in m.harvest.nodes.size():
				if m.harvest.nodes[i].tipo == "bayas" and not m.harvest.gone.has(i) and Vector2(m.harvest.nodes[i].pos.x - q_of_farm().x, m.harvest.nodes[i].pos.z - q_of_farm().z).length() < 40.0:
					bush = m.harvest.nodes[i].pos
					break
			if bush != Vector3.INF:
				var whyb: String = m.field_tool.check(bush, 3, 3)
				_check("encima de una mata de bayas no se traza", whyb != "", whyb)
			# Lejos de la granja: tampoco
			var why: String = m.field_tool.check(q_of_farm() + Vector3(120, 0, 0), 6, 6)
			_check("lejos de una granja no se puede", why != "", why)
			# El clic derecho borra la última esquina; se la vuelve a poner y se traza con Enter
			var rc := InputEventMouseButton.new()
			rc.button_index = MOUSE_BUTTON_RIGHT
			rc.pressed = true
			m.field_tool._handle = 3   # arrastrando la cuarta esquina, el clic derecho la suelta y no la borra (el revisor)
			m.field_tool._unhandled_input(rc)
			_check("clic derecho mientras se arrastra una esquina: la suelta y no la borra", m.field_tool._handle == -1 and m.field_tool.pts.size() == 4, "%d esquinas" % m.field_tool.pts.size())
			m.field_tool._unhandled_input(rc)
			_check("el clic derecho borra la última esquina", m.field_tool.pts.size() == 3 and m.field_tool.active, "%d" % m.field_tool.pts.size())
			m.field_tool.mark(quad[3])
			var enter := InputEventKey.new()
			enter.keycode = KEY_ENTER
			enter.pressed = true
			m.field_tool._unhandled_input(enter)
			field = int(m.fields.fields[m.fields.fields.size() - 1].id) if not m.fields.fields.is_empty() else -1
			_check("Enter traza el campo y apaga la herramienta", field >= 0 and not m.field_tool.active, m.field_tool.why_not)
			# Una esquina nueva cerca de la del campo se pega a ella
			m.field_tool.set_active(true)
			var corner: Vector3 = m.fields.get_field(field).pts[1]
			m.field_tool.mark(corner + Vector3(1.6, 0, -1.2))
			var stuck: Vector3 = m.field_tool.pts[0]
			_check("una esquina cerca de otro campo se pega a la suya", Vector2(stuck.x - corner.x, stuck.z - corner.z).length() < 0.01, "%.2f m" % Vector2(stuck.x - corner.x, stuck.z - corner.z).length())
			m.field_tool.set_active(false)
			# El panel del campo: nabos creciendo, que ya se sembraron el año anterior (cansancio)
			var f: Dictionary = m.fields.get_field(field)
			f.crop = "nabo"; f.stage = "creciendo"; f.grown = 3.0; f.health = 0.8; f.history = ["nabo"]
			m.fields.changed.emit(field)
			m.field_card.select(field)
			_focus_on(Vector3(f.pos), 40.0)
			_next()
		6:
			if _wait(2000): return false
			var fc = m.field_card
			_check("el panel del campo se abre", fc._panel.visible)
			_check("con su nombre", fc._name.text == "Campo de nabos", fc._name.text)
			_check("lo previsto con su porqué", fc._yield.text.begins_with("Previsto") and fc._reasons.get_child_count() >= 2, "%s · %d razones" % [fc._yield.text, fc._reasons.get_child_count()])
			_check("y qué está pasando", "Creciendo" in fc._status.text, fc._status.text)
			_check("se puede cosechar ya", not fc._now_btn.disabled, fc._now_btn.tooltip_text)
			_check("el año en marcha no se cambia", fc._slots[0].disabled and not fc._slots[1].disabled)
			var lit: Color = (fc._slots[0].get_theme_stylebox("disabled") as StyleBoxFlat).border_color
			var dim: Color = (fc._slots[1].get_theme_stylebox("normal") as StyleBoxFlat).border_color
			_check("y se ve resaltado aunque esté deshabilitado", lit != dim, "%s / %s" % [str(lit), str(dim)])
			_shot("ui_04_panel_campo.png")
			# El año que viene, de habas a trigo; la prioridad; cosechar ya
			fc._change(1)
			fc._change(1)
			var f: Dictionary = m.fields.get_field(field)
			_check("el medallón cambia el cultivo del año siguiente", String(f.plan[1]) == "lino", str(f.plan))
			fc._prio.toggled.emit(true)
			_check("la prioridad queda", int(f.prioridad) == 1)
			fc._now_btn.pressed.emit()
			_check("cosechar ya lo da por maduro", String(f.stage) == "maduro" and float(f.get("early", 1.0)) < 1.0, "%s, %.2f" % [f.stage, float(f.get("early", 1.0))])
			_next()
		7:
			if _wait(1200): return false
			_shot("ui_05_panel_cosechar_ya.png")
			m.field_card.close()
			# Los avisos de la siembra, con sus íconos
			var ev = root.get_node("/root/Events")
			ev.say("Mañana entra el invierno: habas sin cosechar se van a helar.", "warning")
			ev.say("Falta semilla de nabos para sembrar: hay 2 de 7. Se aparta una parte de cada cosecha.", "warning")
			ev.say("No llegan al campo (cerca de 120, 80): queda de lado un rato.", "warning")
			var icons: Array = []
			for txt in ["Mañana entra el invierno: habas sin cosechar se van a helar.", "Falta semilla de nabos", "No llegan al campo (cerca de 1, 2)"]:
				icons.append(m.notices.icon_for(txt, "warning").get_file())
			_check("cada aviso con su ícono", icons == ["icon_frost_leaf_resource.png", "icon_seed_bag_resource.png", "icon_plowed_resource.png"], str(icons))
			_next()
		8:
			if _wait(1500): return false
			_shot("ui_06_avisos.png")
			print("SONDA_CAMPO_UI ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

func q_of_farm() -> Vector3:
	return m.sites.get_site(farm).pos

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
