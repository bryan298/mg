extends SceneTree
## Cuánto rinde una nasa con el tiempo del juego (10-dic, docs/FUENTES_COMIDA.md: "cuándo está lista una fuente",
## punto 2). Una nasa en un lago, hora por hora con la lluvia de verdad (WeatherState.targets) y las estaciones, con un
## pescador IDEAL: la revisa en cuanto toca (Traps.task) y la repara en cuanto se rompe, con lino siempre a mano. Es el
## techo: el de verdad tarda en llegar (camina, pesca, come) y a veces se le pudren. Sin escena, en segundos.
## (Sin tipos del juego: los scripts por su ruta, docs/ARQUITECTURA.md regla 8.)
## Uso: Godot --headless --path . --audio-driver Dummy -s tools/sondas/medir_nasas.gd -- [dias=84] [semillas=77,314,1234,4242]
const SEASONS := ["primavera", "verano", "otoño", "invierno"]

func _initialize() -> void:
	var traps = load("res://src/work/traps.gd")
	var weather = load("res://src/world/weather_state.gd")
	var clock = load("res://src/core/clock.gd")
	var balance = load("res://src/people/people_balance.gd")
	var days := 84
	var seeds := [77, 314, 1234, 4242]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dias="): days = int(a.get_slice("=", 1))
		if a.begins_with("semillas="): seeds = Array(a.get_slice("=", 1).split(",")).map(func(x): return int(x))
	var per_day: int = int(clock.DAYS_PER_SEASON)
	var tot := {}
	for sname in SEASONS: tot[sname] = {"anguilas": 0, "revisiones": 0, "podridas": 0, "lino": 0}
	for seed in seeds:
		var s := {}
		for day in range(1, days + 1):
			var season: int = int(((day - 1) / per_day) % 4)
			var row: Dictionary = tot[SEASONS[season]]
			for h in 24:
				var now := float(day) * 24.0 + float(h) + 1.0
				var t: Dictionary = weather.targets(seed, day, float(h) + 0.5)
				row.podridas += traps.tick(s, 1.0, season, float(t.rain), now)
				match traps.task(s, now, 99, 99):
					"revisar":
						row.anguilas += traps.collect(s, 99)
						row.revisiones += 1
					"reparar":
						traps.repair(s)
						row.lino += traps.REPAIR_LINO
	var years := float(seeds.size()) * float(days) / float(per_day * 4)
	var sacia: float = float(balance.FOODS.anguila.sacia)
	print("NASAS: %d semillas × %d días (%.1f años), una nasa en un lago, pescador ideal" % [seeds.size(), days, years])
	print("estación   | anguilas/año | revisiones/año | por revisión | podridas/año | lino/año")
	var year := {"anguilas": 0.0, "revisiones": 0.0, "lino": 0.0, "podridas": 0.0}
	for sname in SEASONS:
		var r: Dictionary = tot[sname]
		for k in year: year[k] += float(r[k]) / years
		print("%-10s | %12.1f | %14.1f | %12.2f | %12.1f | %8.1f" % [sname, r.anguilas / years, r.revisiones / years, float(r.anguilas) / maxf(r.revisiones, 1), r.podridas / years, r.lino / years])
	print("NASAS: %.1f anguilas por nasa y año (%.1f por revisión, %.1f por lino) = %.0f días-persona de comida (77,8 de saciedad por día)" % [year.anguilas, year.anguilas / maxf(year.revisiones, 1.0), year.anguilas / maxf(year.lino, 1.0), year.anguilas * sacia / 77.8])
	quit()
