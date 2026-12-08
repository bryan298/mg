extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La auditoría de la cabaña del cazador (6-dic, pedido del usuario: "construí una choza de cazador, nunca cazaron,
## decía que se habían ido los venados"). A diferencia de sonda_caza (la cabaña en el lugar ideal, al borde del
## manchón), acá va donde la pondría un jugador: en la aldea, con un manchón de ciervos dentro de la zona. Con
## el granero y el almacén con su gente, tres días de verano. Hora por hora: qué hace el cazador, cuántos ciervos
## hay en su zona (pastando, en alerta, huyendo) y por qué no sale. Al final: cuántos cazó, la carne en el
## granero, las pieles en el almacén y, con una curtiduría al lado (el día 3), que las pieles se queden ahí.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/auditoria_cazador.gd -- semilla=1234 [lugar=borde] [dias=3]
var OUT: String = _fotos() + "/salmar_sondas/reinicio/cazador_auditoria/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var lodge := -1
var store := -1
var granary := -1
var tannery := -1
var herd := -1
var hunter = null
var spot := "aldea"
var days := 3
var day0 := 0
var last_hour := -1
var hours_wait := {}        ## por qué espera → horas
var hours_doing := {}       ## qué hace → horas
var hunts_started := 0
var _in_hunt := false
var kills0 := 0
var meat_made0 := 0
var hide_made0 := 0
var shot_hunt := false
var last_what := ""
var zone_moved := false
var _q := Vector3.INF

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("lugar="): spot = a.get_slice("=", 1)
		if a.begins_with("dias="): days = int(a.get_slice("=", 1))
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

func _done_site(tipo: String, at: Vector3, yaw := 0.0) -> int:
	m.build_tool.set_active(true, tipo)
	m.build_tool.yaw = yaw
	var id := int(m.build_tool.place_at(at))
	m.build_tool.set_active(false)
	if id < 0: return id
	var s = m.sites.get_site(id)
	s.llego = m.sites.pide_of(s).duplicate()
	s.trabajo = m.sites.work_of(s)
	s.estado = "lista"
	m.sites.changed.emit(id)
	return id

## Un lugar libre para `tipo` a entre `from` y `to` m de `c` (sin árboles encima), o INF.
func _spot(tipo: String, c: Vector3, from: int, to: int, prefer: Callable = Callable()) -> Vector3:
	m.build_tool.tipo = tipo
	var best := Vector3.INF
	var best_v := INF
	for ring in range(from, to, 3):
		for k in 24:
			var q: Vector3 = c + Vector3(cos(k * TAU / 24.0 + 0.3), 0, sin(k * TAU / 24.0 + 0.3)) * float(ring)
			if m.build_tool.check(q) != "" or not m.harvest.ids_in(q, 5.5, "arbol", 1).is_empty(): continue
			if not prefer.is_valid(): return q
			var v: float = float(prefer.call(q))
			if v < best_v:
				best_v = v
				best = q
	return best

func _pile(id: int, kind: String) -> int:
	for i in m.stocks.piles.size():
		if int(m.stocks.piles[i].get("obra", -1)) == id and m.stocks.piles[i].tipo == kind: return i
	return -1
func _n(id: int, kind: String) -> int:
	var i := _pile(id, kind)
	return int(m.stocks.piles[i].n) if i >= 0 else 0

## El manchón de ciervos más cerca de `q` y a cuánto (centro).
func _nearest_herd(q: Vector3) -> Array:
	var best := -1
	var best_d := INF
	for pl in m.wildlife.places:
		if String(pl.especie) != "ciervo": continue
		var d: float = Vector2(pl.centro.x - q.x, pl.centro.z - q.z).length()
		if d < best_d:
			best_d = d
			best = int(pl.i)
	return [best, best_d]

## Los ciervos de la zona de la cabaña, por estado (como los mira Hunting.pick_prey).
func _zone_deer() -> Dictionary:
	var s = m.sites.get_site(lodge)
	var c: Vector3 = s.get("zona_c", s.pos)
	var r: float = float(m.sites.BUILDINGS.cazador.zona)
	var out := {"en_zona": 0, "pasta": 0, "alerta": 0, "huye": 0, "fuera": 0}
	for a in m.wildlife.animals.values():
		if String(a.especie) != "ciervo": continue
		if Vector2(a.pos.x - c.x, a.pos.z - c.z).length() > r:
			if int(a.lugar) == herd: out.fuera += 1
			continue
		out.en_zona += 1
		var st := String(m.wildlife_run.state(int(a.id))) if m.wildlife_run else "pasta"
		if st in ["huye", "carga"]: out.huye += 1
		elif st == "alerta": out.alerta += 1
		else: out.pasta += 1
	return out

## Los cazados: dónde están (a cuántos m del centro de la zona y de la cabaña), quién los lleva y en qué mesa.
func _carcasses() -> String:
	var s = m.sites.get_site(lodge)
	var c: Vector3 = s.get("zona_c", s.pos)
	var parts: PackedStringArray = []
	for cc in m.wildlife.carcasses.values():
		parts.append("#%d a %d m de la zona (%d de la cabaña) lleva %d mesa %d" % [int(cc.id), roundi(Vector2(cc.pos.x - c.x, cc.pos.z - c.z).length()), roundi(Vector2(cc.pos.x - s.pos.x, cc.pos.z - s.pos.z).length()), int(cc.por), int(cc.get("mesa", -1))])
	return "; ".join(parts) if not parts.is_empty() else "ninguno"

func _process(_d: float) -> bool:
	if Reloj.ms() > 900000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "wildlife" in m or m.wildlife == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 8   # verano: de día y sin frío
			clock.hour = 6.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(6.0)
			var camp: Vector3 = t.spawn
			# El granero y el almacén junto al campamento, con su gente
			granary = _done_site("granero", _spot("granero", camp, 14, 40))
			store = _done_site("almacen", _spot("almacen", camp, 16, 46))
			_check("el granero y el almacén puestos", granary >= 0 and store >= 0)
			for id in [granary, store]:
				m.sites.get_site(id)["auto"] = false
				m.sites.set_cupo(id, 2)
			# La cabaña: "aldea" = donde la pondría un jugador (a 30-70 m del campamento, la que deja un manchón
			# de ciervos dentro de su zona, el más lejos posible: el caso del usuario); "borde" = la ideal
			var zr: float = float(m.sites.BUILDINGS.cazador.zona)
			var q := Vector3.INF
			if spot == "borde":   # como sonda_caza: el manchón más cerca del CAMPAMENTO y la cabaña a ~38 m de él, de su lado
				var hc: Array = _nearest_herd(camp)
				var hcen: Vector3 = m.wildlife.places[int(hc[0])].centro
				q = _spot("cazador", hcen, 34, 60, func(x): return absf(Vector2(x.x - hcen.x, x.z - hcen.z).length() - 38.0) + Vector2(x.x - camp.x, x.z - camp.z).length() * 0.2)
			else:
				q = _spot("cazador", camp, 30, 70, func(x):
					var nh: Array = _nearest_herd(x)
					var pl = m.wildlife.places[int(nh[0])]
					return -float(nh[1]) if float(nh[1]) <= zr + float(pl.radio) * 0.5 else INF)
			_check("hay lugar para la cabaña (%s)" % spot, q != Vector3.INF)
			if q == Vector3.INF: quit(1); return false
			herd = int(_nearest_herd(q)[0])
			# La vista previa (la zona sola sobre el manchón y el aviso de lejos: la auditoría del 6-dic)
			m.build_tool.set_active(true, "cazador")
			m.build_tool.yaw = atan2(camp.x - q.x, camp.z - q.z)
			m.build_tool.ghost_pos = q
			_q = q
			_focus_on(q, 70.0)
			fase = 9
			t0 = Reloj.ms()
		9:
			if _wait(700): return false
			print("VISTA PREVIA: " + m.build_tool._hint.text)
			_shot("cazador_00_vista_previa.png")
			m.build_tool.set_active(false)
			var q: Vector3 = _q
			var camp: Vector3 = t.spawn
			var zr: float = float(m.sites.BUILDINGS.cazador.zona)
			lodge = _done_site("cazador", q, atan2(camp.x - q.x, camp.z - q.z))
			m.sites.get_site(lodge)["auto"] = false
			m.sites.set_cupo(lodge, 1)
			m.people_sim.jobs_dirty = true
			var pl = m.wildlife.places[herd]
			print("CABAÑA %s: a %d m del campamento · manchón %d a %d m (radio %d, %d ciervos de %d) · zona %d m" % [spot, roundi(Vector2(q.x - camp.x, q.z - camp.z).length()), herd, roundi(float(_nearest_herd(q)[1])), int(pl.radio), m.wildlife.count(herd), int(pl.tope), int(zr)])
			var zc: Vector3 = m.sites.zone_center(m.sites.get_site(lodge))
			print("ZONA: su centro a %d m de la cabaña y a %d m del manchón" % [roundi(Vector2(zc.x - q.x, zc.z - q.z).length()), roundi(Vector2(zc.x - pl.centro.x, zc.z - pl.centro.z).length())])
			day0 = clock.day
			kills0 = int(m.people_sim.stats.get("cazados", 0))
			meat_made0 = int(m.stocks.produced.get("carne", 0))
			hide_made0 = int(m.stocks.produced.get("piel", 0))
			fase = 1
			t0 = Reloj.ms()
		1:   # su cazador y la ficha
			if _wait(1500): return false
			for p in m.people.all():
				if p.job == lodge: hunter = p
			if hunter == null:
				if _wait(30000): return false
				_check("tiene su cazador", false)
				quit(1)
				return false
			_check("tiene su cazador", true, hunter.name)
			m.site_card.select(lodge)
			_focus_on(m.sites.get_site(lodge).pos, 60.0)
			_next()
		2:
			if _wait(1500): return false
			print("FICHA: " + m.site_card._zone_text.text.replace("\n", " / "))
			_shot("cazador_01_cabana_y_zona.png")
			m.site_card.close()
			clock.running = true
			clock.set_speed(10.0)
			_next()
		3:   # los días, hora por hora
			var st: Dictionary = hunter.current_step()
			var k := String(st.get("k", ""))
			if k == "cazar" or String(st.get("anim", "")) == "acechar":
				if not _in_hunt: hunts_started += 1
				_in_hunt = true
				if not shot_hunt and String(st.get("anim", "")) == "acechar":
					shot_hunt = true
					clock.set_speed(1.0)
					_focus_on(hunter.position, 24.0)
					_shot("cazador_02_acecha.png")
					clock.set_speed(10.0)
			elif k != "ir": _in_hunt = false
			var now_what := String(st.get("que", "-"))
			if now_what != last_what and not "--horas" in OS.get_cmdline_user_args():   # cada cambio de paso, con la hora y las necesidades
				last_what = now_what
				var nd: Dictionary = hunter.needs
				print("PASO día %d %05.2f h · %s · comida %d agua %d descanso %d calor %d vida %d · lleva %s" % [clock.day, clock.hour, now_what, int(nd.get("saciedad", 0)), int(nd.get("hidratacion", 0)), int(nd.get("descanso", 0)), int(nd.get("calor", 0)), int(hunter.health), hunter.carry])
			var h := int(clock.hour)
			if h != last_hour:
				last_hour = h
				var what := String(st.get("que", "-"))
				var z := _zone_deer()
				var key := what.get_slice(":", 0) if what.begins_with("espera en su puesto") else what
				if what.begins_with("espera en su puesto"):
					var why := what.substr(what.find(":") + 2)
					hours_wait[why] = int(hours_wait.get(why, 0)) + 1
					# Lo que haría el jugador al leer el aviso: lleva la zona hacia el manchón (hasta donde se puede)
					if why.contains("fuera de su zona") and not zone_moved:
						zone_moved = true
						var got: Vector3 = m.sites.set_zone(lodge, m.wildlife.places[herd].centro)
						var lp: Vector3 = m.sites.get_site(lodge).pos
						print("EL JUGADOR mueve la zona hacia el manchón: su centro queda a %d m de la cabaña y a %d m del manchón" % [roundi(Vector2(got.x - lp.x, got.z - lp.z).length()), roundi(Vector2(got.x - m.wildlife.places[herd].centro.x, got.z - m.wildlife.places[herd].centro.z).length())])
				hours_doing[key] = int(hours_doing.get(key, 0)) + 1
				print("HORA día %d %02d h · %s · ciervos en la zona %d (pastan %d, alerta %d, huyen %d; del manchón fuera de la zona %d) · manchón %d · carne %d (granero %d) · pieles %d (almacén %d) · cazados: %s" % [clock.day, h, what, z.en_zona, z.pasta, z.alerta, z.huye, z.fuera, m.wildlife.count(herd), _n(lodge, "carne"), _n(granary, "carne"), _n(lodge, "piel"), _n(store, "piel"), _carcasses()])
			# El día 3: la curtiduría al lado de la cabaña (las pieles tienen que quedarse para ella)
			if tannery < 0 and clock.day >= day0 + days - 2:   # el día 2: así tiene un día y medio para curtir
				var lp: Vector3 = m.sites.get_site(lodge).pos
				var hp: int = _pile(lodge, "piel")
				var near: Vector3 = m.stocks.piles[hp].uso if hp >= 0 else lp
				tannery = _done_site("curtiduria", _spot("curtiduria", near, 8, 24))
				if tannery >= 0:
					m.sites.get_site(tannery)["auto"] = false
					m.sites.set_cupo(tannery, 1)
					m.people_sim.jobs_dirty = true
				print("CURTIDURÍA puesta al lado (obra %d), con su curtidor" % tannery)
			if clock.day >= day0 + days:
				clock.set_speed(0.0)
				_next()
		4:
			if _wait(800): return false
			var kills: int = int(m.people_sim.stats.get("cazados", 0)) - kills0
			var meat: int = int(m.stocks.produced.get("carne", 0)) - meat_made0
			var hides: int = int(m.stocks.produced.get("piel", 0)) - hide_made0
			print("RESUMEN: salió a cazar %d veces · cazó %d · carne hecha %d · pieles hechas %d" % [hunts_started, kills, meat, hides])
			print("HACE (horas): %s" % str(hours_doing))
			print("ESPERA (horas): %s" % str(hours_wait))
			print("PILAS: cabaña carne %d, piel %d · granero carne %d · almacén pieles %d · curtiduría abrigos %d" % [_n(lodge, "carne"), _n(lodge, "piel"), _n(granary, "carne"), _n(store, "piel"), _n(tannery, "abrigo")])
			_check("salió a cazar", hunts_started >= 2, "%d veces en %d días" % [hunts_started, days])
			_check("cazó y carneó", meat > 0 and hides > 0, "carne %d, pieles %d" % [meat, hides])
			_check("los despenseros llevaron la carne al granero", _n(granary, "carne") > 0, "%d en el granero" % _n(granary, "carne"))
			var why_txt := ", ".join(hours_wait.keys())
			_check("nunca dice que los animales se alejaron cuando no es eso", not hours_wait.has("los animales se alejaron: espera que vuelvan"), why_txt)
			if zone_moved: _check("con la zona movida, caza", hunts_started >= 2, "%d salidas" % hunts_started)
			if tannery >= 0 and hides > 1: _check("la curtiduría de al lado usa las pieles", _n(tannery, "abrigo") + int(m.stocks.used.get("piel", 0)) > 0, "abrigos %d, pieles usadas %d" % [_n(tannery, "abrigo"), int(m.stocks.used.get("piel", 0))])
			m.site_card.select(lodge)
			_focus_on(m.sites.get_site(lodge).pos, 30.0)
			_next()
		5:
			if _wait(1500): return false
			print("FICHA AL FINAL: " + m.site_card._zone_text.text.replace("\n", " / ") + " · " + m.site_card._pile_text.text)
			_shot("cazador_03_al_final.png")
			print("RESULTADO: %s" % ["BIEN" if fails == 0 else "%d FALLAS" % fails])
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
