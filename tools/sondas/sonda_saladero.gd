extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 11e en el juego: el saladero (panel 5 de la referencia de la sal). Se pone el saladero
## y, cerca, una pila de pescado fresco y una de sal (como las de la choza del pescador y la salina,
## que en las semillas medidas quedan lejos del campamento); un saladero va a buscar una bolsa de
## sal, la guarda adentro, trae el pescado fresco y lo sala en la mesa; el pescado salado queda en
## su pila. Ni el pescado ni la sal se pierden; el panel lo dice.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_saladero.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/saladero/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var house := -1
var worker = null
var food0 := 0
var made0 := 0
var shot_salt := false
var shot_table := false
const FRESH := 20   # también se lo comen (lo que antes se pudre se come primero)
const SALT := 3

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
func _focus_on(pos: Vector3, zoom: float) -> void:
	m.camera_rig.focus(Vector3(pos.x, t.ground_height(pos.x, pos.z), pos.z), zoom)
func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var q: Vector3 = center + Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

## Una pila suelta en el suelo (como la de la choza del pescador o la salina), con `n`.
func _pile(kind: String, at: Vector3, n: int) -> int:
	var y: float = t.ground_height(at.x, at.z)
	var xf := Transform3D(Basis(), Vector3(at.x, y, at.z))
	var i: int = m.stocks.add_pile(kind, xf, Vector3(at.x, y, at.z + 1.7))
	m.stocks.piles[i].n = n
	m.stocks.piles[i].inicial = n
	m.camp_view.add_pile(i, kind, xf)
	m.stocks.changed.emit(i)
	return i

## Toda la comida: pilas, despensas, manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + hands

func _salted() -> int:
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == house: return int(m.stocks.piles[i].n)
	return 0

func _process(_d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 8.0
			m.weather.force_now("despejado")
			var q := _spot("saladero", t.spawn, 22, 80)
			_check("hay lugar para el saladero", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "saladero"
			house = m.build_tool.place_at(q)
			var s = m.sites.get_site(house)
			s.llego = m.sites.BUILDINGS["saladero"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["saladero"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(house)
			# El pescado fresco y la sal, a unos metros (como las pilas del pescador y la salina)
			var side := Vector3(1, 0, 0).rotated(Vector3.UP, float(s.yaw))
			_pile("pescado_fresco", s.pos + side * 9.0 + Vector3(0, 0, 4), FRESH)
			_pile("sal", s.pos - side * 9.0 + Vector3(0, 0, 4), SALT)
			food0 = _food()
			made0 = int(m.stocks.produced_food())
			m.people_sim.jobs_dirty = true
			_focus_on(s.pos, 22.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:
			if _wait(800): return false
			for p in m.people.all():
				if p.job == house: worker = p
			_check("el automático le da un saladero", worker != null)
			if worker == null:
				quit()
				return false
			print("SALADERO: %s" % worker.name)
			_next()
		2:
			# Mira lo que hace y saca las dos fotos: con la bolsa de sal y salando en la mesa
			var st: Dictionary = worker.current_step()
			if not shot_salt and worker.carry == "sal" and worker.walking:
				shot_salt = true
				clock.set_speed(1.0)
				_focus_on(worker.position, 6.0)
				t0 = Reloj.ms()
				set_meta("foto", "saladero_01_bolsa.png")
			if not shot_table and st.get("k", "") == "salar" and worker.step_t > 2.0:
				shot_table = true
				clock.set_speed(1.0)
				var s = m.sites.get_site(house)
				_focus_on(m.sites.table_of(s), 6.0)
				t0 = Reloj.ms()
				set_meta("foto", "saladero_02_mesa.png")
			if has_meta("foto") and not _wait(1500):
				_shot(get_meta("foto"))
				remove_meta("foto")
				clock.set_speed(5.0)
			if _salted() >= PeopleBalanceVal("SALT_BATCH") * 2 and not has_meta("foto"): _next()
			elif Reloj.ms() > 360000:
				_check("salo dos tandas", false, "%d salados" % _salted())
				fase = 3
		3:
			clock.set_speed(0.0)
			var n := _salted()
			_check("el pescado salado queda en la pila del saladero", n >= PeopleBalanceVal("SALT_BATCH") * 2, "%d salados" % n)
			_check("se vio la bolsa de sal y la mesa", shot_salt and shot_table, "bolsa %s · mesa %s" % [str(shot_salt), str(shot_table)])
			var made := int(m.stocks.produced_food()) - made0
			_check("el pescado ni se pierde ni se crea", _food() == food0 + made, "%d contra %d + %d" % [_food(), food0, made])
			var hands_salt := 0
			for p in m.people.all(): if p.carry == "sal": hands_salt += p.carry_n
			var salt_ok: bool = m.stocks.amount("sal") + hands_salt + int(m.stocks.used.get("sal", 0)) + int(m.stocks.spoiled_items.get("sal", 0)) == SALT + int(m.stocks.produced.get("sal", 0))
			_check("la sal tampoco", salt_ok, "pilas %d + manos %d + guardada %d" % [m.stocks.amount("sal"), hands_salt, int(m.stocks.used.get("sal", 0))])
			m.site_card.select(house)
			_focus_on(m.sites.get_site(house).pos, 14.0)
			_next()
		4:
			if _wait(1500): return false
			var txt: String = m.site_card._zone_text.text
			print("PANEL: " + txt)
			_check("el panel dice la sal y el pescado fresco", "Sal para" in txt or "Sin sal" in txt, txt)
			_shot("saladero_03_panel.png")
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			print("SALADERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Una constante del juego sin el tipo (regla 8 de ARQUITECTURA).
func PeopleBalanceVal(name: String) -> int:
	return int(load("res://src/people/people_balance.gd").get_script_constant_map()[name])

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
