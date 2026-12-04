extends SceneTree
## Las capas del suelo (fertilidad y agua de pozo) pintadas sobre el terreno: la isla
## entera desde arriba con cada capa, el campamento de cerca con cada capa y sin ninguna,
## y lo que cuesta (FPS en la vista del campamento, con la capa apagada y prendida).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var frames := 0
var t_fps := 0
var fps_off := 0.0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	print("FOTO ", n)
func _view(kind: int) -> void:
	RenderingServer.global_shader_parameter_set("global_soil_view", float(kind))
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1
## La isla entera desde muy arriba (la cámara RTS no sube tanto: se la deja quieta).
func _from_above() -> void:
	var w: float = t.world_size()
	m.camera_rig.set_process(false)
	var cam: Camera3D = m.camera_rig.camera
	cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(w * 0.5, 1150.0, w * 0.5 + 260.0)).looking_at(Vector3(w * 0.5, 0.0, w * 0.5 + 20.0))
	m.atmosphere.env.fog_enabled = false
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 240000: print("TIMEOUT"); quit(); return false
	m = current_scene
	if m == null or not "nav" in m or m.nav == null or m.nav.pending > 0 or m.nav.tiles == 0: return false
	t = root.get_node("/root/Game").terrain
	match fase:
		0:
			root.get_node("/root/Clock").running = false
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.camera_rig.dof_enabled = false
			var panel = m.get_node("PanelDePruebas")
			print("SUELO en el campamento: ", panel.soil_text(t, t.spawn))
			print("SUELO en el faro: ", panel.soil_text(t, t.landmarks["faro"]))
			_from_above()
			_view(1)
			_next()
		1:
			if _wait(2500): return false
			_shot("suelo_01_isla_fertilidad.png")
			_view(2)
			_next()
		2:
			if _wait(1200): return false
			_shot("suelo_02_isla_agua.png")
			m.atmosphere.env.fog_enabled = true
			m.camera_rig.set_process(true)
			m.camera_rig.yaw = 0.6
			m.camera_rig.focus(t.spawn, 120.0)
			_view(1)
			_next()
		3:
			if _wait(2000): return false
			_shot("suelo_03_campamento_fertilidad.png")
			_view(2)
			_next()
		4:
			if _wait(1200): return false
			_shot("suelo_04_campamento_agua.png")
			_view(0)
			_next()
		5:
			if _wait(1200): return false
			_shot("suelo_05_campamento_sin_capa.png")
			m.camera_rig.dof_enabled = true
			m.camera_rig.focus(t.spawn, 55.0)
			_next()
		6, 7:
			# FPS en 2 s, primero sin capa y después con la fertilidad
			if _wait(1500):
				frames = 0
				t_fps = Time.get_ticks_msec()
				return false
			frames += 1
			var now := Time.get_ticks_msec()
			if now - t_fps < 2000: return false
			var fps := frames * 1000.0 / float(now - t_fps)
			if fase == 6:
				fps_off = fps
				print("RENDIMIENTO sin capa %.1f FPS" % fps)
				_view(1)
				_next()
			else:
				print("RENDIMIENTO con la fertilidad %.1f FPS (sin capa %.1f)" % [fps, fps_off])
				_view(0)
				quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
