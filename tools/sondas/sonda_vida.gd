extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La vida de la gente: barritas sobre la cabeza al recibir daño (como Farthest Frontier),
## los sanos sin barra, F3 que cambia el modo, la vida que vuelve sola y una muerte que deja
## todo limpio (registro, bucle, dibujo y guardado).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
var OUT: String = _fotos() + "/salmar_sondas/reinicio/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var died := []
var hurt_ids := []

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

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			root.get_node("/root/Events").person_died.connect(func(id, n, c): died.append([id, n, c]))
			m.camera_rig.yaw = 0.7
			m.camera_rig.focus(t.spawn, 18.0)
			_check("sanos, sin barras", m.health_bars.shown == 0, "%d" % m.health_bars.shown)
			var list: Array = m.people.all()
			for k in 3:
				m.people_sim.hurt(list[k], [15.0, 50.0, 85.0][k], "un ataque de prueba", true)
				hurt_ids.append(list[k].id)
			_next()
		1:
			if _wait(1200): return false
			_check("tres atacados, tres barras", m.health_bars.shown == 3, "%d" % m.health_bars.shown)
			_shot("vida_01_cerca.png")
			m.camera_rig.focus(t.spawn, 70.0)
			_next()
		2:
			if _wait(1200): return false
			_shot("vida_02_lejos.png")
			m.health_bars.next_mode()   # F3: todos
			_next()
		3:
			if _wait(300): return false
			_check("F3: todos con barra", m.health_bars.shown == m.people.count(), "%d de %d" % [m.health_bars.shown, m.people.count()])
			m.health_bars.next_mode()   # ninguna
			_next()
		4:
			if _wait(300): return false
			_check("F3: ninguna barra", m.health_bars.shown == 0)
			m.health_bars.next_mode()   # vuelve a solo heridos
			# La vida vuelve sola: una hora de juego
			var p = m.people.get_person(hurt_ids[0])
			var before: float = p.health
			clock.set_speed(5.0)
			_next()
			t0 = Reloj.ms()
			set_meta("before", before)
		5:
			if _wait(4500): return false   # ~1 hora de juego a ×5
			clock.set_speed(1.0)
			var p = m.people.get_person(hurt_ids[0])
			_check("la vida vuelve sola, despacio", p.health > get_meta("before") and p.health < 100.0, "%.1f → %.1f" % [get_meta("before"), p.health])
			# Una muerte: sale limpio
			var victim = m.people.get_person(hurt_ids[2])
			var vid: int = victim.id
			var before_n: int = m.people.count()
			m.people_sim.hurt(victim, 999.0, "prueba")
			_check("muere y sale del registro", m.people.count() == before_n - 1 and m.people.get_person(vid) == null)
			_check("avisa (para la Crónica)", died.size() == 1 and died[0][0] == vid, str(died))
			set_meta("vid", vid)
			_next()
		6:
			if _wait(1500): return false
			var vid: int = get_meta("vid")
			_check("el bucle lo soltó", not m.people_sim._lods.has(vid) and not m.people_sim._walks.has(vid))
			_check("el dibujo lo soltó", not m.people_view._state.has(vid) and not m.people_view._near.has(vid))
			var r = m.partidas.save_to("prueba_vida")
			var txt := FileAccess.get_file_as_string(String(load("res://src/core/save_store.gd").base_dir()).path_join("prueba_vida.json"))
			var data = JSON.parse_string(txt)
			var people_txt := JSON.stringify(_section(data, "gente"))   # solo la gente: los animales (12a) también guardan "id" y los números coinciden
			_check("se guarda sin él", r.ok and people_txt != "null" and not ('"id":%d,' % vid) in people_txt, "%d caracteres de gente" % people_txt.length())
			_check("la vida de los heridos se guarda", '"salud"' in txt)
			DirAccess.remove_absolute(String(load("res://src/core/save_store.gd").base_dir()).path_join("prueba_vida.json"))
			print("VIDA: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"

## La sección `name` de una partida guardada, esté donde esté (la busca en el árbol).
func _section(d, name: String):
	if d is Dictionary:
		if d.has(name): return d[name]
		for k in d:
			var r = _section(d[k], name)
			if r != null: return r
	return null
