extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Que el ánimo tenga consecuencias en el juego (paso 11.5·6; docs/referencias/fase12/interfaz_5_caza_salud_animo.jpg,
## panel "Village mood"). El medallón del ánimo de la aldea arriba, al lado de la gente, con la cara y la
## banda, y su globo con las razones (+ y −) y lo que causa (foto con el globo abierto). Una familia
## desesperada: a los 3 días avisa que piensa irse (la carta lo dice) y, si sigue, se va de la isla (el
## aviso, la gente que baja, la casa que queda libre).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_animo.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/animo/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var notices: Array = []
var head = null
var mate = null
var count0 := 0
var gone: Array = []          ## los ids de la familia que se va (la pareja y sus hijos chicos)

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
func _now() -> float:
	return float(clock.day) + clock.hour / 24.0

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if fase >= 3 and fase <= 4 and head != null and m.people.get_person(head.id) != null:
		head.mood_avg = 10.0   # la simulación lo suaviza hacia el del momento: se lo sostiene desesperado (el revisor)
		mate.mood_avg = 10.0
	match fase:
		0:
			m = current_scene
			if m == null or not "top_bar" in m or m.top_bar == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.day = 12
			clock.hour = 10.0
			m.weather.force_now("despejado")
			root.get_node("/root/Events").notify.connect(func(text, _k): notices.append(String(text)))
			_next()
		1:   # el medallón
			if _wait(1500): return false
			var mood_label = m.top_bar._mood
			var cell = mood_label.get_parent().get_parent()
			_check("el medallón del ánimo, arriba", mood_label != null and String(mood_label.text) in ["desesperado", "desanimado", "tranquilo", "contento", "animado"], String(mood_label.text))
			_check("con su cara", m.top_bar._mood_face.texture != null)
			var tip: String = cell.tooltip_text
			_check("el globo dice las razones y lo que causa", tip.begins_with("El ánimo de la aldea:") and tip.contains("náufragos"), tip.replace("\n", " / "))
			# El globo abierto: el mouse quieto sobre el medallón
			var ev := InputEventMouseMotion.new()
			ev.position = cell.get_global_rect().get_center()
			Input.parse_input_event(ev)
			_next()
		2:
			if _wait(1800): return false
			_shot("animo_01_medallon.png")
			# Una familia desesperada: el primer adulto y su pareja
			var adults: Array = m.people.all().filter(func(p): return p.age(_now()) >= 18.0)
			head = adults[0]
			mate = adults[1]
			head.partner = mate.id
			mate.partner = head.id
			count0 = m.people.count()
			for p in [head, mate]:
				p.needs["saciedad"] = 0.0
				p.mood_avg = 10.0
			head.despair_since = _now() - 3.2
			_next()
		3:
			if _wait(3000): return false
			var warned := notices.any(func(n): return n.contains("piensa en irse de la isla"))
			_check("a los 3 días desesperado, avisa que piensa irse", warned and head.leave_warned, str(notices.slice(-2)))
			var words: String = load("res://src/ui/villager_card.gd").mood_words(head, 10.0, _now())
			_check("la carta lo dice", words.contains("piensa en irse"), words)
			head.despair_since -= 2.0   # pasan dos días más, igual de mal
			gone = _family()
			_next()
		4:
			if _wait(3000): return false
			var left := notices.any(func(n): return n.begins_with("Se fueron de la isla"))
			_check("se va con los suyos", left and m.people.get_person(head.id) == null and m.people.get_person(mate.id) == null, str(notices.slice(-2)))
			_check("se fueron los suyos (la pareja y sus hijos chicos)", gone.all(func(i): return m.people.get_person(i) == null), "se fueron %d: %d → %d" % [gone.size(), count0, m.people.count()])
			_check("nadie queda con pareja fantasma", m.people.all().all(func(p): return p.partner < 0 or m.people.get_person(p.partner) != null))
			print("SONDA_ANIMO ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

## Los ids de la familia de `head`, como Mood.family_of (sin nombrar el tipo: regla 8).
func _family() -> Array:
	var now := _now()
	var out: Array = [head.id, mate.id]
	for p in m.people.all():
		if (head.id in p.parents or mate.id in p.parents) and p.age(now) < 16.0: out.append(p.id)
	return out

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
