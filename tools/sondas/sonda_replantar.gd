extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Replantar (6-dic, como el guardabosques de Farthest Frontier): una cabaña del leñador con su zona
## talada entera y la casilla "Replantar" prendida en su ficha. El leñador, sin qué talar, va a un
## lugar talado y planta un retoño (chiquito: la escala del mismo modelo); a los 7 días está más
## grande y a los Harvest.SPROUT_GROW_DAYS (14) vuelve a ser un árbol para talar: sale de lo talado,
## se dibuja entero y su obstáculo vuelve a la malla.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_replantar.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/replantar/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var lodge := -1
var center := Vector3.ZERO
var sprout := -1
var day0 := 0
var planting_photo := false
var shot_planting := false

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)

## Un lugar libre para la cabaña con árboles en su zona, lo más cerca del campamento.
func _spot_with_trees(tipo: String, need: int) -> Vector3:
	m.build_tool.tipo = tipo
	var zona: float = float(m.sites.BUILDINGS[tipo].get("zona", 0.0))
	for ring in range(12, 160, 3):
		for k in 24:
			var a := k * TAU / 24.0 + 0.3
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "" and m.harvest.left_in(q, zona * 0.8, "arbol", clock.day) >= need: return q
	return Vector3.INF

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	var info: Dictionary = m.sites.BUILDINGS[s.tipo]
	s.llego = info.pide.duplicate()
	s.trabajo = float(info.trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)

## Pasa al día `d` (sin esperar el reloj): lo que hace el juego al cambiar de día.
func _go_day(d: int) -> void:
	clock.day = d
	clock.day_changed.emit(d)

func _planter():
	for p in m.people.all():
		if not p.walking and p.current_step().get("k") == "plantar": return p
	return null

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.day = 8   # verano
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			var at := _spot_with_trees("lenador", 6)
			_check("hay lugar para la cabaña del leñador", at != Vector3.INF)
			if at == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "lenador"
			lodge = int(m.build_tool.place_at(at))
			_check("se pone la cabaña", lodge >= 0)
			if lodge < 0:
				quit()
				return false
			_finish(lodge)
			m.sites.set_cupo(lodge, 1)
			var s = m.sites.get_site(lodge)
			center = m.sites.zone_center(s)
			var zona: float = float(m.sites.BUILDINGS.lenador.zona)
			var felled := 0
			for id in m.harvest.ids_in(center, zona, "arbol", clock.day):   # la zona talada entera (lo que pasa en el tercer año)
				if not m.harvest.take(id, -1, clock.day, true).is_empty(): felled += 1
			_check("la zona queda talada", m.harvest.left_in(center, zona, "arbol", clock.day) == 0, "%d árboles talados" % felled)
			m.sites.set_replant(lodge, true)
			m.camera_rig.yaw = 0.7
			_focus_on(center, 34.0)
			m.site_card.select(lodge)
			_next()
		1:
			if _wait(2500): return false
			_check("la ficha muestra la casilla Replantar prendida", m.site_card._replant_btn.visible and m.site_card._replant_btn.button_pressed)
			_shot("replantar_01_ficha.png")
			m.site_card.close()
			clock.running = true
			_next()
		2:   # el leñador va a plantar
			var p = _planter()
			if p != null and not planting_photo:
				planting_photo = true
				_focus_on(p.position, 9.0)
				t0 = Reloj.ms()
			if planting_photo and not shot_planting and not _wait(1000):
				shot_planting = true
				_shot("replantar_02_planta.png")
			if not m.harvest.sprouts.is_empty():
				sprout = int(m.harvest.sprouts.keys()[0])
				day0 = clock.day
				_check("plantó un retoño en un lugar talado de su zona", m.harvest.gone.has(sprout) and Vector2(m.harvest.nodes[sprout].pos.x - center.x, m.harvest.nodes[sprout].pos.z - center.z).length() <= float(m.sites.BUILDINGS.lenador.zona))
				_check("crece el día %d" % (day0 + 14), int(m.harvest.sprouts[sprout]) == day0 + 14)
				clock.running = false
				_next()
				return false
			if Reloj.ms() - t0 > 120000 and not planting_photo:
				_check("el leñador planta", false, "no plantó en 2 minutos")
				quit()
		3:
			# El arrancado de cada día (main.gd, con Clock.day_changed): un retoño que queda debajo de una obra se
			# arranca (el revisor del 6-dic: solo se probaba llamando a uproot a mano)
			var other := -1
			for raw in m.harvest.gone.keys():
				var id := int(raw)
				if id != sprout and m.harvest.nodes[id].tipo == "arbol" and not m.harvest.sprouts.has(id) and m.harvest.nodes[id].pos.distance_to(m.harvest.nodes[sprout].pos) > 12.0:
					other = id
					break
			_check("hay otro lugar talado para el retoño de prueba", other >= 0)
			if other >= 0 and m.harvest.plant(other, clock.day):
				m.sites.place("choza", m.harvest.nodes[other].pos)
				clock.day_changed.emit(clock.day)
				_check("el retoño que quedó debajo de una obra se arranca al cambiar el día", not m.harvest.sprouts.has(other) and m.harvest.gone.has(other))
				_check("el otro sigue", m.harvest.sprouts.has(sprout))
			var pos: Vector3 = m.harvest.nodes[sprout].pos
			_focus_on(pos, 7.0)
			_next()
		4:
			if _wait(1500): return false
			_shot("replantar_03_retono.png")
			_go_day(day0 + 7)
			_next()
		5:
			if _wait(1500): return false
			_shot("replantar_04_retono_7_dias.png")
			_check("a los 7 días sigue siendo retoño", m.harvest.sprouts.has(sprout) and m.harvest.gone.has(sprout))
			_go_day(day0 + 14)
			_next()
		6:
			if _wait(2500): return false
			_shot("replantar_05_arbol_crecido.png")
			_check("a los 14 días es un árbol otra vez", not m.harvest.gone.has(sprout) and not m.harvest.sprouts.has(sprout))
			_check("se puede talar", m.harvest.ready(sprout, clock.day))
			_check("su obstáculo volvió a la malla", m.nav.has_obstacle_at(m.harvest.nodes[sprout].pos))
			_focus_on(center, 34.0)
			_next()
		7:
			if _wait(1500): return false
			_shot("replantar_06_zona.png")
			print("RESULTADO: %s · retoños %d · plantados %d" % ["BIEN" if fails == 0 else "%d FALLAS" % fails, m.harvest.sprouts.size(), int(m.people_sim.stats.get("plantados", 0))])
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
