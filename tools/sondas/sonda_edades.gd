extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Las edades a la vista (paso 11.5·1; docs/referencias/fase11/vida_5_edades.jpg): en fila, de
## izquierda a derecha, un varón y una mujer de 6, 12, 15, 18, 35 y 70 años, quietos frente al
## campamento, de cerca y de costado; los ancianos encorvados de costado; Nerea creciendo: la misma
## persona a los 9, 13, 16 y 20; todos de lejos (el encorvado horneado); y uno de 95 que muere de
## viejo al cambiar el día, con su aviso tranquilo.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_edades.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/edades/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var row: Array = []
var base := Vector3.INF
var grow_i := 0
var cane_shot := false
const AGES := [6.0, 12.0, 15.0, 18.0, 35.0, 70.0]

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

## Quietos un buen rato (el plan de esperar mirando a la cámara).
func _freeze(p) -> void:
	var plan_gd = load("res://src/people/plan.gd")
	p.plan = [plan_gd.wait(600.0, "posa para la foto")]
	p.step = 0
	p.step_t = 0.0

func _process(_d: float) -> bool:
	if Reloj.ms() > 200000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 11.0
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(11.0)
			var person_gd = load("res://src/people/person.gd")
			var rng := RandomNumberGenerator.new()
			rng.seed = 31
			base = t.spawn + Vector3(10, 0, 14)
			for sex_i in 2:
				for k in AGES.size():
					var p = m.people.add(person_gd.new())
					p.name = "Edad %d" % int(AGES[k])
					p.sex = "m" if sex_i == 0 else "f"
					p.born = person_gd.born_for(AGES[k], float(clock.day))
					p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
					p.look = person_gd.random_look(rng)
					var at: Vector3 = base + Vector3(k * 1.6, 0, sex_i * 2.4)
					p.position = Vector3(at.x, t.ground_height(at.x, at.z), at.z)
					p.heading = Vector3(0, 0, 1)
					_freeze(p)
					row.append(p)
			_check("la fila de edades", row.size() == 12)
			var stages: Array = row.slice(0, 6).map(func(p): return p.stage(float(clock.day)))
			_check("las etapas", stages == ["nino", "nino", "nino", "adulto", "adulto", "anciano"], str(stages))
			m.camera_rig.yaw = 0.0
			m.camera_rig.focus(base + Vector3(4.0, 0.8, 1.2), 9.0)
			_next()
		1:
			if _wait(2500): return false
			for p in row: _freeze(p)
			_shot("edades_01_fila.png")
			m.camera_rig.yaw = 0.9
			m.camera_rig.focus(base + Vector3(4.0, 0.8, 1.2), 9.0)
			_next()
		2:
			if _wait(2500): return false
			_shot("edades_02_costado.png")
			# De costado y de cerca, los dos ancianos: encorvados con el bastón (el modificador Stoop)
			var old_m = row[5]
			var adult_m = row[4]
			m.camera_rig.yaw = 1.57
			m.camera_rig.focus((old_m.position + adult_m.position) * 0.5 + Vector3(0, 0.8, 0), 4.0)
			# Cada cuerpo (los de cerca y los del pool) lleva encorvado si y solo si es de anciano (el revisor)
			var stoop_gd = load("res://src/people/stoop.gd")
			var bodies: Array = m.people_view._near.values()
			for k in m.people_view._pool: bodies.append_array(m.people_view._pool[k])
			var wrong: Array = []
			var stooped := 0
			for b in bodies:
				var has := false
				for n in (b.node as Node).find_children("*", "SkeletonModifier3D", true, false):
					if n.get_script() == stoop_gd: has = true
				if has: stooped += 1
				if has != String(b.key).ends_with("_anciano"): wrong.append(String(b.key))
			_check("encorvado si y solo si es anciano", wrong.is_empty() and stooped >= 2, "%d encorvados · mal: %s" % [stooped, str(wrong)])
			# A los 16, el mismo tamaño que a los 15,9 (el modelo de chico es más alto: se iguala)
			var pv = m.people_view
			var person_gd = load("res://src/people/person.gd")
			# La altura de verdad: escala × alto del modelo (el de chico, más alto por la cabeza, se iguala)
			var h159: float = person_gd.age_scale(15.9) * pv.height_fix("f_nino") * float(pv._model_h["f_nino"])
			var h16: float = person_gd.age_scale(16.0) * pv.height_fix("f_adulto") * float(pv._model_h["f_adulto"])
			_check("sin salto de altura a los 16", absf(h16 - h159) / h16 < 0.01, "%.3f → %.3f" % [h159, h16])
			# El encorvado gira el pecho pero no la mano del bastón (el brazo conserva su giro: el revisor)
			for key in ["m_anciano", "f_anciano"]:
				var inst: Node3D = pv._scene(key).instantiate()
				root.add_child(inst)
				var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
				var ap: AnimationPlayer = inst.find_children("*", "AnimationPlayer", true, false)[0]
				ap.play(pv.ANIM_WALK)
				ap.seek(0.3, true)
				var hand := sk.find_bone(pv.HAND_BONE)
				var chest := sk.find_bone(stoop_gd.CHEST)
				var hand0: Basis = sk.get_bone_global_pose(hand).basis.orthonormalized()
				var chest0: Basis = sk.get_bone_global_pose(chest).basis.orthonormalized()
				stoop_gd.apply(sk, stoop_gd.ANGLE)
				var dh: float = (hand0.inverse() * sk.get_bone_global_pose(hand).basis.orthonormalized()).get_rotation_quaternion().get_angle()
				var dc: float = (chest0.inverse() * sk.get_bone_global_pose(chest).basis.orthonormalized()).get_rotation_quaternion().get_angle()
				_check("%s: se encorva el pecho y el bastón sigue derecho" % key, dc > 0.15 and dh < 0.01, "pecho %.3f rad · mano %.4f rad" % [dc, dh])
				inst.queue_free()
			_next()
		3:
			if _wait(2200): return false
			for p in row: _freeze(p)
			_shot("edades_03_ancianos_costado.png")
			# De cerca, del lado del bastón (la mano derecha); la foto, en la fase siguiente
			m.camera_rig.yaw = 1.57
			m.camera_rig.focus(row[5].position + Vector3(0, 0.6, 0), 3.4)
			cane_shot = false
			_next()
		4:
			if not cane_shot:
				if _wait(2200): return false
				for p in row: _freeze(p)
				_shot("edades_03b_baston.png")
				cane_shot = true
				# Nerea creciendo: la misma persona a los 9, 13, 16 y 20 (de a una foto)
				var nerea0 = row[0]
				nerea0.name = "Nerea"
				nerea0.sex = "f"
				grow_i = 0
				m.camera_rig.yaw = 0.0
				m.camera_rig.focus(nerea0.position + Vector3(0, 0.6, 0), 6.0)
				t0 = Reloj.ms()
				return false
			var nerea = row[0]
			var ages := [9.0, 13.0, 16.0, 20.0]
			if grow_i >= ages.size():
				_next()
				return false
			if not _wait(1400):
				_shot("edades_04_nerea_%d.png" % int(ages[grow_i]))
				grow_i += 1
				t0 = Reloj.ms()
			nerea.born = load("res://src/people/person.gd").born_for(ages[mini(grow_i, ages.size() - 1)], float(clock.day))
			if m.people_view._state.has(nerea.id): m.people_view._state[nerea.id].day = -1   # la vista lo recalcula una vez por día: que lo haga ya
			_freeze(nerea)
		5:
			# De lejos: el encorvado también en el horneado (los que se dibujan con MultiMesh)
			m.camera_rig.yaw = 0.5
			m.camera_rig.focus(base + Vector3(4.0, 0.0, 1.2), 75.0)
			# Un anciano de 95 años: al cambiar el día, muere de viejo, con su aviso tranquilo
			var person_gd = load("res://src/people/person.gd")
			var elder = m.people.add(person_gd.new())
			elder.name = "Anselmo"
			elder.sex = "m"
			elder.born = person_gd.born_for(95.0, float(clock.day))
			elder.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
			elder.position = base + Vector3(-3, 0, 0)
			_freeze(elder)
			for p in row:   # los de 70 de la fila tienen ~1 % de morir al cambiar el día: la sonda mira solo a Anselmo
				if p.age(float(clock.day)) >= 65.0: p.born = person_gd.born_for(64.0, float(clock.day))
			clock.day += 1
			_next()
		6:
			if _wait(2500): return false
			for p in row: _freeze(p)
			_shot("edades_05_lejos.png")
			var texts: Array = m.notices.shown.map(func(e): return String(e.text))
			var said := ""
			for x in texts:
				if "Anselmo" in x: said = x
			_check("a los 95, al cambiar el día, muere de viejo con su aviso tranquilo", said.begins_with("Anselmo murió de viejo, a los 95"), said)
			print("SONDA_EDADES ", "OK" if fails == 0 else "%d FALLAS" % fails)
			quit()
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
