extends SceneTree
## Rendimiento a ×1 en vistas fijas: promedio de FPS en 2 s con todo puesto y apagando
## de a una cosa (pasto, vegetación, agua, SSAO, profundidad de campo, sombras,
## terreno liso), para saber qué cuesta cuánto.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var fase := 0
var t0 := 0
var frames := 0
var t_start := 0
var tests: Array = []
var ti := 0
var view := 0
var views: Array = []
var m = null
func _initialize() -> void:
	change_scene_to_file("res://src/main/main.tscn")
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() > 400000: print("TIMEOUT"); quit(); return false
	m = current_scene
	if m == null or not "nav" in m or m.nav == null or m.nav.pending > 0 or m.nav.tiles == 0: return false
	var t = root.get_node("/root/Game").terrain
	if fase == 0:
		root.get_node("/root/Clock").running = false
		m.atmosphere.apply_hour(10.0)
		views = [[t.spawn, 55.0, 0.6, "campamento"], [t.spawn, 20.0, 2.2, "cerca"], [t.landmarks["faro"], 90.0, 1.0, "faro_lejos"]]
		tests = ["todo", "sin_pasto", "sin_vegetacion", "sin_agua", "sin_ssao", "sin_dof", "sin_sombras", "terreno_simple"]
		if "calidades" in OS.get_cmdline_user_args():   # las calidades de los ajustes gráficos (sin guardarlas)
			tests = ["calidad_alta", "calidad_media", "calidad_baja", "tope_60"]
		_set_view(0)
		fase = 1
		t0 = Time.get_ticks_msec()
		return false
	# fase 1: medir
	var now := Time.get_ticks_msec()
	if now - t0 < 1500:   # asentarse
		frames = 0
		t_start = now
		return false
	frames += 1
	if now - t_start >= 2000:
		var fps := frames * 1000.0 / float(now - t_start)
		print("RENDIMIENTO %-11s %-15s %5.1f FPS  dibujo=%d objetos=%d" % [views[view][3], tests[ti], fps,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
		_apply(tests[ti], false)
		ti += 1
		if ti >= tests.size():
			ti = 0
			view += 1
			if view >= views.size(): quit(); return false
			_set_view(view)
		_apply(tests[ti], true)
		t0 = Time.get_ticks_msec()
	return false
func _set_view(i: int) -> void:
	var v = views[i]
	m.camera_rig.yaw = v[2]
	m.camera_rig.focus(v[0], v[1])
func _apply(test: String, on: bool) -> void:
	if test.begins_with("calidad_"):
		m.graphics.quality = test.trim_prefix("calidad_") if on else "alta"
		m.graphics.apply()
		return
	if test == "tope_60":
		Engine.max_fps = 60 if on else 0
		return
	match test:
		"sin_pasto": m.grass.visible = not on
		"sin_vegetacion": m.vegetation.visible = not on
		"sin_agua": m.water.visible = not on
		"sin_ssao": m.atmosphere.env.ssao_enabled = not on
		"sin_dof": m.camera_rig.dof_enabled = not on
		"sin_sombras": m.atmosphere.sun.shadow_enabled = not on
		"terreno_simple":
			if on:
				var sm := StandardMaterial3D.new()
				sm.albedo_color = Color(0.4, 0.5, 0.25)
				for c in m.terrain_view.get_children():
					if c is MeshInstance3D: c.material_override = sm
			else:
				for c in m.terrain_view.get_children():
					if c is MeshInstance3D: c.material_override = null
