extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## La curtiduría en el juego (paso 12e; docs/ALDEANOS.md 5.21; docs/referencias/fase12/caza_2_cuero_ropa.jpg,
## paneles TANNERY, THE TANNER y CLOTHES). La curtiduría y una cabaña del cazador con tres pieles en su pila:
## el curtidor trae agua para las tinas, agarra una piel, la curte en el caballete (foto) y el abrigo queda
## en su pila (foto); un aldeano sin abrigo va a buscarlo y se lo pone (foto).
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_curtiduria.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/curtiduria/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var tan := -1
var lodge := -1
var tanner = null
var wearer = null
var seen := {}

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
func _view(p: Vector3, zoom: float, turn := 0.5) -> void:
	var s = m.sites.get_site(tan)
	m.camera_rig.yaw = float(s.yaw) + turn
	m.camera_rig.focus(Vector3(p.x, t.ground_height(p.x, p.z), p.z), zoom)
func _place(tipo: String, near: Vector3, r0: int, r1: int, turn := 0.3) -> int:
	m.build_tool.tipo = tipo
	for r in range(r0, r1, 2):
		for k in 16:
			var cand: Vector3 = near + Vector3(cos(k * TAU / 16.0 + turn), 0, sin(k * TAU / 16.0 + turn)) * float(r)
			if m.build_tool.check(cand) == "" and m.harvest.ids_in(cand, 5.0, "arbol", 1).is_empty():
				m.build_tool.set_active(true, tipo)
				m.build_tool.yaw = atan2(t.spawn.x - cand.x, t.spawn.z - cand.z)
				var id: int = m.build_tool.place_at(cand)
				m.build_tool.set_active(false)
				var s = m.sites.get_site(id)
				s.llego = m.sites.pide_of(s).duplicate()
				s.trabajo = m.sites.work_of(s)
				s.estado = "lista"
				m.sites.changed.emit(id)
				return id
	return -1
func _coats() -> int:
	var i: int = m.stocks.drop_pile("abrigo", m.sites.get_site(tan).pos)
	return int(m.stocks.piles[i].n) if i >= 0 else -1

func _process(_d: float) -> bool:
	if Reloj.ms() > 600000: print("FALLA TIMEOUT en la fase %d" % fase); quit(1); return false
	if tanner != null: seen[String(tanner.current_step().get("k", ""))] = true
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.hour = 8.0
			m.weather.force_now("despejado")
			m.people_view.force_tier = "cerca"
			tan = _place("curtiduria", t.spawn, 16, 50)
			_check("hay lugar para la curtiduría", tan >= 0)
			if tan < 0: quit(1); return false
			lodge = _place("cazador", m.sites.get_site(tan).pos, 12, 40, 2.0)
			_check("y para la cabaña del cazador (sus pieles)", lodge >= 0)
			var hp: int = m.stocks.drop_pile("piel", m.sites.get_site(lodge).pos)
			m.stocks.deposit_at(hp, "piel", 3)
			m.sites.set_cupo(tan, 1)
			for p in m.people.all(): p.coat_until = -1.0   # los náufragos arrancan con abrigo (5-dic): acá nadie tiene, para que alguien vaya a buscarlo
			m.people_sim.jobs_dirty = true
			clock.set_speed(3.0)
			_view(m.sites.get_site(tan).pos, 14.0)
			_next()
		1:   # su curtidor curtiendo
			if tanner == null:
				for p in m.people.all():
					if p.job == tan: tanner = p
			if tanner != null and String(tanner.current_step().get("k", "")) == "curtir" and tanner.step_t > 2.0:
				clock.set_speed(1.0)
				_check("trajo agua para las tinas", seen.has("llenar_tinas"), str(seen.keys()))
				_view(tanner.position, 8.0, 0.6)
				t0 = Reloj.ms()
				fase = 2
				return false
			if _wait(150000): return false
			_check("curte una piel", false, str(tanner.current_step()) if tanner else "sin curtidor")
			quit(1)
		2:
			if _wait(1200): return false
			_shot("curtiduria_01_curte.png")
			clock.set_speed(3.0)
			_next()
		3:   # el abrigo en la pila
			if _coats() > 0 or int(m.people_sim.stats.get("vestidos", 0)) > 0:
				_check("cosió un abrigo", true, "%d en la pila" % _coats())
				clock.set_speed(1.0)
				_view(m.sites.get_site(tan).pos, 12.0, 0.2)
				t0 = Reloj.ms()
				fase = 4
				return false
			if _wait(90000): return false
			_check("cosió un abrigo", false, str(tanner.current_step()))
			quit(1)
		4:
			if _wait(800): return false
			_shot("curtiduria_02_abrigo.png")
			clock.set_speed(3.0)
			_next()
		5:   # alguien se lo pone
			for p in m.people.all():
				if p.coat_until > float(clock.day): wearer = p
			if wearer != null:
				_check("alguien se puso el abrigo", true, wearer.name)
				clock.set_speed(1.0)
				_view(wearer.position, 6.0, 1.0)
				t0 = Reloj.ms()
				fase = 6
				return false
			if _wait(90000): return false
			_check("alguien se puso el abrigo", false)
			quit(1)
		6:
			if _wait(1500): return false
			var body: Dictionary = m.people_view._near.get(wearer.id, {})
			var c = body.get("abrigo")
			_check("se le ve puesto", c != null and c.visible)
			_view(wearer.position, 6.0, 1.0)
			_shot("curtiduria_03_puesto.png")
			print("SONDA_CURTIDURIA ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit(0 if fails == 0 else 1)
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
