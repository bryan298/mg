extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El mercado por área en el juego (7-dic, pedido del usuario: "como Manor Lords… rectangulares, triangulares, etc.;
## cuando esté colocando los puntos, las líneas fantasma y los puntitos blancos de cuántas tiendas habrá"; Marketplace,
## MarketTool, MarketsView). Con la herramienta de verdad:
##   1. trazando: tres puntos puestos y el mouse en el cuarto: los lados, el que cierra tenue, los puntitos y la cuenta;
##   2. un rectángulo, un triángulo y una forma libre (una L), terminados: el piso, la cerca y los puestos;
##   3. uno a medio hacer: los puestos que se levantaron y los armazones.
## (El puesto suelto de antes tiene su sonda aparte: sonda_mercado.) Sin tipos del juego ni autoloads directos: regla 8.
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_mercado_area.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/mercado_area/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var shapes: Array = []
var placed: Array = []     ## [nombre, id]
var shots: Array = []
var shot_i := 0
var MP = null

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer and not (c == m.market_tool and m.market_tool.active): c.visible = false   # trazando: con el cartel
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)

func _world(local: Array, c: Vector3, yaw: float) -> Array:
	return local.map(func(q): return _g(c + Basis(Vector3.UP, yaw) * (q as Vector3)))

## Un lugar donde entre la forma, alrededor del campamento y lejos de los otros mercados.
func _spot(local: Array, from_ring: int) -> Array:
	var camp: Vector3 = m.people_sim.camp
	for ring in range(from_ring, 160, 5):
		for j in 20:
			var c := _g(camp + Vector3(cos(j * TAU / 20.0 + 0.2), 0, sin(j * TAU / 20.0 + 0.2)) * float(ring))
			var clash := false
			for e in placed: if Walls.length_of(c, m.sites.get_site(e[1]).pos) < 45.0: clash = true
			if clash: continue
			var poly := _world(local, c, j * TAU / 20.0)
			if m.market_tool.check(poly) == "": return poly
	return []

## El lugar limpio en el momento (es una foto: en el juego, lo talan los peones).
func _clear(poly: Array) -> void:
	for i in m.harvest.nodes.size():
		var nd: Dictionary = m.harvest.nodes[i]
		if m.harvest.gone.has(i) or not String(nd.tipo) in ["arbol", "roca", "bayas"]: continue
		var near: bool = MP.inside(poly, nd.pos)
		for k in poly.size(): if Walls.dist_to(poly[k], poly[(k + 1) % poly.size()], nd.pos) < 3.0: near = true
		if near:
			m.harvest.gone[i] = true
			m.harvest.changed.emit(i)

func _finish(id: int, frac := 1.0) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s)) * frac
	if frac >= 1.0: s.estado = "lista"
	m.sites.changed.emit(id)

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "market_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			MP = load("res://src/work/marketplace.gd")
			clock.running = false
			clock.hour = 10.5
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.5)
			shapes = [["rectangular", [Vector3(-14, 0, -7), Vector3(14, 0, -7), Vector3(14, 0, 7), Vector3(-14, 0, 7)]],
				["triangular", [Vector3(-16, 0, -10), Vector3(16, 0, -10), Vector3(0, 0, 15)]],
				["en_L", [Vector3(-12, 0, -12), Vector3(14, 0, -12), Vector3(14, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 13), Vector3(-12, 0, 13)]],
				["a_medio_hacer", [Vector3(-10, 0, -6), Vector3(11, 0, -8), Vector3(12, 0, 7), Vector3(-9, 0, 8)]]]
			for e in shapes:
				var poly := _spot(e[1], 26)
				_check("hay lugar para el mercado %s" % e[0], not poly.is_empty())
				if poly.is_empty(): continue
				_clear(poly)
				var id: int = m.market_tool.place(poly)
				_check("se traza el mercado %s" % e[0], id >= 0, m.market_tool.why_not)
				if id < 0: continue
				var s = m.sites.get_site(id)
				print("MERCADO %s: %d m², %d puestos, pide %s" % [e[0], int(MP.area(s.puntos)), int(s.puestos_n), str(m.sites.pide_of(s))])
				_check("el %s tiene puestos" % e[0], int(s.puestos_n) > 0)
				placed.append([e[0], id])
				_finish(id, 0.55 if e[0] == "a_medio_hacer" else 1.0)
			var demo := _spot([Vector3(-13, 0, -8), Vector3(13, 0, -8), Vector3(13, 0, 8), Vector3(-13, 0, 8)], 40)
			if not demo.is_empty():   # la herramienta a mitad de trazado: tres puntos y el mouse en el cuarto
				_clear(demo)
				m.market_tool.set_active(true)
				for k in 3: m.market_tool.mark(demo[k])
				m.market_tool.aim = demo[3]
				m.market_tool.refresh_preview()
				_check("trazando: los puntitos de los puestos", m.market_tool.preview_slots.size() > 0, "%d" % m.market_tool.preview_slots.size())
				shots.append(["mercado_00_trazando.png", MP.center(demo), 40.0, 0.5])
			for e in placed: shots.append(["mercado_%s.png" % e[0], m.sites.get_site(e[1]).pos, 36.0, 0.7])
			if not placed.is_empty(): shots.append(["mercado_de_cerca.png", m.sites.get_site(placed[0][1]).pos, 14.0, 1.2])
			t0 = Reloj.ms()
			fase = 1
		1:
			if _wait(800) or not m.nav.idle(): return false
			fase = 2
		2:
			if shot_i >= shots.size():
				print("MERCADO_AREA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
				quit()
				return false
			var e: Array = shots[shot_i]
			if shot_i > 0 and m.market_tool.active: m.market_tool.set_active(false)
			m.camera_rig.yaw = float(e[3])
			m.camera_rig.focus(e[1], float(e[2]))
			t0 = Reloj.ms()
			fase = 3
		3:
			if _wait(1500): return false
			_shot(String(shots[shot_i][0]))
			shot_i += 1
			fase = 2
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
