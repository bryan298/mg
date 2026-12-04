extends SceneTree
## Cuadro por cuadro: Teodric camina 30 m en línea recta y la cámara lo sigue de costado, a la
## misma distancia. Si el cuerpo camina bien, queda siempre en el mismo lugar de la foto y solo
## se mueven las piernas; si la animación trae el avance de la cadera, se ve adelantarse y
## saltar para atrás en cada paso. Guarda 16 cuadros (uno cada 3 del juego) y mide cuánto se
## corre el cuerpo en la foto. Uso: … -s tools/sondas/sonda_cuadros.gd -- semilla=1234 nombre=antes
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var who = null
var frames := 0
var shots := 0
var tag := "cuadros"
var cam_node: Camera3D = null
var hips := []   ## la cadera dibujada, relativa a la persona, en cada captura

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("nombre="): tag = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 200000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			who = m.people.all()[1]   # Teodric
			var from: Vector3 = who.position
			m.people_sim.assign(who, [{"k": "ir", "x": from.x + 30.0, "z": from.z, "que": "camina derecho"}, {"k": "esperar", "s": 30.0, "que": "espera"}])
			m.camera_rig.set_process(false)
			cam_node = m.camera_rig.camera
			m.camera_rig.dof_enabled = false
			t0 = Time.get_ticks_msec()
			fase = 1
		1:
			_follow()
			if _wait(1500) or not who.walking: return false   # que arranque y tome ritmo
			frames = 0
			fase = 2
		2:
			_follow()
			frames += 1
			if frames % 3 == 0:
				RenderingServer.force_draw(true, 0.0)
				var img := root.get_viewport().get_texture().get_image()
				img.save_png(OUT + "%s_%02d.png" % [tag, shots])
				var body = m.people_view._near.get(who.id, {})
				if not body.is_empty():
					var sk: Skeleton3D = (body.node as Node).find_children("*", "Skeleton3D", true, false)[0]
					var hip_world: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorigHips")).origin
					hips.append(hip_world - Vector3(who.position.x, hip_world.y, who.position.z))
				shots += 1
				if shots >= 16:
					var fwd := 0.0
					var back := 0
					for i in range(1, hips.size()):
						var dx: float = hips[i].x - hips[i - 1].x
						fwd = maxf(fwd, absf(hips[i].x))
						if dx < -0.25: back += 1
					print("CUADROS %s: la cadera dibujada se aparta de la persona hasta %.2f m · saltos para atrás %d en %d capturas" % [tag, fwd, back, hips.size()])
					quit()
	return false

## La cámara de costado, siempre a la misma distancia de la persona.
func _follow() -> void:
	var y: float = t.get_height(who.position.x, who.position.z)
	var at := Vector3(who.position.x, y + 1.0, who.position.z)
	cam_node.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.2, 6.5)).looking_at(at)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
