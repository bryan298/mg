extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El secadero de pescado en el juego (10-dic, la primera de las fuentes nuevas: docs/FUENTES_COMIDA.md; Drying). Se
## pone el secadero en invierno y, cerca, una pila de pescado fresco (como la del pescador); el automático le da un
## secador, que trae el pescado de a cuatro y lo cuelga hasta llenar la tanda. El tiempo de la sonda no espera los dos
## días de secado: con la tanda llena se la da por seca (la cuenta del tiempo la prueban test_secadero.gd y
## medir_secadero.gd). El secador la descuelga y deja los diez secos en su pila. Ni el pescado se pierde ni se crea; la
## ficha lo dice. El modelo es el de muestra (el puesto de pescado) hasta el lote 12 de Gemini.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_secadero.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/secadero/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var rack := -1
var worker = null
var food0 := 0
var made0 := 0
var shot_hang := false
var shot_full := false
var dried_given := false
const FRESH := 20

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

## Una pila suelta en el suelo (como la de la choza del pescador), con `n`.
func _pile(kind: String, at: Vector3, n: int) -> int:
	var y: float = t.ground_height(at.x, at.z)
	var xf := Transform3D(Basis(), Vector3(at.x, y, at.z))
	var i: int = m.stocks.add_pile(kind, xf, Vector3(at.x, y, at.z + 1.7))
	m.stocks.piles[i].n = n
	m.stocks.piles[i].inicial = n
	m.camp_view.add_pile(i, kind, xf)
	m.stocks.changed.emit(i)
	return i

## Toda la comida: pilas, lo colgado y las despensas, manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.sites.stored_food() + m.stocks.eaten_total() + m.stocks.spoiled_total() + hands

func _dried() -> int:
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == rack and String(m.stocks.piles[i].tipo) == "pescado_seco": return int(m.stocks.piles[i].n)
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
			clock.day = 3 * int(clock.DAYS_PER_SEASON) + 3   # invierno: frío para colgar (con calor el secador espera)
			clock.hour = 9.0
			m.weather.force_now("despejado")
			var q := _spot("secadero", t.spawn, 22, 80)
			_check("hay lugar para el secadero", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "secadero"
			rack = m.build_tool.place_at(q)
			var s = m.sites.get_site(rack)
			s.llego = m.sites.BUILDINGS["secadero"].pide.duplicate()
			s.trabajo = float(m.sites.BUILDINGS["secadero"].trabajo)
			s.estado = "lista"
			m.sites.changed.emit(rack)
			var side := Vector3(1, 0, 0).rotated(Vector3.UP, float(s.yaw))
			_pile("pescado_fresco", s.pos + side * 8.0 + Vector3(0, 0, 4), FRESH)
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
				if p.job == rack: worker = p
			_check("el automático le da un secador", worker != null)
			if worker == null:
				quit()
				return false
			print("SECADOR: %s" % worker.name)
			_next()
		2:
			var st: Dictionary = worker.current_step()
			var s = m.sites.get_site(rack)
			if not shot_hang and st.get("k", "") == "secadero" and String(st.get("accion", "")) == "colgar" and worker.step_t > 2.0:
				shot_hang = true
				clock.set_speed(1.0)
				_focus_on(m.sites.table_of(s), 6.0)
				t0 = Reloj.ms()
				set_meta("foto", "secadero_01_cuelga.png")
			if not shot_full and int(s.get("colgado", 0)) >= 12 and not has_meta("foto"):
				shot_full = true
				m.site_card.select(rack)
				_focus_on(s.pos, 12.0)
				t0 = Reloj.ms()
				set_meta("foto", "secadero_02_tanda_llena.png")
			if has_meta("foto") and not _wait(1500):
				_shot(get_meta("foto"))
				if get_meta("foto") == "secadero_02_tanda_llena.png":
					var txt: String = m.site_card._zone_text.text
					print("PANEL: " + txt)
					_check("la ficha dice que se seca", txt.begins_with("Tanda colgada:"), txt)
				remove_meta("foto")
				clock.set_speed(5.0)
			if shot_full and not has_meta("foto") and not dried_given:
				dried_given = true
				s["secado"] = 1.0   # los dos días de buen tiempo (los cuenta medir_secadero.gd)
				m.sites.changed.emit(rack)
			if _dried() >= 10 and not has_meta("foto"): _next()
			elif Reloj.ms() > 360000:
				_check("descolgó la tanda", false, "%d secos, colgado %d" % [_dried(), int(s.get("colgado", 0))])
				fase = 3
		3:
			clock.set_speed(0.0)
			var n := _dried()
			_check("los diez pescados secos quedan en la pila del secadero", n == 10, "%d secos" % n)
			_check("se lo vio colgar y la tanda llena", shot_hang and shot_full, "cuelga %s · llena %s" % [str(shot_hang), str(shot_full)])
			var made := int(m.stocks.produced_food()) - made0
			_check("el pescado ni se pierde ni se crea", _food() == food0 + made, "%d contra %d + %d" % [_food(), food0, made])
			m.site_card.select(rack)
			_focus_on(m.sites.get_site(rack).pos, 14.0)
			_next()
		4:
			if _wait(1500): return false
			var txt: String = m.site_card._zone_text.text
			print("PANEL: " + txt)
			_check("la ficha dice cómo va la tanda que sigue", txt.begins_with("Cuelga pescado fresco:"), txt)
			_shot("secadero_03_ficha.png")
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			print("SECADERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
