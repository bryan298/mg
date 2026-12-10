extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La carta del aldeano (paso 8.1): un clic de verdad (Input.parse_input_event) sobre alguien la
## abre con su anillo; dice quién es, cómo está, qué hace y por qué; "Seguir" lleva la cámara
## con él; moverse con el teclado corta el seguimiento; un clic en el vacío la cierra.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_carta.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/campamento/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var card = null
var who = null
var fails := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	var u := e.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _screen_of(p) -> Vector2:
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	return cam.unproject_position(Vector3(p.position.x, t.ground_height(p.position.x, p.position.z) + 0.9, p.position.z))

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "villager_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = true
			clock.hour = 10.0
			m.weather.force_now("despejado")
			card = m.villager_card
			m.camera_rig.yaw = 0.9
			m.camera_rig.focus(t.spawn, 22.0)
			_next()
		1:
			if _wait(6000): return false   # que salgan a hacer sus cosas
			who = m.people.all()[0]
			_click(_screen_of(who))
			_next()
		2:
			if _wait(600): return false
			_check("el clic elige a quien está debajo", card.selected == who.id, "%d" % card.selected)
			_check("con su anillo", card._ring.visible)
			_check("la carta dice quién es", card._name.text == who.name and "años" in card._who.text, card._who.text)
			_check("qué hace y por qué", card._doing.text.begins_with("Ahora: ") and card._why.text.length() > 12, card._doing.text + " | " + card._why.text)
			print("CARTA ", card._name.text, " · ", card._who.text, " · ", card._doing.text, " · ", card._why.text, " · ", card._ate.text)
			_shot("carta_01.png")
			card._follow.button_pressed = true   # "Seguir"
			clock.set_speed(3.0)
			_next()
		3:
			if _wait(5000): return false
			var c: Vector3 = m.camera_rig.position
			var d := Vector2(c.x, c.z).distance_to(Vector2(who.position.x, who.position.z))
			_check("la cámara lo sigue", d < 4.5, "%.1f m" % d)   # a ×3 la cámara suavizada va 3 a 3,5 m detrás del que camina, según los cuadros (10-dic: fallaba igual en cf009f7); sin seguir serían decenas
			_shot("carta_02_sigue.png")
			Input.action_press("camera_forward")   # moverse con el teclado corta el seguimiento
			_next()
		4:
			if _wait(400): return false
			Input.action_release("camera_forward")
			_check("el teclado corta el seguimiento", not m.camera_rig.follow.is_valid() and not card._follow.button_pressed)
			clock.set_speed(1.0)
			# Un clic lejos de todos la cierra
			var far := Vector2(800, 140)   # lejos de todos y fuera de la barra de arriba
			_click(far)
			_next()
		5:
			if _wait(400): return false
			_check("un clic en el vacío la cierra", card.selected == -1 and not card._panel.visible and not card._ring.visible)
			print("CARTA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
