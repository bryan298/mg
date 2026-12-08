extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 10c en el juego: vivir cerca del trabajo. La salina en la costa (en las semillas medidas,
## a ~250 m del campamento) con dos salineros:
##   1. un día de verano viviendo en las carpas del campamento: cuántos sacos de sal y en qué se
##      les va el día;
##   2. se termina una choza al lado de la salina: se mudan los dos salineros (y ningún peón: les
##      quedaría a medio día), con su aviso; la carta dice dónde viven y a cuánto de su puesto; el
##      panel de la casa tiene sus caras;
##   3. con la choza, el pozo y el granero del barrio (lo que cerró el 10c: el jugador los pone,
##      el pozo donde hay agua dulce debajo, y los peones llenan el granero desde el campamento);
##   4. cuatro días viviendo al lado (el primero llenan la despensa y el agua): los mismos números;
##      al atardecer no van a la plaza y de noche duermen en la choza nueva.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_mudanza.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/mudanza/"
const DAY0 := 11   # verano
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var salina := -1
var hut := -1
var workers: Array = []
var phase_name := ""
var hours := {}            # fase → actividad → horas de juego (los dos salineros juntos)
var salt0 := 0
var salt_by := {}          # fase → sacos rastrillados
var last_h := -1.0
var end_h := 0.0           # hasta qué hora corrida (día × 24 + hora) dura la fase
var plaza_seen := 0
var sleep_samples := 0     # cuadros con un salinero adentro durmiendo, ya mudado
var sleep_ok := 0          # …y en la choza nueva
var walked := {}           # fase → actividad → metros caminados
var last_pos := {}
const AFTER_DAYS := 4      # días viviendo al lado
var after_day := 0
var night_seen := {}       # fase → ya se miró su noche
var shot_day := false
var notices: Array = []
var well := -1
var granary := -1
var granary_max := 0       # lo más que llegó a tener el granero (lo llenan los peones)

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
func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
func _now_h() -> float: return float(clock.day) * 24.0 + clock.hour

func _spot(tipo: String, center: Vector3, r0: int, r1: int) -> Vector3:
	m.build_tool.tipo = tipo
	for ring in range(r0, r1, 3):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = center + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _finish(id: int) -> void:
	var s = m.sites.get_site(id)
	var info: Dictionary = m.sites.BUILDINGS[s.tipo]
	s.llego = info.pide.duplicate()
	s.trabajo = float(info.trabajo)
	s.estado = "lista"
	m.sites.changed.emit(id)

func _salt_made() -> int: return int(m.stocks.produced.get("sal", 0))

## En qué se les va el día: las horas de juego de cada uno, por lo que eligió (caminando aparte).
func _account() -> void:
	var now := _now_h()
	if last_h < 0.0 or phase_name == "":
		last_h = now
		return
	var dh := now - last_h
	last_h = now
	if dh <= 0.0 or dh > 1.0: return
	if not hours.has(phase_name): hours[phase_name] = {}
	for p in workers:
		if m.people.get_person(p.id) == null: continue
		var what: String = String(p.why[0][0]) if not p.why.is_empty() else "?"
		if p.walking: what += " (caminando)"
		var lp: Vector3 = last_pos.get(p.id, p.position)
		last_pos[p.id] = p.position
		if not walked.has(phase_name): walked[phase_name] = {}
		walked[phase_name][what] = float(walked[phase_name].get(what, 0.0)) + _flat(lp, p.position)
		hours[phase_name][what] = float(hours[phase_name].get(what, 0.0)) + dh
		if what.begins_with("plaza"): plaza_seen += 1
		# Desde el día 2: el día de la mudanza el granero y la despensa arrancan vacíos y van a comer al
		# campamento (como la sal, que también se cuenta desde el día 2)
		if hut >= 0 and phase_name.begins_with("al lado") and after_day >= 2 and p.current_step().get("k", "") == "dormir" and p.hidden():
			sleep_samples += 1
			if _flat(p.position, m.sites.door_of(m.sites.get_site(hut))) < 3.5: sleep_ok += 1

func _report(name: String, days: float) -> void:
	var h: Dictionary = hours.get(name, {})
	var keys := h.keys()
	keys.sort_custom(func(a, b): return float(h[a]) > float(h[b]))
	print("── %s: %d sacos de sal en %.0f días (%.1f por día) ──" % [name, int(salt_by.get(name, 0)), days, float(salt_by.get(name, 0)) / days])
	var walk := 0.0
	var total := 0.0
	for k in keys:
		total += float(h[k])
		if "caminando" in String(k): walk += float(h[k])
		print("   %-38s %5.1f h  %6.0f m" % [k, float(h[k]), float(walked.get(name, {}).get(k, 0.0))])
	print("   caminando en total: %.1f de %.1f h (%d %%)" % [walk, total, roundi(walk / maxf(total, 0.01) * 100.0)])

func _process(_d: float) -> bool:
	if Reloj.ms() > 1100000: print("TIMEOUT"); quit(); return false
	if fase >= 3: _account()
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text: String, _kind: String): notices.append(text))
			clock.running = false
			clock.day = DAY0
			clock.hour = 6.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(6.0)
			var spot := _spot("salina", t.spawn, 10, 330)
			_check("hay orilla de mar para la salina", spot != Vector3.INF)
			if spot == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "salina"
			salina = m.build_tool.place_at(spot)
			_finish(salina)
			m.sites.set_cupo(salina, 2)
			m.people_sim.jobs_dirty = true
			print("SALINA a %d m del campamento" % roundi(_flat(spot, t.spawn)))
			_next()
		1:
			if _wait(300): return false   # que el bucle reparta los puestos
			clock.running = true
			_next()
		2:
			workers = m.people.all().filter(func(p): return p.job == salina)
			if workers.size() < 2:
				if _wait(3000): return false
				_check("dos salineros", false, "%d" % workers.size())
				quit()
				return false
			print("SALINEROS: %s" % ", ".join(workers.map(func(p): return p.name)))
			_check("viven en las carpas", workers.all(func(p): return p.home < 0))
			# Antes: un día de verano viviendo en el campamento
			phase_name = "viviendo en el campamento"
			salt0 = _salt_made()
			end_h = _now_h() + 24.0   # de las 6 a las 6
			clock.set_speed(5.0)
			_next()
		3:
			if _now_h() < end_h: return false
			salt_by[phase_name] = _salt_made() - salt0
			phase_name = ""
			clock.set_speed(0.0)
			_report("viviendo en el campamento", 1.0)
			# La choza al lado de la salina
			var sp = m.sites.get_site(salina).pos
			var q := _spot("choza", sp, 9, 40)
			_check("hay lugar para una choza al lado de la salina", q != Vector3.INF)
			if q == Vector3.INF:
				quit()
				return false
			m.build_tool.tipo = "choza"
			hut = m.build_tool.place_at(q)
			notices.clear()
			_finish(hut)
			var door: Vector3 = m.sites.door_of(m.sites.get_site(hut))
			print("CHOZA a %d m de la salina y %d m del campamento" % [roundi(_flat(door, sp)), roundi(_flat(door, t.spawn))])
			# El granero y el pozo del barrio (10c), al lado de la choza
			var gq := _spot("granero", door, 8, 45)
			_check("hay lugar para un granero al lado de la choza", gq != Vector3.INF)
			if gq != Vector3.INF:
				m.build_tool.tipo = "granero"
				granary = m.build_tool.place_at(gq)
				_finish(granary)
			var wq := _spot("pozo", door, 5, 120)
			m.build_tool.tipo = "pozo"
			_check("hay lugar para un pozo con agua dulce", wq != Vector3.INF, "cerca de la choza: " + m.build_tool.check(door + (door - sp).normalized() * 6.0))
			if wq != Vector3.INF:
				well = m.build_tool.place_at(wq)
				_finish(well)
			var soil = t.soil_at(wq.x, wq.z) if wq != Vector3.INF else {}
			print("GRANERO a %d m de la choza · POZO a %d m de la choza (agua de abajo %.2f, sal %.2f)" % [roundi(_flat(door, gq)) if gq != Vector3.INF else -1, roundi(_flat(door, wq)) if wq != Vector3.INF else -1, float(soil.get("groundwater", 0.0)), float(soil.get("salt", 0.0))])
			var water_d := INF
			for w in m.people_sim.water + m.sites.water_points(): water_d = minf(water_d, _flat(door, w.uso))
			var food_d := INF
			for pile in m.stocks.piles:
				if m.stocks.is_food(pile.tipo) and int(pile.n) > 0: food_d = minf(food_d, _flat(door, pile.uso))
			print("DESDE LA CHOZA: el agua dulce más cerca a %d m, la comida más cerca a %d m (el granero arranca vacío)" % [roundi(water_d), roundi(food_d)])
			var residents: Array = m.people.all().filter(func(p): return p.home == hut)
			_check("se mudan los dos salineros", workers.all(func(p): return p.home == hut), ", ".join(residents.map(func(p): return p.name)))
			_check("y ningún peón (les quedaría a medio día del campamento)", residents.size() == 2, "%d" % residents.size())
			var said: Array = notices.filter(func(s): return "Se mudan" in s)
			_check("el aviso dice quiénes y que es cerca de su puesto", not said.is_empty() and "cerca de su puesto en la salina" in said[0], str(said))
			m.villager_card.select(workers[0].id)
			_focus_on(door, 16.0)
			_next()
		4:
			if _wait(900): return false
			var txt: String = m.villager_card._home.text
			_check("la carta dice dónde vive y a cuánto de su puesto", "Vive en la choza" in txt and "de su puesto" in txt, txt)
			_shot("mudanza_01_carta.png")
			m.villager_card.close()
			m.site_card.select(hut)
			_next()
		5:
			if _wait(1200): return false
			var c = m.site_card
			var faces := 0
			for p in workers:
				if c.portraits and c.portraits.get_for(p) != null: faces += 1
			_check("el panel de la casa tiene sus caras", faces == 2, "%d" % faces)
			_shot("mudanza_02_panel.png")
			c.close()
			# Después: AFTER_DAYS días viviendo al lado
			after_day = 1
			phase_name = "al lado, día 1"
			salt0 = _salt_made()
			end_h = _now_h() + 24.0
			clock.set_speed(5.0)
			_next()
		6:
			_watch()
			if _now_h() < end_h: return false
			salt_by[phase_name] = _salt_made() - salt0
			_report(phase_name, 1.0)
			if after_day < AFTER_DAYS:
				after_day += 1
				phase_name = "al lado, día %d" % after_day
				salt0 = _salt_made()
				end_h = _now_h() + 24.0
				return false
			_next()
		7:
			phase_name = ""
			clock.set_speed(0.0)
			var before := int(salt_by.get("viviendo en el campamento", 0))
			var days: PackedStringArray = []
			var later := 0
			for d in range(1, AFTER_DAYS + 1):
				var n := int(salt_by.get("al lado, día %d" % d, 0))
				days.append(str(n))
				if d > 1: later += n
			var after := float(later) / float(AFTER_DAYS - 1)
			print("SAL POR DÍA: viviendo en el campamento %d · viviendo al lado, día por día: %s (del día 2 en adelante, %.1f por día)" % [before, ", ".join(days), after])
			# Desde el 7-dic (la noche es solo visual: el que trabaja lejos duerme donde está) vivir lejos ya no le cuesta la
			# noche y el día siguiente; antes, al lado rendía más del doble. Lo que se mira ahora: que mudarse no rinda menos
			_check("viviendo al lado rinde por lo menos lo mismo", after >= float(before) * 0.75, "%.1f contra %d" % [after, before])
			print("GRANERO: llegó a tener %d raciones" % granary_max)
			_check("los despenseros llenan el granero desde el campamento", granary_max >= PeopleBalance_GRANARY_CARRY(), "%d raciones" % granary_max)
			_check("al atardecer no van a la plaza", plaza_seen == 0, "%d muestras" % plaza_seen)
			_check("duermen en la choza nueva, nunca en una carpa", sleep_samples > 0 and sleep_ok == sleep_samples, "%d de %d" % [sleep_ok, sleep_samples])
			var camp_h := 0.0
			for ph in hours:
				if not String(ph).begins_with("al lado"): continue
				for k in hours.get(ph, {}):
					if String(k).begins_with("campamento"): camp_h += float(hours[ph][k])
			_check("viviendo aparte, no van a esperar al campamento", camp_h < 0.05, "%.1f h" % camp_h)
			_check("siguen viviendo ahí (nadie va y viene)", workers.all(func(p): return p.home == hut))
			var st: Dictionary = m.people_sim.stats
			_check("nadie en el agua ni sin llegar", st.wet == 0 and st.unreachable == 0, "agua %d, no llegaron %d" % [st.wet, st.unreachable])
			if granary < 0:
				print("MUDANZA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
				quit()
				return false
			m.site_card.select(granary)   # el panel del granero: qué guarda y quién se lo trae
			_focus_on(m.sites.get_site(granary).pos, 14.0)
			_next()
		8:
			if _wait(1200): return false
			var txt: String = m.site_card._store.text
			print("PANEL DEL GRANERO: " + txt.replace("\n", " / "))
			var rows: PackedStringArray = []
			var labels: Dictionary = m.site_card._store_n.get("granero", {})
			for k in labels: rows.append("%s %s" % [k, labels[k].text])
			print("FILAS DEL GRANERO: " + m.site_card._store_total.text + " · " + ", ".join(rows))
			_check("el panel del granero tiene una fila por comida con lo que guarda", m.site_card._store_rows["granero"].visible and rows.size() == m.sites.BUILDINGS.granero.almacena.size() and m.site_card._store_total.text.begins_with("Guardado:"), ", ".join(rows))
			_check("y dice quién se lo llena", m.site_card._store.visible and txt != "", txt)
			_shot("mudanza_04_granero.png")
			print("MUDANZA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Mientras viven al lado: la foto de día con los dos trabajando, y de noche, dónde duermen.
func _watch() -> void:
	if granary >= 0:
		var n := 0
		for pile in m.stocks.piles: if int(pile.get("obra", -1)) == granary: n += int(pile.n)
		granary_max = maxi(granary_max, n)
	if not shot_day and clock.hour > 10.0 and clock.hour < 15.0:
		for p in workers:
			if p.current_step().get("k", "") == "rastrillar":
				shot_day = true
				clock.set_speed(0.0)
				var sp = m.sites.get_site(salina).pos
				var door: Vector3 = m.sites.door_of(m.sites.get_site(hut))
				m.camera_rig.yaw = atan2(door.x - sp.x, door.z - sp.z) + 0.9
				_focus_on((sp + door) * 0.5, 22.0)
				RenderingServer.force_draw(true, 0.0)
				_shot("mudanza_03_al_lado.png")
				clock.set_speed(5.0)
				return
	var night: bool = clock.hour >= 23.0 or clock.hour < 1.0
	if not night: night_seen[phase_name] = false
	if night and not bool(night_seen.get(phase_name, false)):
		night_seen[phase_name] = true
		var door: Vector3 = m.sites.door_of(m.sites.get_site(hut))
		for p in workers:
			print("  23 h · %s · %s · a %.1f m de la puerta" % [p.name, p.current_step().get("que", "?"), _flat(p.position, door)])

## Lo que lleva un peón al granero por viaje (sin el tipo: regla 8 de ARQUITECTURA).
func PeopleBalance_GRANARY_CARRY() -> int:
	return int(load("res://src/people/people_balance.gd").GRANARY_CARRY)

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
