extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las escenas de los GIF de Gemini, en el juego (10-dic, lote 2; docs/CONTRATO_GEMINI.md): los mismos aldeanos en las
## mismas posiciones y giros, con la misma animación en la misma fase y su herramienta puesta por ToolHold (la regla de
## ToolGrips), y una cámara como la suya. Saca los cuadros que se piden de cada escena para ponerlos al lado de los suyos
## (scratch/lotes_pro/aldeanos/gifs_v6_tools_frames/<escena>/f_NNN.png). Una entrega nueva de Gemini es una fila de SCENES.
## Las posiciones de Blender (x, y, z) van al juego como (x, z, −y); el giro rot_z, igual, alrededor de la vertical.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_gemini.gd -- [escena=v6_campo] [cuadros=0,4,7,10]
var OUT: String = _fotos() + "/salmar_sondas/reinicio/gemini/"

## Cada escena: sus aldeanos [modelo, animación, herramienta, x, y, rot_z, vueltas por GIF] (la fase de la animación en el
## cuadro k de n es (vueltas · k / n) mod 1), la cámara [posición, a dónde mira] en metros de Blender y cuántos cuadros
## tiene el GIF. Copiado de render_aldeanos_v6_tools_gifs.py.
const SCENES := {
	"v6_campo": {"n": 28, "cam": [Vector3(0.0, -7.10, 1.78), Vector3(0.0, 0.0, 0.80)], "who": [
		["aldeano_bloques", "cavar", "azada", -2.24, 0.0, 42.0, 2.0],
		["aldeana_bloques", "sembrar", "bolsa_semillas", -0.75, 0.0, 32.0, 2.0],
		["aldeano_bloques", "cosechar", "hoz", 0.75, 0.0, -36.0, 2.0],
		["aldeana_bloques", "arrancar", "nabo", 2.24, 0.0, -42.0, 2.0]]},
	"v6_oficios_mesa": {"n": 32, "cam": [Vector3(0.0, -7.15, 1.78), Vector3(0.0, 0.0, 0.82)], "who": [
		["aldeana_bloques", "curar", "venda", -2.24, 0.05, 34.0, 1.0],
		["aldeano_bloques", "mesa_trabajo", "cuchillo", -0.75, 0.05, 30.0, 1.0],
		["aldeano_bloques", "Building_6", "martillo", 0.75, 0.05, -32.0, 2.0],
		["aldeano_bloques", "talar", "hacha", 2.24, 0.05, -42.0, 2.0]]},
	"v6_pesca_rutina": {"n": 32, "cam": [Vector3(0.0, -7.25, 1.82), Vector3(0.0, 0.0, 0.82)], "who": [
		["aldeano_bloques", "pescar", "caña", -2.24, 0.0, 40.0, 1.0],
		["aldeano_bloques", "rastrillar", "rastrillo", -0.75, 0.0, 38.0, 2.0],
		["aldeana_nino_bloques", "comer", "manzana", 0.75, 0.0, -26.0, 2.0],
		["aldeano_bloques", "Take_2", "", 2.24, 0.0, -38.0, 1.0]]},
	# Sin herramientas (render_aldeanos_v6_gifs.py; sus cuadros, en gifs_v6_frames): el cuerpo entero
	"v6_descanso_suelo": {"n": 32, "cam": [Vector3(0.0, -7.15, 1.78), Vector3(0.0, 0.0, 0.72)], "who": [
		["aldeana_bloques", "Idle_3", "", -2.22, 0.0, 24.0, 1.0],
		["aldeano_bloques", "calentarse", "", -0.78, 0.05, 26.0, 1.0],
		["aldeano_anciano_bloques", "sentado", "", 0.72, 0.05, -26.0, 1.0],
		["aldeano_bloques", "dormir", "", 2.22, -0.02, -28.0, 1.0]]},
	"v6_heridos_muerte_duelo": {"n": 32, "cam": [Vector3(0.02, -7.25, 1.82), Vector3(0.02, 0.0, 0.76)], "who": [
		["aldeano_bloques", "caido", "", -2.25, 0.0, 32.0, 1.0],
		["aldeano_bloques", "caminar_cargado", "", -0.65, 0.05, -26.0, 2.0],
		["aldeano_bloques", "cargado_herido", "", -0.65, 0.05, 64.0, 2.0, 1.25],   # al hombro: Gemini lo apoya en el cuello del otro
		["aldeano_bloques", "Dead_1", "", 0.88, 0.0, -38.0, 1.0],
		["aldeana_bloques", "duelo", "", 2.28, 0.02, -42.0, 1.0]]},
	"v6_combate_caza": {"n": 28, "cam": [Vector3(0.05, -6.55, 1.68), Vector3(0.05, 0.0, 0.85)], "who": [
		["aldeano_bloques", "tajo", "espada", -1.85, 0.0, 42.0, 2.0],
		["aldeano_bloques", "estocada", "lanza", -0.15, 0.0, 38.0, 2.0],
		["aldeana_bloques", "shot_arrow", "", 2.02, 0.0, -62.0, 1.0]]},
}
const LENS_HFOV: float = 42.7   ## la lente de 46 mm de Gemini (sensor de 36 mm): el ángulo horizontal

var fase := 0
var t0 := 0
var m = null
var t = null
var base := Vector3.INF
var only := ""
var frames: Array = [0, 4, 7, 10]
var queue: Array = []      ## [escena, cuadro]
var bodies: Array = []     ## [nodo, AnimationPlayer, animación, vueltas]
var cam: Camera3D = null
var fails := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("escena="): only = a.get_slice("=", 1)
		if a.begins_with("cuadros="): frames = Array(a.get_slice("=", 1).split(",")).map(func(x): return int(x))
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

static func _b2g(v: Vector3) -> Vector3: return Vector3(v.x, v.z, -v.y)

## Arma la escena: los aldeanos con su animación quieta (la fase la pone cada cuadro) y su herramienta, y la cámara.
func _build(name: String) -> void:
	for b in bodies: (b[0] as Node).queue_free()
	bodies.clear()
	var sc: Dictionary = SCENES[name]
	for w in sc.who:
		var node: Node3D = (load("res://assets/characters/%s.glb" % w[0]) as PackedScene).instantiate()
		m.add_child(node)
		var at: Vector3 = base + _b2g(Vector3(float(w[3]), float(w[4]), 0.0))
		at.y = t.ground_height(at.x, at.z) + (float(w[7]) if w.size() > 7 else 0.0)   # el octavo: la altura (el herido al hombro)
		node.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[5]))).scaled(Vector3.ONE * 0.88), at)
		var ap: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
		_check("%s trae %s" % [w[0], w[1]], ap.has_animation(String(w[1])))
		if ap.has_animation(String(w[1])):
			ap.play(String(w[1]))
			ap.speed_scale = 0.0
		var sks: Array = node.find_children("*", "Skeleton3D", true, false)
		if String(w[2]) != "" and not sks.is_empty():
			var hold = load("res://src/people/tool_hold.gd").new()
			hold.anim = ap
			hold.body_scale = 0.88
			hold.kind = String(w[2])
			(sks[0] as Skeleton3D).add_child(hold)
		bodies.append([node, ap, String(w[1]), float(w[6])])
	cam.global_position = base + _b2g(sc.cam[0])
	cam.look_at(base + _b2g(sc.cam[1]), Vector3.UP)

## Pone a cada uno en la fase del cuadro k de n.
func _pose(k: int, n: int) -> void:
	for b in bodies:
		var ap: AnimationPlayer = b[1]
		if not ap.has_animation(String(b[2])): continue
		var ph := fposmod(float(b[3]) * float(k) / float(n), 1.0)
		ap.seek(ph * ap.get_animation(String(b[2])).length, true)

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.people_view.visible = false   # la gente del juego, fuera de la foto
			base = t.spawn + Vector3(-18, 0, 26)
			cam = Camera3D.new()
			m.add_child(cam)
			cam.keep_aspect = Camera3D.KEEP_WIDTH
			cam.fov = LENS_HFOV
			cam.current = true
			for name in SCENES:
				if only != "" and name != only: continue
				for k in frames: queue.append([name, int(k)])
			_next()
		1:
			if queue.is_empty():
				print("SONDA_GEMINI ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit(0 if fails == 0 else 1)
				return false
			var q: Array = queue[0]
			if bodies.is_empty() or String(bodies[0][0].get_meta("escena", "")) != String(q[0]):
				_build(String(q[0]))
				bodies[0][0].set_meta("escena", String(q[0]))
			_pose(int(q[1]), int(SCENES[String(q[0])].n))
			_next()
		2:
			if _wait(250): return false   # que el esqueleto tome la pose y ToolHold ponga la herramienta
			var q: Array = queue.pop_front()
			_shot("%s_f%03d.png" % [q[0], int(q[1])])
			fase = 1
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
