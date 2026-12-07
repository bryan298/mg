extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El buey de cerca, en el juego (el pulido del buey): el modelo con la luz del juego y una tira de cuadros de
## cada animación. Pone en el pasto, lejos del campamento, un buey por animación en fila (quieto, caminar,
## pastar, rumiar, echarse, echado, levantarse); la cámara va a cada uno y saca 8 fotos a lo largo de su
## animación (tira_<animación>_<n>.png). Y fotos de cerca, de tres cuartos y echado, para comparar con la
## referencia (docs/referencias/fase10/logistica_1_bueyes.jpg, panel 1).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_buey_anim.gd -- semilla=1234
## Fotos en /tmp/salmar_sondas/reinicio/buey_anim/ (juntar: tools/sondas/hoja.py).
var OUT: String = _fotos() + "/salmar_sondas/reinicio/buey_anim/"
const ANIMS := ["quieto", "caminar", "pastar", "rumiar", "echarse", "echado", "levantarse"]
const STEPS := 8
var fase := 0
var t0 := 0
var m = null
var t = null
var oxen: Array = []     ## [{node, ap, anim}]
var k := 0
var fails := 0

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

## Un lugar parejo y seco a unos metros del campamento, para la fila.
func _spot(from: Vector3) -> Vector3:
	for r in range(28, 90, 3):
		for a in 24:
			var p: Vector3 = from + Vector3(cos(a * TAU / 24.0), 0, sin(a * TAU / 24.0)) * float(r)
			var ok := true
			for i in ANIMS.size():
				var q := p + Vector3(float(i) * 4.0, 0, 0)
				if t.is_water(q.x, q.z) or t.slope_deg(q.x, q.z) > 6.0 or t.layer_at("forest", q.x, q.z) > 0.1: ok = false
			if ok: return p
	return from + Vector3(20, 0, 0)

func _pose(frac: float) -> void:
	for o in oxen:
		var ap: AnimationPlayer = o.ap
		var len := ap.get_animation(o.anim).length
		ap.seek(frac * len, true)

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "oxen_view" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			root.get_node("/root/Clock").hour = 10.5
			m.weather.force_now("despejado")
			var at := _spot(t.spawn)
			for i in ANIMS.size():
				var n: Node3D = (load("res://assets/animals/buey.glb") as PackedScene).instantiate()
				m.add_child(n)
				var p := at + Vector3(float(i) * 4.0, 0, 0)
				n.position = Vector3(p.x, t.ground_height(p.x, p.z), p.z)
				n.rotation.y = -PI / 2.0   # de costado a la cámara
				var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				ap.play(ANIMS[i])
				oxen.append({"node": n, "ap": ap, "anim": ANIMS[i]})
			_check("el modelo tiene las siete", ANIMS.all(func(a): return oxen[0].ap.has_animation(a)), str(oxen[0].ap.get_animation_list()))
			m.camera_rig.yaw = 0.35
			_next()
		1:
			# La cámara en el buey de la animación que toca (la primera foto de cada una espera que llegue)
			var i := k / STEPS
			m.camera_rig.focus(oxen[i].node.position + Vector3(0, 0.55, 0), 6.5)
			if k % STEPS == 0 and _wait(900): return false
			_pose(float(k % STEPS) / float(STEPS - 1))
			_next()
		2:
			if _wait(120): return false
			_shot("tira_%s_%02d.png" % [ANIMS[k / STEPS], k % STEPS])
			k += 1
			fase = 1 if k < STEPS * ANIMS.size() else 3
			t0 = Reloj.ms()
		3:
			# De cerca, de tres cuartos (el panel 1 de la referencia)
			_pose(0.0)
			m.camera_rig.yaw = 0.75
			m.camera_rig.focus(oxen[0].node.position + Vector3(0, 0.7, 0), 5.0)
			_next()
		4:
			if _wait(1200): return false
			_shot("buey_cerca.png")
			m.camera_rig.yaw = -0.6
			m.camera_rig.focus(oxen[5].node.position + Vector3(0, 0.4, 0), 5.5)
			_pose(0.3)
			_next()
		5:
			if _wait(1200): return false
			_shot("buey_echado_cerca.png")
			# Para comparar con la referencia: el de "quieto", de costado (la derecha a la cámara) y de tres
			# cuartos de adelante a la derecha, como el panel 1
			_pose(0.0)
			(oxen[0].node as Node3D).rotation.y = PI / 2.0
			m.camera_rig.yaw = 0.0
			m.camera_rig.focus(oxen[0].node.position + Vector3(0, 0.75, 0), 4.6)
			_next()
		6:
			if _wait(1200): return false
			_shot("comparar_lado_juego.png")
			(oxen[0].node as Node3D).rotation.y = 0.96
			_next()
		7:
			if _wait(400): return false
			_shot("comparar_34_juego.png")
			print("SONDA_BUEY_ANIM ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
