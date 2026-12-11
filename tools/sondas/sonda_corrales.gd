extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El gallinero y el corral de cabras en el juego (7-dic; Livestock; referencias docs/referencias/animales/
## gallinero_1.jpg y cabras_1.jpg): terminados junto al campamento, cada uno con quien lo atiende. Las gallinas y las
## cabras se ven en su patio (tantas como tiene el corral); el gallinero junta los huevos y la cabrera ordeña y hace
## queso con sal. En invierno no dan: les llevan grano al comedero (las cabras también: 10-dic); sin comida, se muere una y se ve una
## menos. Fotos: el gallinero con sus gallinas, el corral ordeñando, el invierno.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_corrales.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/corrales/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hens := -1
var goats := -1
var shot_milk := false
var made0 := {}   # lo producido y gastado al empezar (huevos, queso, sal): se mide lo que se hizo desde ahí

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _next(): t0 = Reloj.ms(); fase += 1
func _check(what: String, ok: bool, detail := "") -> void:
	print("%s %s%s" % ["OK  " if ok else "FALLA", what, "" if detail == "" else " · " + detail])
	if not ok: fails += 1
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _place(tipo: String, ring0: int) -> int:
	m.build_tool.tipo = tipo
	for ring in range(ring0, 120, 4):
		for j in 24:
			var q: Vector3 = t.spawn + Vector3(cos(j * TAU / 24.0 + 0.3), 0, sin(j * TAU / 24.0 + 0.3)) * float(ring)
			if m.build_tool.check(q) == "": return int(m.build_tool.place_at(q))
	return -1
func _done(id: int) -> void:
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = float(m.sites.work_of(s))
	s.estado = "lista"
	m.sites.set_cupo(id, 1)
	s["auto"] = false
	m.sites.changed.emit(id)
func _loose_pile(kind: String, n: int, at: Vector3) -> int:
	at.y = t.ground_height(at.x, at.z)
	var pile: int = m.stocks.add_pile(kind, Transform3D(Basis(), at), at + Vector3(-1.2, 0, 0))
	m.camp_view.add_pile(pile, kind, Transform3D(Basis(), at))
	m.stocks.deposit_at(pile, kind, n)
	m.stocks.harvested(kind, n)
	return pile
func _own(id: int, kind: String) -> int:
	for p in m.stocks.piles: if int(p.get("obra", -1)) == id and String(p.tipo) == kind: return int(p.n)
	return 0
## Lo que se hizo de `kind` desde que empezó la sonda (Stocks.produced: los huevos cuentan al juntarlos y el queso al
## cuajarlo, en el mismo momento en que llegan a su pila). La pila sola no sirve: los huevos, la leche y el queso son
## comida y el que tiene hambre come de la pila más cerca (Decider: la variedad y lo que se pudre pronto), así que
## pueden irse antes de que se los cuente.
func _made(kind: String) -> int:
	return int(m.stocks.produced.get(kind, 0)) - int(made0.get(kind, 0))
func _salt_used() -> int:
	return int(m.stocks.used.get("sal", 0)) - int(made0.get("sal_usada", 0))
## Lo que llevan en la mano de esas cosas (todos).
func _carrying(kinds: Array) -> int:
	var n := 0
	for p in m.people.all():
		if String(p.carry) in kinds: n += int(p.carry_n)
	return n
func _shown(id: int) -> int:
	return (m.pens_view._flocks.get(id, []) as Array).size()
func _look(id: int, dist: float) -> void:
	var s = m.sites.get_site(id)
	m.camera_rig.yaw = float(s.yaw) + 0.6
	m.camera_rig.focus(s.pos, dist)

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "build_tool" in m or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			var keep: String = m.build_tool.tipo
			hens = _place("gallinero", 22)
			goats = _place("corral_cabras", 34)
			m.build_tool.tipo = keep
			_check("hay lugar para el gallinero y el corral de cabras", hens >= 0 and goats >= 0)
			if hens < 0 or goats < 0: quit(); return false
			_done(hens)
			_done(goats)
			var gs = m.sites.get_site(goats)
			_loose_pile("sal", 6, gs.pos + Basis(Vector3.UP, float(gs.yaw)) * Vector3(6.5, 0.0, 3.5))
			m.sites.get_site(hens)["producto"] = 5.0
			gs["producto"] = 7.0
			made0 = {"huevos": int(m.stocks.produced.get("huevos", 0)), "queso": int(m.stocks.produced.get("queso", 0)), "sal_usada": int(m.stocks.used.get("sal", 0))}
			m.people_sim.jobs_dirty = true
			_look(hens, 11.0)
			t0 = Reloj.ms()
			fase = 1
		1:
			if _wait(1200): return false
			_check("se ven las seis gallinas en el patio", _shown(hens) == 6, "%d" % _shown(hens))
			_check("y las cuatro cabras", _shown(goats) == 4, "%d" % _shown(goats))
			_shot("corrales_01_gallinero.png")
			clock.running = true
			clock.set_speed(5.0)
			_next()
		2:
			var gs = m.sites.get_site(goats)
			if not shot_milk:
				for p in m.people.all():
					if p.job == goats and String(p.current_step().get("k", "")) == "corral":
						shot_milk = true
						clock.running = false
						_look(goats, 12.0)
						t0 = Reloj.ms()
						fase = 10
						return false
			if (_made("huevos") < 4 or _made("queso") < 2) and _wait(200000): return false
			clock.running = false
			_check("el gallinero juntó los huevos", _made("huevos") >= 4, "juntó %d · en su pila %d · en las manos %d · comidos %d" % [_made("huevos"), _own(hens, "huevos"), _carrying(["huevos"]), int(m.stocks.eaten.get("huevos", 0))])
			_check("la cabrera ordeñó", int(m.stocks.produced.get("leche", 0)) >= 6, "%d" % int(m.stocks.produced.get("leche", 0)))
			_check("e hizo queso con sal", _made("queso") >= 2 and _salt_used() >= 1, "queso %d (en su pila %d), sal %d" % [_made("queso"), _own(goats, "queso"), _salt_used()])
			# El invierno: no dan y comen del comedero; con grano a mano, se lo llevan (a las cabras también, 10-dic)
			clock.day = int(clock.day) - (int(clock.day) % 28) + 22
			clock.hour = 10.0
			m.atmosphere.apply_hour(10.0)
			_loose_pile("grano", 12, m.sites.get_site(hens).pos + Basis(Vector3.UP, float(m.sites.get_site(hens).yaw)) * Vector3(-4.5, 0.0, 3.0))
			_loose_pile("grano", 30, gs.pos + Basis(Vector3.UP, float(gs.yaw)) * Vector3(-5.0, 0.0, 3.5))
			m.people_sim.jobs_dirty = true
			clock.running = true
			_next()
		3:
			# Y que nadie siga llevando: el que va con grano en la mano lo echa igual al comedero después de vaciar las
			# pilas (un grano les dura 16 h y les baja el hambre: con eso no se moría ninguna)
			if (float(m.sites.get_site(hens).get("comedero", 0.0)) < 1.0 or float(m.sites.get_site(goats).get("comedero", 0.0)) < 1.0 or _carrying(["grano"]) > 0) and _wait(120000): return false
			clock.running = false
			_check("en invierno les llevaron grano a las gallinas", float(m.sites.get_site(hens).get("comedero", 0.0)) >= 1.0, str(m.sites.get_site(hens).get("comedero", 0.0)))
			_check("y grano a las cabras", float(m.sites.get_site(goats).get("comedero", 0.0)) >= 1.0, str(m.sites.get_site(goats).get("comedero", 0.0)))
			# Sin comida (ni en las pilas, ni en las manos, ni en el comedero) y con hambre juntada, se muere una y se ve una menos
			for p in m.stocks.piles: if String(p.tipo) in ["grano", "gavilla"]: p.n = 0
			var hs = m.sites.get_site(hens)
			hs["comedero"] = 0.0
			hs["hambre"] = 1.95
			clock.running = true
			_next()
		4:
			if int(m.sites.get_site(hens).get("animales", 6)) >= 6 and _wait(60000): return false
			clock.running = false
			_check("sin comida se murió una gallina", int(m.sites.get_site(hens).get("animales", 6)) == 5, str(m.sites.get_site(hens).get("animales", 6)))
			_look(hens, 11.0)
			_next()
		5:
			if _wait(1200): return false
			_check("y se ve una menos", _shown(hens) == 5, "%d" % _shown(hens))
			_shot("corrales_03_invierno.png")
			print("CORRALES: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
		10:   # la foto del corral con la cabrera trabajando
			if _wait(1200): return false
			_shot("corrales_02_cabras.png")
			clock.running = true
			fase = 2
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
