extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## ¿Caminan parejo? Registra cuadro por cuadro a los 8 náufragos con la cámara a distancia
## normal (zoom 55) y lejos (zoom 160), a ×1, y cuenta:
##   - tirones: cuadros en que alguien que camina no se mueve y después salta;
##   - saltos: un cuadro que avanza más del doble de lo que corresponde;
##   - vueltas atrás: dentro de una misma caminata, dar media vuelta (cambiar de dirección
##     más de 120° de un cuadro al siguiente);
##   - el giro del cuerpo: cuánto rota de un cuadro al siguiente.
## Lo que mide es lo que se DIBUJA (la posición del cuerpo, cerca o lejos), no solo los datos.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var fase := 0
var t0 := 0
var m = null
var t = null
var zooms := [55.0, 160.0]
var zi := 0
var last := {}
var lastdir := {}
var laststep := {}
var walkdir := {}
var lastplan := {}
var trails := {}       ## id → puntos (cada 0,2 s del primer tramo)
var trail_t := 0.0
var c := {}

func _initialize() -> void:
	change_scene_to_file("res://src/main/main.tscn")
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _reset_counts() -> void:
	c = {"frames": 0, "walk": 0, "stall": 0, "jump": 0, "reverse": 0, "turn_big": 0, "dt_sum": 0.0, "backwards": 0, "sideways": 0, "walks": 0, "walk_back": 0}
	last.clear()
	lastdir.clear()

func _process(delta: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.0
			m.weather.force_now("despejado")
			m.camera_rig.focus(t.spawn, zooms[0])
			_reset_counts()
			t0 = Reloj.ms()
			fase = 1
		1:
			_sample(delta)
			if _wait(60000 if zi == 0 else 15000): return false
			_report()
			if zi == 0: _draw_trails()
			zi += 1
			if zi >= zooms.size(): quit(); return false
			m.camera_rig.focus(t.spawn, zooms[zi])
			_reset_counts()
			t0 = Reloj.ms()
	return false

func _sample(delta: float) -> void:
	c.frames += 1
	if zi == 0:
		trail_t += delta
		if trail_t >= 0.2:
			trail_t = 0.0
			for p in m.people.all():
				if not trails.has(p.id): trails[p.id] = PackedVector2Array()
				trails[p.id].append(Vector2(p.position.x, p.position.z))
	c.dt_sum += delta
	var view = m.people_view
	for p in m.people.all():
		var pos: Vector3 = p.position
		var key := "%d:%d" % [p.step, p.plan.size()]
		if last.has(p.id) and p.walking and laststep.get(p.id) == key:
			var d: Vector3 = pos - last[p.id]
			d.y = 0.0
			var expect: float = 1.5 * delta
			c.walk += 1
			if d.length() < expect * 0.1: c.stall += 1
			elif d.length() > expect * 2.5: c.jump += 1
			if d.length() > 0.0001 and lastdir.has(p.id) and (lastdir[p.id] as Vector3).length() > 0.0001:
				if (lastdir[p.id] as Vector3).normalized().dot(d.normalized()) < -0.5: c.reverse += 1
			if d.length() > 0.0001: lastdir[p.id] = d
			# ¿Hacia dónde mira el cuerpo dibujado mientras camina?
			var pose = view._state.get(p.id)
			if pose and d.length() > 0.0001:
				var face := Vector3(sin(pose.yaw), 0.0, cos(pose.yaw))
				var dot := face.dot(d.normalized())
				if dot < 0.0: c.backwards += 1
				elif dot < 0.7: c.sideways += 1
		else:
			lastdir.erase(p.id)
		# Cada caminata nueva (un plan nuevo): ¿vuelve por donde vino la anterior?
		if not is_same(lastplan.get(p.id), p.plan) and not p.plan.is_empty() and p.plan[0].k == "ir":
			var tg := Vector3(p.plan[0].x, 0.0, p.plan[0].z) - Vector3(pos.x, 0.0, pos.z)
			if tg.length() > 1.0:
				c.walks += 1
				if walkdir.has(p.id) and (walkdir[p.id] as Vector3).dot(tg.normalized()) < -0.5: c.walk_back += 1
				walkdir[p.id] = tg.normalized()
		lastplan[p.id] = p.plan
		last[p.id] = pos
		laststep[p.id] = key

## Los recorridos desde arriba: 80 × 80 m alrededor del campamento, un color por persona.
func _draw_trails() -> void:
	var size := 640
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color(0.32, 0.42, 0.22))
	var c0 := Vector2(t.spawn.x, t.spawn.z)
	var k := size / 80.0
	var cols := [Color.ORANGE, Color.CYAN, Color.YELLOW, Color.MAGENTA, Color.WHITE, Color.RED, Color(0.4, 0.6, 1.0), Color(0.6, 1.0, 0.4)]
	for r in [24.0]:   # el borde de la zona del paseo
		for i in 720:
			var a := TAU * i / 720.0
			var q: Vector2 = (Vector2(cos(a), sin(a)) * r) * k + Vector2(size, size) * 0.5
			img.set_pixelv(Vector2i(q), Color(0.8, 0.8, 0.6))
	var ci := 0
	for id in trails:
		var pts: PackedVector2Array = trails[id]
		for i in range(1, pts.size()):
			var a2: Vector2 = (pts[i - 1] - c0) * k + Vector2(size, size) * 0.5
			var b2: Vector2 = (pts[i] - c0) * k + Vector2(size, size) * 0.5
			var n := int(a2.distance_to(b2)) + 1
			for j in n + 1:
				var q2 := a2.lerp(b2, float(j) / n)
				if q2.x >= 1 and q2.y >= 1 and q2.x < size - 1 and q2.y < size - 1:
					img.set_pixelv(Vector2i(q2), cols[ci % cols.size()])
					img.set_pixelv(Vector2i(q2) + Vector2i(1, 0), cols[ci % cols.size()])
		ci += 1
	img.save_png(_fotos() + "/salmar_sondas/reinicio/paso_recorridos.png")
	print("FOTO paso_recorridos.png")

func _report() -> void:
	var fps: float = c.frames / (c.dt_sum if c.dt_sum > 0 else 1.0)
	print("ZOOM %d (%.0f FPS): %d cuadros-persona caminando · quietos de golpe %d (%.1f %%) · saltos %d (%.1f %%) · vueltas atrás %d" % [
		zooms[zi], fps, c.walk, c.stall, 100.0 * c.stall / maxf(c.walk, 1), c.jump, 100.0 * c.jump / maxf(c.walk, 1), c.reverse])
	print("   el cuerpo mientras camina: de espaldas %.1f %% · de costado %.1f %% de los cuadros · caminatas %d, que vuelven por donde vinieron %d (%.0f %%)" % [
		100.0 * c.backwards / maxf(c.walk, 1), 100.0 * c.sideways / maxf(c.walk, 1), c.walks, c.walk_back, 100.0 * c.walk_back / maxf(c.walks, 1)])
	var cam: Vector3 = m.camera_rig.camera.global_position
	var far := 0
	for p in m.people.all():
		if Vector2(p.position.x, p.position.z).distance_to(Vector2(cam.x, cam.z)) > m.people_sim.FAR_DIST: far += 1
	print("   lejos de la cámara (piensan cada %d cuadros): %d de %d · capa de cerca %d" % [m.people_sim.FAR_EVERY, far, m.people.count(), m.people_view.stats.near])

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
