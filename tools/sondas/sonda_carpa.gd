extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El aviso de los sin casa en el juego (7-dic; Families.waiting_text, docs/ALDEANOS.md 5.43): con una choza que tiene
## una sola cama libre y una pareja sin casa, sale una vez "falta una casa con 2 camas libres juntas"; con otra
## choza terminada se apaga; si vuelve a faltar, sale otra vez. Y se ve en la lista de avisos (la foto).
## Desde el 8-dic no hay carpas: los sin casa duermen al raso y el aviso dice "duermen al raso… Hacé otra choza."
## (docs/AYUNTAMIENTO.md, "Los avisos cambian"; docs/ALDEANOS.md 5.57). Se lo reconoce por "Hacé otra choza", que
## no dice ningún otro aviso ("al raso" también sale en el de las pilas que se acaban, Stocks).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_carpa.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/carpa/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var huts: Array = []
var said_n := 0
var said_text := ""
## Lo que solo dice el aviso de los sin casa (Families.waiting_text)
const AVISO := "Hacé otra choza"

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
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _spot(tipo: String, taken: Array) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(16, 90, 3):
		for k in 24:
			var q: Vector3 = t.spawn + Vector3(cos(k * TAU / 24.0 + 0.4), 0, sin(k * TAU / 24.0 + 0.4)) * float(ring)
			var far := true
			for o in taken:
				if _flat(o, q) < 9.0: far = false
			if far and m.build_tool.check(q) == "": return q
	return Vector3.INF

func _hut(taken: Array) -> int:
	var q := _spot("choza", taken)
	if q == Vector3.INF: return -1
	taken.append(q)
	m.build_tool.tipo = "choza"
	var id: int = m.build_tool.place_at(q)
	var s = m.sites.get_site(id)
	s.llego = m.sites.BUILDINGS["choza"].pide.duplicate()
	s.trabajo = float(m.sites.BUILDINGS["choza"].trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

## Quién vive dónde, a mano: tres solos en la primera choza (le queda una cama), una pareja y los demás al raso.
func _arrange() -> void:
	var all: Array = m.people.all()
	for i in all.size():
		var p = all[i]
		p.family = 901 if i in [3, 4] else -1
		p.home = huts[0] if i < 3 else -1

func _said(part: String) -> String:
	for e in m.notices.shown:
		if part in String(e.text): return String(e.text)
	return ""

func _process(_d: float) -> bool:
	if Reloj.ms() > 120000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "families_run" in m or m.families_run == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false   # nadie se muda solo mientras se mira
			root.get_node("/root/Events").notify.connect(func(text: String, _k: String):
				if AVISO in text:
					said_n += 1
					said_text = text)
			var taken: Array = []
			huts.append(_hut(taken))
			huts.append(_hut(taken))
			_check("dos chozas terminadas", huts.size() == 2 and huts.min() >= 0)
			m.sites.get_site(huts[1]).estado = "obra"   # la segunda, todavía sin terminar
			_check("la choza tiene cuatro camas", int(m.sites.beds_of(m.sites.get_site(huts[0]))) == 4)
			_arrange()
			m._check_waiting()
			_check("con una cama libre y una pareja al raso, avisa", said_n == 1, "%d avisos" % said_n)
			_check("y dice cuántas camas juntas faltan", "falta una casa con 2 camas libres juntas" in said_text, said_text)
			m._check_waiting()
			_check("una sola vez", said_n == 1, "%d avisos" % said_n)
			m.camera_rig.focus(Vector3(t.spawn.x, t.ground_height(t.spawn.x, t.spawn.z), t.spawn.z), 30.0)
			_next()
		1:
			if _wait(800): return false
			_shot("carpa_1_aviso.png")
			_check("se ve en la lista de avisos", _said(AVISO) != "", _said(AVISO))
			_check("con el ícono de las casas", m.notices.icon_for(said_text, "warning").get_file() == "icon_houses.png")
			# Con la segunda choza terminada hay casa para la pareja: el aviso se apaga
			m.sites.get_site(huts[1]).estado = "lista"
			_arrange()
			m._check_waiting()
			_check("con casa para la pareja, no vuelve a avisar", said_n == 1 and not m._waiting_said, "%d avisos" % said_n)
			# Y si vuelve a faltar, avisa otra vez
			m.sites.get_site(huts[1]).estado = "obra"
			_arrange()
			m._check_waiting()
			_check("si vuelve a faltar, avisa otra vez", said_n == 2, "%d avisos" % said_n)
			print("CARPA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
