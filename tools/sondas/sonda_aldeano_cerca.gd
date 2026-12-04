extends SceneTree
## De cerca y cuadro por cuadro: un peón en el ciclo entero de la cosecha (va, tala, el árbol
## cae, levanta el tronco, lo trae y lo deja) y después un constructor (lleva y construye). Es
## para MIRAR lo que se dibuja (no para medir reglas): cada foto lleva en el nombre lo que hace.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1280x720 -s tools/sondas/sonda_aldeano_cerca.gd -- semilla=1234 [cada=0.35] [hasta=90]
var OUT: String = _fotos() + "/salmar_sondas/reinicio/cerca/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var who = null
var shot_t := 0.0
var n := 0
var every := 0.35
var until_s := 90.0
var start_ms := 0
var log_lines: PackedStringArray = []
var drops := 0
var kind := "arbol"
var whole := false
var speed := 2.0
var was_drop := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cada="): every = float(a.split("=")[1])
		if a.begins_with("hasta="): until_s = float(a.split("=")[1])
		if a.begins_with("tipo="): kind = a.split("=")[1]
		if a == "completo": whole = true
		if a.begins_with("vel="): speed = float(a.split("=")[1])
	DirAccess.make_dir_recursive_absolute(OUT)
	for f in DirAccess.get_files_at(OUT): DirAccess.remove_absolute(OUT + f)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(name: String) -> void:
	RenderingServer.force_draw(true, 0.0)
	var full: Image = root.get_viewport().get_texture().get_image()
	var c := Vector2(full.get_width() / 2, full.get_height() / 2)
	if who != null:
		c = root.get_viewport().get_camera_3d().unproject_position(who.position + Vector3(0, 0.9, 0))
	var w := full.get_width() / 2
	var hh := full.get_height() / 2
	var x0 := clampi(int(c.x) - w / 2, 0, full.get_width() - w)
	var y0 := clampi(int(c.y) - hh / 2, 0, full.get_height() - hh)
	var img := full.get_region(Rect2i(x0, y0, w, hh))
	if whole:
		img = full
		img.resize(w, hh, Image.INTERPOLATE_BILINEAR)
	img.save_png(OUT + name)
func _wait(ms: int) -> bool: return Time.get_ticks_msec() - t0 < ms
func _next(): t0 = Time.get_ticks_msec(); fase += 1

func _what(p) -> String:
	if p.walking: return "camina" + ("_" + p.carry if p.carry != "" else "")
	var st: Dictionary = p.current_step()
	return "%s%s" % [st.get("k", "nada"), ("_" + String(st.get("anim"))) if st.has("anim") else ""]

func _process(d: float) -> bool:
	if Time.get_ticks_msec() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "harvest_tool" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(8.0)
			# Los 4 árboles y la roca más cerca del campamento
			var h = m.harvest
			var trees: Array = []
			var rocks: Array = []
			var bushes: Array = []
			for i in h.nodes.size():
				var dd: float = Vector2(h.nodes[i].pos.x - t.spawn.x, h.nodes[i].pos.z - t.spawn.z).length()
				if h.nodes[i].tipo == "arbol": trees.append([dd, i])
				elif h.nodes[i].tipo == "roca": rocks.append([dd, i])
				elif h.nodes[i].tipo == "bayas": bushes.append([dd, i])
			trees.sort()
			rocks.sort()
			bushes.sort()
			var ids: Array = trees.slice(0, 4).map(func(x): return x[1]) + rocks.slice(0, 1).map(func(x): return x[1])
			if kind == "bayas": ids = bushes.slice(0, 3).map(func(x): return x[1])
			if kind == "obra":   # una choza al lado del campamento, con la madera ya juntada
				m.stocks.deposit("madera", 8)
				m.stocks.harvested("madera", 8)
				for k in 60:
					var a := k * 0.7
					var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * (14.0 + k * 0.3)
					m.build_tool.tipo = "choza"
					if m.build_tool.check(q) == "":
						m.sites.place("choza", Vector3(q.x, t.ground_height(q.x, q.z), q.z), 0.4)
						break
			else:
				h.mark(ids, true)
			print("MARCADOS %s a %.0f–%.0f m" % [str(ids), trees[0][0], trees[3][0]])
			clock.set_speed(speed)
			_next()
		1:
			# El primero que sale a talar: a ese se lo sigue
			for p in m.people.all():
				var rid: int = m.harvest.reserved_by(p.id)
				var cs: Dictionary = p.current_step()
				var plan_kinds: Array = p.plan.map(func(x): return x.get("k"))
				if kind in ["beber", "comer"] and kind in plan_kinds and p.step < plan_kinds.find(kind) \
						or kind == "obra" and cs.get("k") == "construir" and not p.walking or rid >= 0 and m.harvest.nodes[rid].tipo == kind:
					who = p
					break
			if who == null: return false
			print("SIGO a %s" % who.name)
			m.camera_rig.yaw = 0.9
			m.camera_rig.target_zoom = 12.0
			m.camera_rig.follow = func(): return who.position
			start_ms = Time.get_ticks_msec()
			_next()
		2:
			shot_t += d
			if shot_t >= every:
				shot_t = 0.0
				var w := _what(who)
				log_lines.append("%03d %s" % [n, w])
				_shot("%03d_%s.png" % [n, w])
				var cs: Dictionary = {} if who.walking else who.current_step()
				if cs.has("mx"):
					var pose = m.people_view._state[who.id]
					var want := atan2(float(cs.mx) - who.position.x, float(cs.mz) - who.position.z)
					log_lines.append("    giro %.2f · hacia %.2f · diferencia %.0f° · a %.2f m" % [pose.yaw, want, rad_to_deg(absf(wrapf(pose.yaw - want, -PI, PI))), Vector2(float(cs.mx) - who.position.x, float(cs.mz) - who.position.z).length()])
				n += 1
			var is_drop: bool = not who.walking and who.current_step().get("k") == "dejar"
			if was_drop and not is_drop: drops += 1
			was_drop = is_drop
			if drops >= 2 or Time.get_ticks_msec() - start_ms > until_s * 1000.0:
				print("CUADROS %d · dejó %d veces" % [n, drops])
				FileAccess.open(OUT + "registro.txt", FileAccess.WRITE).store_string("\n".join(log_lines))
				quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
