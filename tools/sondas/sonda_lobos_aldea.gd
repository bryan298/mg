extends SceneTree
## Los lobos en una partida de verdad (6-dic): carga la aldea guardada («aldea» de la carpeta de sondas que
## diga SALMAR_SONDAS), manda adultos en tandas a trabajar junto a la guarida más cerca de las casas
## (desarmados que juntan leña seca y leñadores con el hacha), de día y de noche, y cuenta: ataques, caídos,
## rematados (con cuántos lobos lo atacaban), levantados, rescatados, muertos y los avisos. No guarda nada.
## (docs/ALDEANOS.md 5.21, 5.24 y 5.27.)
## Uso: SALMAR_SONDAS=mue_314 Godot --headless --fixed-fps 30 --path . --audio-driver Dummy
##        -s tools/sondas/sonda_lobos_aldea.gd -- paso=fijo [horas=48] [tanda=3] [cada=3] [tope=420]
var fase := 0
var first = null
var m = null
var clock = null
var Fight = load("res://src/work/fight.gd")
var Plan = load("res://src/people/plan.gd")
var den := -1
var den_pos := Vector3.ZERO
var den_r := 0.0
var horas := 48.0
var tanda := 3
var cada := 3.0
var tope := 420
var hondo := false     ## hondo=1: adentro del territorio (0,15–0,6 del radio) en vez del borde (0,55–0,95)
var h0 := 0.0
var last_wave := -100.0
var sent := {}          ## id → veces que fue
var sortie := {}        ## id → hora en que salió
var armed_of := {}      ## id → con la herramienta (lo que se le mandó)
var notices: Array = []
var prev := {}          ## id → {hunted, armed, health, fallen, carried, name}
var attack_ep := {}     ## id → en un ataque ahora
var ataques := 0
var ataques_armados := 0
var mordidos := {}
var caidas: Array = []  ## {id, name, pack, armed, h, fin}
var rem: Array = []     ## rematados: {name, pack, armed}
var muertos: Array = []
var prev_stats := {"rematados": 0, "caidos": 0}
var t_real0 := 0
var last_print := 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() != 2: continue
		match kv[0]:
			"horas": horas = float(kv[1])
			"tanda": tanda = int(kv[1])
			"cada": cada = float(kv[1])
			"tope": tope = int(kv[1])
			"hondo": hondo = kv[1] == "1"
	rng.seed = 314
	change_scene_to_file("res://src/main/main.tscn")

func _ready_world() -> bool:
	var cs = current_scene
	return cs != null and "nav" in cs and cs.nav != null and cs.nav.pending == 0 and cs.nav.tiles > 0 and "people_sim" in cs and cs.people_sim != null and cs.people_sim.running

func _now() -> float: return m.people_sim.now_hours()

func _process(_dt: float) -> bool:
	if fase == 0:
		if not _ready_world(): return false
		first = current_scene
		var r: Dictionary = current_scene.partidas.load_from("aldea")
		if not bool(r.get("ok", false)):
			# Sin partida no hay aldea que probar (el lote la corre sin haber jugado la aldea): no es una falla, como
			# sonda_aldea_fotos (el revisor del 6-dic: con quit(1) el lote nuevo la marcaba fallada en cada corrida)
			print("SIN_PARTIDA no hay ranura «aldea» en esta carpeta de sondas (%s): corré antes tools/sondas/aldea.sh y pasá SALMAR_SONDAS=mue_<semilla>" % String(r.get("error", "?")))
			quit(0)
			return false
		fase = 1
	elif fase == 1:
		if current_scene == first or not _ready_world(): return false
		m = current_scene
		clock = root.get_node("/root/Clock")
		root.get_node("/root/Events").notify.connect(func(text, _k): notices.append([_now(), String(text)]))
		var homes: Array = m.sites.sites.filter(func(s): return String(s.estado) == "lista")
		var c := Vector3.ZERO
		for s in homes: c += s.pos
		c /= maxf(homes.size(), 1.0)
		var best := INF
		for pl in m.wildlife.places:
			if String(pl.especie) != "lobo": continue
			var d := Vector2(pl.centro.x - c.x, pl.centro.z - c.z).length()
			var n: int = m.wildlife.animals.keys().filter(func(id): return int(m.wildlife.animals[id].lugar) == int(pl.i)).size()
			print("GUARIDA %d en (%d, %d) · a %d m de la aldea · radio %.0f · lobos %d" % [int(pl.i), int(pl.centro.x), int(pl.centro.z), int(d), float(pl.radio), n])
			if d < best and n > 0:
				best = d
				den = int(pl.i)
		if den < 0: print("SIN_GUARIDA"); quit(1); return false
		den_pos = m.wildlife.places[den].centro
		den_r = float(m.wildlife.places[den].radio)
		h0 = _now()
		var adults: Array = m.people.all().filter(func(p): return p.age(float(clock.day)) >= 18.0)
		print("INICIO día %d hora %.1f · gente %d · adultos %d · guarida %d a %d m" % [clock.day, clock.hour, m.people.all().size(), adults.size(), den, int(best)])
		clock.set_speed(30.0)
		t_real0 = Time.get_ticks_msec()
		fase = 2
	elif fase == 2:
		var now := _now()
		_track(now)
		if now - last_wave >= cada:
			last_wave = now
			_wave(now)
		if Time.get_ticks_msec() - last_print > 30000:
			last_print = Time.get_ticks_msec()
			_summary("PARCIAL")
		if now - h0 >= horas or Time.get_ticks_msec() - t_real0 > tope * 1000:
			_summary("FINAL")
			quit(0)
	return false

## Una tanda: los adultos sanos que menos fueron, a un lugar adentro del territorio. Se alternan desarmados
## (juntan leña seca) y leñadores con el hacha.
func _wave(now: float) -> void:
	var day := float(clock.day)
	var free: Array = m.people.all().filter(func(p): return p.age(day) >= 18.0 and p.fallen < 0.0 and p.carried_by < 0 and p.health >= 70.0 and p.sick == "" and now - float(sortie.get(p.id, -100.0)) > 8.0 and not String(p.current_step().get("k", "")) in ["rescatar", "acostar", "reposar", "paciente", "pelear", "caido"])
	free.sort_custom(func(a, b): return int(sent.get(a.id, 0)) < int(sent.get(b.id, 0)))
	var names: Array = []
	for i in mini(tanda, free.size()):
		var p = free[i]
		var ang := rng.randf() * TAU
		var spot: Vector3 = den_pos + Vector3(cos(ang), 0, sin(ang)) * den_r * (rng.randf_range(0.15, 0.6) if hondo else rng.randf_range(0.55, 0.95))
		var armed := (int(sent.get(p.id, 0)) + i) % 2 == 1
		var job: Dictionary = Plan.work(-1, 240.0, "talar", den_pos, "tala junto a la guarida") if armed else Plan.wait(240.0, "junta leña seca junto a la guarida", den_pos)
		m.people_sim.interrupt(p)
		p.plan = [Plan.go_to(spot, "va al bosque de la guarida"), job]
		p.step = 0
		p.step_t = 0.0
		sent[p.id] = int(sent.get(p.id, 0)) + 1
		sortie[p.id] = now
		armed_of[p.id] = armed
		names.append("%s%s" % [p.name.get_slice(" ", 0), " (hacha)" if armed else ""])
	print("TANDA %.1f h (día %d %.1f) → %s" % [now - h0, clock.day, clock.hour, ", ".join(names)])

func _track(now: float) -> void:
	var run = m.wildlife_run
	var alive := {}
	for p in m.people.all():
		alive[p.id] = true
		var hunted: bool = run.hunted(p.id)
		var was: Dictionary = prev.get(p.id, {})
		if hunted and not bool(attack_ep.get(p.id, false)):
			attack_ep[p.id] = true
			ataques += 1
			if Fight.armed_step(p.current_step()): ataques_armados += 1
		elif not hunted: attack_ep[p.id] = false
		if not was.is_empty() and p.health < float(was.health) - 0.5 and bool(was.hunted): mordidos[p.id] = true
		# cayó (lo deja la manada tendido)
		if not was.is_empty() and p.fallen >= 0.0 and float(was.fallen) < 0.0:
			var rec := {"id": p.id, "name": p.name.get_slice(" ", 0), "pack": int(m.people_sim.stats.get("manada_al_caer", -1)), "armed": bool(was.armed), "h": now, "lobos": bool(was.hunted), "aviso_nadie": false, "levantado": -1.0, "fin": ""}
			caidas.append(rec)
			print("CAE %s · %.1f h (hora %.1f) · manada %d · armado %s · por lobos %s · vida %.1f · a %.0f m del centro (radio %.0f)" % [rec.name, now - h0, clock.hour, rec.pack, rec.armed, rec.lobos, p.health, Vector2(p.position.x - den_pos.x, p.position.z - den_pos.z).length(), den_r])
		for rec in caidas:
			if int(rec.id) != p.id or rec.fin != "": continue
			if p.carried_by >= 0 and float(rec.levantado) < 0.0:
				rec.levantado = now
				print("LEVANTADO %s · %.1f h después de caer · por %s" % [rec.name, now - float(rec.h), m.people.get_person(p.carried_by).name.get_slice(" ", 0)])
			if p.fallen < 0.0:
				rec.fin = "rescatado"
				print("RESCATADO %s · %.1f h después de caer · vida %.1f" % [rec.name, now - float(rec.h), p.health])
		prev[p.id] = {"hunted": hunted, "armed": Fight.armed_step(p.current_step()), "health": p.health, "fallen": p.fallen, "name": p.name.get_slice(" ", 0)}
	# rematados (stats del PeopleSim)
	var r := int(m.people_sim.stats.get("rematados", 0))
	if r > int(prev_stats.rematados):
		prev_stats.rematados = r
		rem.append({"pack": int(m.people_sim.stats.get("manada_al_caer", -1)), "h": now})
	# muertos
	for id in prev.keys():
		if alive.has(id): continue
		var was: Dictionary = prev[id]
		var cause := ""
		for i in range(notices.size() - 1, maxi(notices.size() - 30, -1), -1):
			var n: String = notices[i][1]
			if n.begins_with(String(was.name)) and n.contains("murió"):
				cause = n
				break
		muertos.append({"name": was.name, "armed": bool(was.armed), "h": now, "causa": cause, "hunted": bool(was.hunted)})
		print("MUERE %s · %.1f h · armado %s · %s" % [was.name, now - h0, was.armed, cause])
		for rec in caidas:
			if int(rec.id) == int(id) and rec.fin == "": rec.fin = "murió tendido"
		prev.erase(id)
	# el aviso de que nadie va
	for rec in caidas:
		if bool(rec.aviso_nadie): continue
		for n in notices:
			if float(n[0]) >= float(rec.h) - 0.01 and String(n[1]).begins_with("Nadie se acerca a levantar a %s" % rec.name):
				rec.aviso_nadie = true
				print("AVISO %.1f h · %s" % [float(n[0]) - h0, n[1]])
				break

func _summary(tag: String) -> void:
	var now := _now()
	var by_pack := {}
	for x in rem: by_pack[int(x.pack)] = int(by_pack.get(int(x.pack), 0)) + 1
	var falls_by_pack := {}
	for x in caidas:
		if bool(x.lobos): falls_by_pack[int(x.pack)] = int(falls_by_pack.get(int(x.pack), 0)) + 1
	var wolf_notes := notices.filter(func(n): return String(n[1]).begins_with("¡Lobos!")).size()
	var nadie := notices.filter(func(n): return String(n[1]).begins_with("Nadie se acerca a levantar"))
	var by_wolves := muertos.filter(func(x): return String(x.causa).contains("lobo")).size()
	print("%s %.1f h de juego (día %d %.1f) · real %d s · salidas %d" % [tag, now - h0, clock.day, clock.hour, (Time.get_ticks_msec() - t_real0) / 1000, sent.values().reduce(func(a, b): return a + b, 0)])
	print("  ataques (episodios de acecho/ataque) %d (con la herramienta en la mano %d) · mordidos %d · avisos «¡Lobos!» %d" % [ataques, ataques_armados, mordidos.size(), wolf_notes])
	print("  volteados por la manada %d: rematados %d por manada %s · tendidos %d por manada %s" % [rem.size() + falls_by_pack.values().reduce(func(a, b): return a + b, 0), rem.size(), str(by_pack), falls_by_pack.values().reduce(func(a, b): return a + b, 0), str(falls_by_pack)])
	print("  stats people_sim: rematados %d · caidos %d" % [int(m.people_sim.stats.get("rematados", 0)), int(m.people_sim.stats.get("caidos", 0))])
	for x in caidas:
		print("  caído %s · manada %d · armado %s · levantado %s · %s · aviso «Nadie se acerca» %s" % [x.name, x.pack, x.armed, ("a las %.1f h" % (float(x.levantado) - float(x.h))) if float(x.levantado) >= 0.0 else "no", x.fin if x.fin != "" else "sigue tendido", x.aviso_nadie])
	print("  muertos %d (por lobos %d): %s" % [muertos.size(), by_wolves, str(muertos.map(func(x): return "%s: %s" % [x.name, x.causa]))])
	print("  avisos «Nadie se acerca» %d: %s" % [nadie.size(), str(nadie.map(func(n): return n[1]))])
