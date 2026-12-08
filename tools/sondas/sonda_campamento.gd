extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 8.1 en el juego (docs/ALDEANOS.md, 5.1): el campamento como Manor Lords (carpas,
## pilas, el pozo viejo) y un día entero a ×5 con hambre, sed y sueño. Cuenta por persona las
## comidas, los tragos y las noches en la carpa; saca fotos del campamento, del pozo, de alguien
## agarrando de la pila (cuadro por cuadro), comiendo, y de la noche (nadie afuera).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_campamento.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/campamento/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var camp := {}
var fails := 0
var meals := {}        ## id → comidas en el día
var drinks := {}       ## id → tragos
var slept := {}        ## id → noches en la carpa
var last := {}         ## id → [comidas recordadas, hidratación, escondido]
var shots := {}
var start_day := 0
var start_food := 0
var fps: Array = []
var hidden_22 := -1
var hidden_2 := -1
var out_8 := -1
var frame_shots := 0
var take_id := -1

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

var _trace := {}
func _watch() -> void:
	# Teodric de noche, paso por paso (para entender por qué se acuesta tarde)
	var tv = m.people.get_person(int(OS.get_environment("SIGUE")) if OS.get_environment("SIGUE") != "" else 2)
	if tv and (clock.hour >= 19.0 or clock.hour < 4.0):
		var key := "%s|%d|%s|%d" % [str(tv.plan.size()), tv.step, tv.current_step().get("que", ""), int(clock.hour * 4)]
		if _trace.get("k", "") != key:
			_trace["k"] = key
			print("TEODRIC %05.2f · paso %d/%d %s · camina %s · pos %s · why %s · hambre %.0f sed %.0f desc %.0f" % [clock.hour, tv.step, tv.plan.size(), tv.current_step().get("que", ""), str(tv.walking), str(Vector2(tv.position.x, tv.position.z).round()), str(tv.why.slice(0, 2)), tv.needs.get("saciedad", 0), tv.needs.get("hidratacion", 0), tv.needs.get("descanso", 0)])
	for p in m.people.all():
		var hyd: float = p.needs.get("hidratacion", 100.0)
		var prev: Array = last.get(p.id, [p.meals.size(), hyd, p.resting()])
		last[p.id] = [p.meals.size(), hyd, p.resting()]
		if hyd > prev[1] + 20.0: drinks[p.id] = drinks.get(p.id, 0) + 1
		if prev[2] and not p.resting():
			slept[p.id] = slept.get(p.id, 0) + 1
			print("DESPIERTA %-14s a las %05.2f · descanso %.0f hambre %.0f sed %.0f" % [p.name, clock.hour, p.needs.get("descanso", 0), p.needs.get("saciedad", 0), hyd])
		if not prev[2] and p.resting():
			print("SE ACUESTA %-14s a las %05.2f · descanso %.0f" % [p.name, clock.hour, p.needs.get("descanso", 0)])

func _process(d: float) -> bool:
	if Reloj.ms() > 420000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			camp = root.get_node("/root/Game").camp
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 9.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(9.0)
			print("CAMPAMENTO carpas=%d pilas=%d pozo=%s a %.0f m (agua %.2f, sal %.2f) lagos=%d" % [camp.carpas.size(), camp.pilas.size(),
				str(not camp.pozo.is_empty()), Vector2(camp.pozo.xf.origin.x, camp.pozo.xf.origin.z).distance_to(Vector2(t.spawn.x, t.spawn.z)),
				camp.pozo.agua, camp.pozo.sal, camp.lagos.size()])
			_check("tres carpas, siete pilas (cinco de comida, troncos y piedras: la leña va en la leñera) y el pozo", camp.carpas.size() == 3 and camp.pilas.size() == 7 and not camp.pozo.is_empty())
			_check("el pozo, a una caminata", m.people_sim.water.size() >= 1)
			start_food = m.stocks.total()
			m.camera_rig.yaw = 0.9
			m.camera_rig.focus(t.spawn, 34.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("camp_01_campamento.png")
			var w: Vector3 = camp.pozo.xf.origin
			m.camera_rig.focus(Vector3(w.x, t.ground_height(w.x, w.z), w.z), 12.0)
			_next()
		2:
			if _wait(1500): return false
			_shot("camp_02_pozo.png")
			var pc: Vector3 = camp.pilas[1].xf.origin
			m.camera_rig.focus(Vector3(pc.x, t.ground_height(pc.x, pc.z), pc.z), 11.0)
			_next()
		3:
			if _wait(1500): return false
			_shot("camp_03_pilas.png")
			# Un día entero a ×5, desde las 9
			for p in m.people.all(): last[p.id] = [p.meals.size(), p.needs.get("hidratacion", 100.0), p.resting()]
			start_day = clock.day
			clock.running = true
			clock.set_speed(5.0)
			m.camera_rig.focus(t.spawn, 30.0)
			_next()
		4:
			_watch()
			fps.append(Engine.get_frames_per_second())
			var h: float = clock.hour
			# Alguien agarrando de una pila: la cámara lo sigue y saca 6 cuadros
			if take_id < 0 and frame_shots == 0:
				for p in m.people.all():
					if p.current_step().get("k") == "tomar":
						take_id = p.id
						clock.set_speed(1.0)
						m.camera_rig.focus(Vector3(p.position.x, t.ground_height(p.position.x, p.position.z), p.position.z), 7.0)
						t0 = Reloj.ms()
						break
			if take_id >= 0 and frame_shots < 6:
				if _wait(250 + frame_shots * 420): return false
				_shot("camp_04_agarra_%d.png" % frame_shots)
				frame_shots += 1
				if frame_shots == 6:
					var p = m.people.get_person(take_id)
					print("AGARRÓ: ", p.name if p else "?", " · ahora: ", p.current_step().get("que", "") if p else "")
					clock.set_speed(5.0)
					m.camera_rig.focus(t.spawn, 30.0)
				return false
			if not shots.has("come") and h > 12.2:
				for p in m.people.all():
					if p.current_step().get("k") == "comer":
						clock.set_speed(1.0)
						m.camera_rig.focus(Vector3(p.position.x, t.ground_height(p.position.x, p.position.z), p.position.z), 6.0)
						shots["come"] = p.id
						t0 = Reloj.ms()
						break
			if shots.get("come", -1) is int and shots.get("come", -1) >= 0 and not shots.has("come_foto") and not _wait(600):
				_shot("camp_05_come.png")
				shots["come_foto"] = true
				clock.set_speed(5.0)
				m.camera_rig.focus(t.spawn, 30.0)
			if not shots.has("bebe"):
				for p in m.people.all():
					if p.current_step().get("k") == "beber" and p.step_t > 1.0:
						clock.set_speed(1.0)
						m.camera_rig.focus(Vector3(p.position.x, t.ground_height(p.position.x, p.position.z), p.position.z), 6.0)
						shots["bebe"] = p.id
						t0 = Reloj.ms()
						break
			elif not shots.has("bebe_foto") and not _wait(500):
				_shot("camp_06_toma_agua.png")
				shots["bebe_foto"] = true
				clock.set_speed(5.0)
				m.camera_rig.focus(t.spawn, 30.0)
			if hidden_22 < 0 and h >= 22.5 and clock.day == start_day:
				hidden_22 = m.people.all().filter(func(p): return p.resting()).size()
				for p in m.people.all():
					if not p.resting(): print("AFUERA 22:30 %-14s %s · %s · hambre %.0f sed %.0f descanso %.0f · %s" % [p.name, p.trait_text(), p.current_step().get("que", ""), p.needs.get("saciedad", 0), p.needs.get("hidratacion", 0), p.needs.get("descanso", 0), str(p.why.slice(0, 3))])
				m.atmosphere.apply_hour(h)
				_shot("camp_07_noche.png")
			if hidden_2 < 0 and clock.day == start_day + 1 and h >= 2.0 and h < 5.0:
				hidden_2 = m.people.all().filter(func(p): return p.resting()).size()
			if out_8 < 0 and clock.day == start_day + 1 and h >= 8.5:
				# Despiertos: afuera, o adentro sin dormir (el friolento que se calienta en la carpa una
				# mañana fría está despierto: es el frío del 8.2, no quedarse dormido)
				out_8 = m.people.all().filter(func(p): return not p.resting() or p.current_step().get("k", "") != "dormir").size()
				for p in m.people.all():
					if p.resting(): print("ADENTRO 8:30 %-14s %s · %s · hambre %.0f sed %.0f descanso %.0f · %s" % [p.name, p.trait_text(), p.current_step().get("que", ""), p.needs.get("saciedad", 0), p.needs.get("hidratacion", 0), p.needs.get("descanso", 0), str(p.why.slice(0, 3))])
				_shot("camp_08_manana.png")
			if clock.day == start_day + 1 and h >= 9.0:
				clock.set_speed(1.0)
				clock.running = false
				_next()
		5:
			var st: Dictionary = m.people_sim.stats
			var n: int = m.people.count()
			print("DIA meals=%d drinks=%d sleeps=%d urgent=%d decisions=%d unreachable=%d retargets=%d wet=%d/%d deaths=%d" % [st.meals, st.drinks, st.sleeps, st.urgent, st.decisions, st.unreachable, st.get("retargets", 0), st.wet, st.samples, st.deaths])
			for p in m.people.all():
				print("PERSONA %-14s comidas=%s tragos=%d noches=%d · hambre %.0f sed %.0f descanso %.0f vida %.0f · %s" % [p.name, str(p.meals), drinks.get(p.id, 0), slept.get(p.id, 0),
					p.needs.get("saciedad", 0), p.needs.get("hidratacion", 0), p.needs.get("descanso", 0), p.health, p.current_step().get("que", "")])
			var per_meals: float = float(st.meals) / n
			var per_drinks: float = float(st.drinks) / n
			_check("dos o tres comidas por día", per_meals >= 1.8 and per_meals <= 3.4, "%.1f" % per_meals)
			_check("uno a tres tragos por día (la sed baja 3 por hora y toman hasta llenarse: docs/ALDEANOS.md 5.37)", per_drinks >= 1.2 and per_drinks <= 3.5, "%.1f" % per_drinks)
			# Desde el 7-dic la noche es solo visual: se duerme cuando se cansa, a cualquier hora (en la carpa si queda cerca)
			_check("todos durmieron cuando se cansaron", m.people.all().all(func(p): return int(slept.get(p.id, 0)) >= 1 or p.resting()), "durmieron: %s · a las 2, %d de %d adentro" % [str(slept.values()), hidden_2, n])
			print("A LAS 22:30 durmiendo %d de %d (ya no es una regla: la hora no manda, 7-dic)" % [hidden_22, n])
			_check("de mañana, nadie sigue durmiendo", out_8 == n, "%d de %d" % [out_8, n])
			_check("cada uno durmió", slept.size() == n, str(slept.size()))
			_check("nadie murió", st.deaths == 0)
			_check("las raciones cuadran", m.stocks.total() + m.stocks.eaten_total() + m.stocks.spoiled_total() + m.sites.stored_food() + m.people.all().filter(func(p): return p.carry != "").size() == start_food,
				"quedan %d, comidas %d" % [m.stocks.total(), m.stocks.eaten_total()])
			_check("nadie en el agua", st.wet == 0)
			fps.sort()
			# Con los gráficos de las sondas (baja y tope de 30) no se mide si sobra: que llegue al tope
			_check("FPS", fps[fps.size() / 2] > (50 if OS.get_environment("SALMAR_GRAFICOS").to_lower() in ["alta", "alto"] else 27), "mediana %.0f, peor 5%% %.0f" % [fps[fps.size() / 2], fps[fps.size() / 20]])
			print("CAMPAMENTO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
