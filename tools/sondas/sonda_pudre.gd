extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## El paso 11c en el juego: la comida que se pudre. Un día de verano, la choza del pescador con 24
## pescados frescos en su pila (sin pescadores: que no entre pescado nuevo); el panel y la barra de
## arriba dicen cuánto se pudre por día; la gente come primero lo que antes se pudre; al pasar el
## día la pila bajó, el aviso dice lo que se pudrió y la cuenta cierra (nada se crea ni se pierde:
## lo podrido también cuenta). Después, en invierno con helada, casi no se pudre.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_pudre.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/pudre/"
const FISH := 24
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var fails := 0
var hut := -1
var pile := -1
var start_food := 0
var made0 := 0
var day0 := 0
var notices: Array = []
var shot_card := false
var winter_n := 0
var winter_rot0 := 0
var winter_h := 0.0
var winter_rate := -1.0
var extra := 0   ## el pescado que la sonda agrega para el invierno (no es cosechado)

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

## Toda la comida: en las pilas, en las manos, comida y podrida.
func _food() -> int:
	var hands := 0
	for p in m.people.all():
		if m.stocks.is_food(p.carry): hands += p.carry_n
	return m.stocks.total() + m.stocks.eaten_total() + m.stocks.spoiled_total() + m.sites.stored_food() + hands

## De costado a la choza, con el agua a un lado (del otro la tapa el bosque), como la sonda de la pesca.
func _side_view(zoom: float) -> void:
	var hp: Vector3 = m.sites.get_site(hut).pos
	var pier = m.sites_view.pier_of(hut)
	var to_water: Vector3 = (pier.global_position - hp) if pier else Vector3(0, 0, 1)
	m.camera_rig.yaw = atan2(to_water.x, to_water.z) - PI * 0.5
	_focus_on(hp, zoom)

func _coast_spot() -> Vector3:
	m.build_tool.tipo = "pescador"
	for ring in range(10, 160, 4):
		for k in 32:
			var a := k * TAU / 32.0
			var q: Vector3 = t.spawn + Vector3(cos(a), 0, sin(a)) * float(ring)
			if m.build_tool.check(q) == "": return q
	return Vector3.INF

func _process(_d: float) -> bool:
	if Reloj.ms() > 540000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "site_card" in m or m.people_sim == null or not m.people_sim.running: return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			root.get_node("/root/Events").notify.connect(func(text, kind): notices.append(text))
			clock.running = false
			clock.day = 7 + 4   # verano
			clock.hour = 9.0
			m.weather.force_now("despejado")
			var spot := _coast_spot()
			_check("hay costa para la choza del pescador", spot != Vector3.INF)
			if spot == Vector3.INF:
				quit()
				return false
			hut = m.sites.place("pescador", spot)
			var s = m.sites.get_site(hut)
			var info: Dictionary = m.sites.BUILDINGS["pescador"]
			s.llego = info.pide.duplicate()
			s.trabajo = float(info.trabajo)
			s.estado = "lista"
			m.sites.changed.emit(hut)
			m.sites.set_cupo(hut, 0)   # sin pescadores: que no entre pescado nuevo
			for i in m.stocks.piles.size():
				if int(m.stocks.piles[i].get("obra", -1)) == hut and m.stocks.piles[i].tipo == "pescado_fresco": pile = i
			_check("la choza tiene su pila de pescado", pile >= 0)
			if pile < 0:
				quit()
				return false
			m.stocks.deposit_at(pile, "pescado_fresco", FISH)
			start_food = _food()
			made0 = int(m.stocks.produced_food())
			day0 = clock.day
			_side_view(24.0)
			clock.running = true
			clock.set_speed(5.0)
			_next()
		1:
			# Pasa el día: a media mañana, el panel de la choza
			if not shot_card and clock.hour >= 11.0:
				shot_card = true
				clock.set_speed(0.0)
				m.site_card.select(hut)
				t0 = Reloj.ms()
				fase = 10
				return false
			if clock.day == day0: return false
			clock.set_speed(0.0)
			_next()
		10:
			if _wait(900): return false
			var c = m.site_card
			_check("el panel dice cuánto se pudre por día", "se pudren" in c._pile_text.text or "se pudre uno" in c._pile_text.text, c._pile_text.text)
			var bar_tip: String = (m.top_bar._food.get_parent().get_parent() as Control).tooltip_text
			_check("la barra de arriba también", "se pudren" in bar_tip, bar_tip.replace("\n", " / "))
			_shot("pudre_01_panel.png")
			c.close()
			# De cerca: la pila con las manchas y la nube de moscas (panel 1 de la referencia)
			var cp = m.camp_view._piles[pile]
			var fl = cp.get("flies")
			_check("las moscas vuelan sobre el pescado", fl != null and fl.emitting and fl.amount >= 10, "%s" % ("sin moscas" if fl == null else "%d" % fl.amount))
			var tint: Color = (cp.comida[0] as GeometryInstance3D).get_instance_shader_parameter("rot") if not cp.comida.is_empty() else Color(0, 0, 0, 0)
			_check("y se ve podrido", tint.a > 0.4, "%.2f" % tint.a)
			_focus_on(m.stocks.piles[pile].centro, 5.0)
			fase = 11
			t0 = Reloj.ms()
		11:
			if _wait(900): return false
			_shot("pudre_02_moscas_de_cerca.png")
			_side_view(24.0)
			clock.set_speed(5.0)
			fase = 1
		2:
			if _wait(1500): return false
			var left := int(m.stocks.piles[pile].n)
			var rotten := int(m.stocks.spoiled.get("pescado_fresco", 0))
			var ate := int(m.stocks.eaten.get("pescado_fresco", 0))
			print("PILA: %d de %d · podridos %d · comidos %d · aire %.1f °C" % [left, FISH, rotten, ate, m.people_sim.air_c])
			# Cuántos se comen varía con el día (2 a 4 podridos): lo que importa es que se pudre parte y el resto se come
			_check("en un día de verano se pudre parte del pescado fresco (el resto se lo comen primero)", rotten >= 2 and rotten + ate >= 8, "%d podridos, %d comidos" % [rotten, ate])
			_check("la gente come primero lo que antes se pudre", ate >= 1, "%d pescados comidos" % ate)
			var said := notices.filter(func(n): return String(n).begins_with("Se pudri"))
			_check("a la mañana avisa lo que se pudrió", not said.is_empty(), str(said))
			var made := int(m.stocks.produced_food()) - made0
			_check("nada se crea ni se pierde (lo podrido cuenta)", _food() == start_food + made, "%d contra %d + %d" % [_food(), start_food, made])
			_focus_on(m.sites.get_site(hut).pos, 16.0)
			_shot("pudre_03_al_dia_siguiente.png")
			# El invierno: helado, casi no se pudre
			clock.day = 3 * 7 + 3
			clock.hour = 6.0
			m.weather.force_now("nevada")
			var add := FISH - int(m.stocks.piles[pile].n)
			if add > 0:
				m.stocks.deposit_at(pile, "pescado_fresco", add)
				extra += add
			winter_n = int(m.stocks.piles[pile].n)
			winter_rot0 = int(m.stocks.spoiled.get("pescado_fresco", 0))
			winter_h = clock.hour
			clock.set_speed(5.0)
			_next()
		3:
			if clock.hour < winter_h + 1.0: return false
			if winter_rate < 0.0: winter_rate = m.stocks.rot_rate(pile, m.people_sim.air_c, m.weather.state.wetness)
			if clock.hour < winter_h + 6.0: return false
			clock.set_speed(0.0)
			var rotten := int(m.stocks.spoiled.get("pescado_fresco", 0)) - winter_rot0
			print("INVIERNO: aire %.1f °C · se pudren %.2f por día · en 6 horas se pudrieron %d" % [m.people_sim.air_c, winter_rate, rotten])
			_check("en invierno casi no se pudre", winter_rate < 1.5 and rotten <= 1, "%.2f por día a %.1f °C, %d en 6 h" % [winter_rate, m.people_sim.air_c, rotten])
			var wf = m.camp_view._piles[pile].get("flies")
			_check("y no hay moscas", wf == null or not wf.emitting)
			_focus_on(m.stocks.piles[pile].centro, 6.0)
			fase = 4
			t0 = Reloj.ms()
		4:
			if _wait(900): return false
			_shot("pudre_04_invierno.png")
			var made := int(m.stocks.produced_food()) - made0
			_check("y la cuenta sigue cerrando", _food() == start_food + made + extra, "%d contra %d + %d + %d" % [_food(), start_food, made, extra])
			print("PUDRE: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
			quit()
	return false

## Dónde van las fotos: /tmp en la Mac; en Windows, la carpeta TEMP (que en Git Bash también es /tmp).
static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
