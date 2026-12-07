extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El trabajo del campo en el juego (siembra, parte 3: docs/referencias/fase11/siembra_4_trabajo.jpg):
## ocho aldeanos en fila, cada uno en un gesto: arar con la azada, sembrar al voleo con la bolsa al
## hombro, cortar el trigo con la hoz, arrancar nabos, trillar con el mayal, y llevar la gavilla, el
## grano y el lino. Una foto de la fila y una de cerca de cada uno, en dos momentos de su gesto.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_trabajo_campo.gd -- semilla=1234
var OUT := _fotos() + "/salmar_sondas/reinicio/trabajo_campo/"
var fase := 0
var t0 := 0
var m = null
var t = null
var fails := 0
var who: Array = []   # [nombre, persona]
var k := 0
var Plan = null
var View = null

const CASES := ["arar", "sembrar", "hoz", "arrancar", "trillar", "lleva_gavilla"]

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

func _process(_d: float) -> bool:
	if Reloj.ms() > 240000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			Plan = load("res://src/people/plan.gd")
			View = load("res://src/people/people_view.gd")
			var clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			m.people_sim.running = false
			for c in m.find_children("*", "CanvasLayer", true, false): c.visible = false
			m.camera_rig.dof_enabled = false
			var all: Array = m.people.all().filter(func(p): return p.stage(float(clock.day)) == "adulto")
			_check("hay seis adultos (el último lleva la gavilla, el grano y el lino)", all.size() >= 6, "%d" % all.size())
			var c0: Vector3 = t.spawn
			for r in range(20, 80, 2):   # una fila libre, lejos de las carpas y las pilas
				var q: Vector3 = t.spawn + Vector3(r, 0, -r * 0.5)
				m.build_tool.tipo = "choza"
				if m.build_tool.check(q) == "":
					c0 = q
					break
			for i in mini(CASES.size(), all.size()):
				var p = all[i]
				var x := c0.x + (i - 2.5) * 2.4
				p.position = Vector3(x, t.ground_height(x, c0.z), c0.z)
				p.walking = false
				p.step = 0
				p.step_t = 0.0
				p.carry = ""
				p.carry_n = 0
				var look: Vector3 = p.position + Vector3(0, 0, 4.0)   # todos mirando a +z, hacia la cámara de frente
				match CASES[i]:
					"arar": p.plan = [Plan.farm(1, "arar", 4, look, "ara", "nabo")]
					"sembrar": p.plan = [Plan.farm(1, "sembrar", 4, look, "siembra", "nabo")]
					"hoz": p.plan = [Plan.farm(1, "cosechar", 4, look, "cosecha", "trigo")]
					"arrancar": p.plan = [Plan.farm(1, "cosechar", 4, look, "cosecha", "nabo")]
					"trillar":
						p.plan = [Plan.thresh(1, look, "trilla")]
						p.carry = "gavilla"
						p.carry_n = 1
					"lleva_gavilla":
						p.plan = []
						p.carry = "gavilla"
						p.carry_n = 4
					"lleva_grano":
						p.plan = []
						p.carry = "grano"
						p.carry_n = 6
					"lleva_lino":
						p.plan = []
						p.carry = "lino"
						p.carry_n = 4
				for st in p.plan: st.s = 999.0   # que no termine mientras se mira
				who.append([CASES[i], p])
			# Cada uno con su gesto y su herramienta
			var want := {"arar": "cavar", "sembrar": "sembrar", "hoz": "cosechar", "arrancar": "arrancar", "trillar": "talar"}
			for e in who:
				if not want.has(e[0]): continue
				var a: String = View.anim_for(false, e[1].current_step(), 0.0)
				_check("%s: su gesto" % e[0], a == want[e[0]], a)
			var tools := {"arar": "azada", "hoz": "hoz", "arrancar": "", "trillar": "mayal", "sembrar": ""}
			for e in who:
				if not tools.has(e[0]): continue
				var tl: String = View.farm_tool(e[1].current_step())
				_check("%s: su herramienta" % e[0], tl == tools[e[0]], "'%s'" % tl)
			for e in who:
				if String(e[0]).begins_with("lleva_"):
					var sk: String = View.shoulder_kind(e[1].carry, e[1].carry_n)
					_check("%s: al hombro" % e[0], sk != "", sk)
			m.camera_rig.yaw = 0.0
			m.camera_rig.focus(c0, 16.0)
			_next()
		1:
			if _wait(2500): return false
			_shot("trabajo_00_fila.png")
			k = 0
			_next()
		2:
			if k >= who.size():
				fase = 5
				return false
			var p = who[k][1]
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(p.position, 4.6)
			_next()
		3:
			if _wait(1400): return false
			_shot("trabajo_%02d_%s_a.png" % [k + 1, who[k][0]])
			_next()
		4:
			if _wait(450): return false
			_shot("trabajo_%02d_%s_b.png" % [k + 1, who[k][0]])
			k += 1
			fase = 2
		5:   # el que lleva: ahora el grano y después el lino
			var p = who[who.size() - 1][1]
			var kinds := ["grano", "lino"]
			if k - who.size() >= kinds.size():
				print("SONDA_TRABAJO_CAMPO ", "OK" if fails == 0 else "%d FALLAS" % fails)
				quit()
				return false
			p.carry = kinds[k - who.size()]
			p.carry_n = 6
			var sk: String = View.shoulder_kind(p.carry, p.carry_n)
			_check("lleva %s al hombro" % p.carry, sk != "", sk)
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(p.position, 4.6)
			_next()
		6:
			if _wait(1400): return false
			_shot("trabajo_lleva_%s.png" % who[who.size() - 1][1].carry)
			k += 1
			fase = 5
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
