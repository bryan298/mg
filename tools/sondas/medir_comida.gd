extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## Cuánto comen y toman (docs/ALDEANOS.md 5.37, el revisor: "se come lo mismo" había que medirlo). El campamento
## del arranque, tres días de verano: por día, raciones comidas, tragos, viajes a comer, y lo más bajo del hambre
## y la sed de cualquiera. Para comparar el código de antes y el de ahora (una ración por vez contra hasta
## llenarse). No es una emulación de años: tres días con la gente del naufragio.
## (Sin tipos del juego ni autoloads directos: docs/ARQUITECTURA.md, regla 8.)
## Uso: Godot --path . --audio-driver Dummy --fixed-fps 30 -s tools/sondas/medir_comida.gd -- semilla=1234 paso=fijo [dias=3]
var fase := 0
var m = null
var clock = null
var days := 3
var day0 := 0
var last_day := -1
var eaten0 := 0
var meals0 := 0
var drinks0 := 0
var trips := 0
var low_food := 100.0
var low_water := 100.0
var _eating := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dias="): days = int(a.get_slice("=", 1))
	change_scene_to_file("res://src/main/main.tscn")

func _process(_d: float) -> bool:
	if Reloj.ms() > 1200000: print("TIMEOUT"); quit(1); return false
	match fase:
		0:
			m = current_scene
			if m == null or not "people_sim" in m or m.people_sim == null or not m.people_sim.running: return false
			clock = root.get_node("/root/Clock")
			clock.day = 8
			clock.hour = 6.0
			m.weather.force_now("despejado")
			clock.running = true
			clock.set_speed(10.0)
			day0 = clock.day
			last_day = clock.day
			eaten0 = int(m.stocks.eaten_total())
			meals0 = int(m.people_sim.stats.meals)
			drinks0 = int(m.people_sim.stats.drinks)
			fase = 1
		1:
			for p in m.people.all():
				var k := String(p.current_step().get("k", ""))
				var eating := k == "comer"
				if eating and not bool(_eating.get(p.id, false)): trips += 1   # una sentada
				_eating[p.id] = eating
				low_food = minf(low_food, float(p.needs.get("saciedad", 100.0)))
				low_water = minf(low_water, float(p.needs.get("hidratacion", 100.0)))
			if clock.day != last_day:
				last_day = clock.day
				var n: int = m.people.count()
				print("DIA %d · gente %d · raciones comidas %d · sentadas %d · tragos %d · por persona: %.2f raciones, %.2f sentadas, %.2f tragos · lo más bajo: comida %d, agua %d" % [clock.day - 1, n, int(m.stocks.eaten_total()) - eaten0, trips, int(m.people_sim.stats.drinks) - drinks0, float(int(m.stocks.eaten_total()) - eaten0) / n, float(trips) / n, float(int(m.people_sim.stats.drinks) - drinks0) / n, int(low_food), int(low_water)])
				eaten0 = int(m.stocks.eaten_total())
				drinks0 = int(m.people_sim.stats.drinks)
				trips = 0
				low_food = 100.0
				low_water = 100.0
			if clock.day >= day0 + days:
				print("MUERTES %d" % int(m.people_sim.stats.get("deaths", 0)))
				quit()
	return false
