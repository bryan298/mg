extends SceneTree
## Cuánto rinde el secadero con el clima del juego (10-dic, docs/FUENTES_COMIDA.md: "cuándo está lista una fuente", punto
## 2). El secadero no crea comida: convierte pescado fresco en seco y pierde una parte. Lo que hay que saber es cuántas
## tandas salen por estación y cuántas se pierden con el tiempo de verdad (WeatherState.targets + Climate.air, hora por
## hora, las mismas cuentas que el juego), con un secador IDEAL: cuelga la tanda en cuanto los palos quedan vacíos y la
## descuelga en cuanto está seca (siempre hay pescado fresco). Es el techo del edificio: el de verdad rinde menos (camina,
## duerme, come, y en invierno se pesca un tercio). Sin escena ni gente: el clima solo, varias semillas, en segundos.
## (Sin tipos del juego: los scripts por su ruta, docs/ARQUITECTURA.md regla 8.)
## Uso: Godot --headless --path . --audio-driver Dummy -s tools/sondas/medir_secadero.gd -- [dias=84] [semillas=77,314,1234,4242]
const SEASONS := ["primavera", "verano", "otoño", "invierno"]

func _initialize() -> void:
	var drying = load("res://src/work/drying.gd")
	var climate = load("res://src/world/climate.gd")
	var weather = load("res://src/world/weather_state.gd")
	var clock = load("res://src/core/clock.gd")
	var days := 84
	var seeds := [77, 314, 1234, 4242]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dias="): days = int(a.get_slice("=", 1))
		if a.begins_with("semillas="): seeds = Array(a.get_slice("=", 1).split(",")).map(func(x): return int(x))
	var per_day: int = int(clock.DAYS_PER_SEASON)
	var tot := {}   # estación → {tandas, secos, frescos, perdidas, perdidos, horas_buenas, horas_malas}
	for sname in SEASONS: tot[sname] = {"tandas": 0, "secos": 0, "frescos": 0, "perdidas": 0, "perdidos": 0, "buenas": 0, "malas": 0, "horas": 0}
	for seed in seeds:
		var rack := {"colgado": 0}
		for day in range(1, days + 1):
			var season: int = int(((day - 1) / per_day) % 4)
			var row: Dictionary = tot[SEASONS[season]]
			for h in 24:
				var hour := float(h) + 0.5
				var t: Dictionary = weather.targets(seed, day, hour)
				var w := {"rain": float(t.rain), "snowfall": float(t.snowfall), "frost": float(t.frost), "gale": float(t.gale), "mist": float(t.mist)}
				var air: float = climate.air(day, hour, w)
				if drying.task(rack, drying.LOAD, 0, air, float(w.rain)) == "colgar":   # el secador ideal: cuelga la tanda entera si el tiempo deja
					rack["colgado"] = drying.LOAD
				row.horas += 1
				if drying.good_weather(air, float(w.rain)): row.buenas += 1
				elif drying.bad_weather(air, float(w.rain)): row.malas += 1
				var lost: int = drying.tick(rack, 1.0, air, float(w.rain), float(w.gale))
				if lost > 0:
					row.perdidas += 1
					row.perdidos += lost
					row.frescos += lost
				if drying.phase(rack) == "seco":   # y la descuelga en cuanto está seca
					row.tandas += 1
					row.secos += drying.yield_of(rack)
					row.frescos += int(rack.colgado)
					drying.clear(rack)
	var n := float(seeds.size()) * float(days) / float(per_day * 4)   # años medidos (todas las semillas)
	print("SECADERO: %d semillas × %d días (%.1f años en total), secador ideal" % [seeds.size(), days, n])
	print("estación   | horas que seca | que arruinan | tandas/año | secos/año | frescos usados/año | tandas perdidas/año | saciedad guardada/año")
	var keep: float = float(load("res://src/people/people_balance.gd").FOODS.pescado_seco.sacia)
	var year_dried := 0.0
	for sname in SEASONS:
		var r: Dictionary = tot[sname]
		year_dried += float(r.secos) / n
		print("%-10s | %13.0f %% | %10.0f %% | %10.2f | %9.1f | %18.1f | %19.2f | %21.0f" % [sname, 100.0 * r.buenas / maxf(r.horas, 1), 100.0 * r.malas / maxf(r.horas, 1),
			float(r.tandas) / n, float(r.secos) / n, float(r.frescos) / n, float(r.perdidas) / n, float(r.secos) / n * keep])
	# Una persona come ~77,8 de saciedad por día (la tabla A.3 de Gemini): cuántos días-persona guarda un secadero por año
	print("SECADERO: %.1f pescados secos por año = %.0f días-persona de comida guardada (77,8 de saciedad por día)" % [year_dried, year_dried * keep / 77.8])
	quit()
