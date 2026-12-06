extends GutTest
## Guardar y cargar: el formato (SaveGame), los archivos (SaveStore) y las secciones de cada
## sistema, con la prueba de ida y vuelta que el juego viejo no tenía.

const DIR := "user://salmar/pruebas_unitarias"

func after_each() -> void:
	if not DirAccess.dir_exists_absolute(DIR): return
	for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR.path_join(f))

func _world() -> Dictionary:
	return {"semilla": 1234, "generador": IslandGenerator.VERSION, "huella_isla": "abc", "huella_vegetacion": "def"}

func _sample(day: int = 23, hour: float = 15.25) -> Dictionary:
	return SaveGame.build({"reloj": {"dia": day, "hora": hour, "velocidad": 2.0}, "x": {"lista": [1, 2, 3]}}, _world(), day, hour, 321.0)

# ── El formato ───────────────────────────────────────────────────────────────

func test_ida_y_vuelta_del_formato() -> void:
	var data := _sample()
	var back := SaveGame.parse(SaveGame.to_text(data))
	assert_true(back.ok, back.error)
	assert_eq(back.data.secciones.reloj.dia, 23.0, "JSON devuelve números como float")
	assert_eq(SaveGame.whole(back.data.secciones.reloj, "dia"), 23)
	assert_eq(SaveGame.seed_of(back.data), 1234)
	assert_eq(back.data.version, SaveGame.VERSION)
	assert_eq(SaveGame.summary(back.data), "Día 23 · Invierno (año 1) · 15:15 · semilla 1234")

func test_lo_que_no_es_una_partida_no_se_carga() -> void:
	assert_false(SaveGame.parse("").ok, "vacío")
	assert_false(SaveGame.parse('{"formato": "salmar-part').ok, "cortado a la mitad")
	assert_false(SaveGame.parse("[1, 2]").ok, "otro JSON")
	assert_false(SaveGame.parse('{"formato": "otro-juego", "version": 1, "secciones": {}}').ok, "de otro juego")
	var d := _sample()
	d.mundo.semilla = 0
	assert_false(SaveGame.parse(SaveGame.to_text(d)).ok, "sin semilla no se puede rearmar la isla")

func test_una_partida_mas_nueva_no_se_carga() -> void:
	var d := _sample()
	d.version = SaveGame.VERSION + 1
	var r := SaveGame.parse(SaveGame.to_text(d))
	assert_false(r.ok)
	assert_string_contains(r.error, "más nueva")

func test_las_migraciones_van_de_a_una_version() -> void:
	# Un formato 3 imaginario: el 1 se llamaba "segundos", el 2 los pasó a "minutos"
	var migs := {1: _mig_1_a_2, 2: _mig_2_a_3}
	var r := SaveGame.parse(SaveGame.to_text(_sample()), migs, 3)
	assert_true(r.ok, r.error)
	assert_eq(r.data.version, 3)
	assert_eq(r.data.secciones.x.paso, "1→2 2→3", "en orden")
	assert_false(SaveGame.parse(SaveGame.to_text(_sample()), {}, 3).ok, "sin la migración, no carga")

func _mig_1_a_2(d: Dictionary) -> Dictionary:
	d.secciones.x["paso"] = "1→2"
	return d

func _mig_2_a_3(d: Dictionary) -> Dictionary:
	d.secciones.x["paso"] += " 2→3"
	return d

func test_cada_lectura_tiene_su_valor_por_defecto() -> void:
	var d := {"n": "hola", "i": 3.0, "s": 5, "b": 1, "v": [1, "x"], "big": "-6917529027641081856"}
	assert_eq(SaveGame.num(d, "n", 7.0), 7.0, "texto donde va un número")
	assert_eq(SaveGame.num(d, "falta", 2.5), 2.5)
	assert_eq(SaveGame.whole(d, "i"), 3)
	assert_eq(SaveGame.whole(d, "big"), -6917529027641081856, "entero de 64 bits guardado como texto")
	assert_eq(SaveGame.text(d, "s", "def"), "def")
	assert_eq(SaveGame.flag(d, "b", false), false, "1 no es un booleano")
	assert_eq(SaveGame.vec2(d, "v", Vector2.ONE), Vector2.ONE, "par roto")
	assert_eq(SaveGame.num(null, "x", 4.0), 4.0, "sección que no es diccionario")

func test_avisa_si_el_mundo_salio_distinto() -> void:
	var now := _world()
	assert_eq(SaveGame.check_world(_world(), now).size(), 0, "mismo mundo, sin avisos")
	var otra := _world()
	otra.huella_isla = "zzz"
	assert_eq(SaveGame.check_world(otra, now).size(), 1)
	var vieja := _world()
	vieja.generador = 0
	assert_string_contains(SaveGame.check_world(vieja, now)[0], "otra versión del generador")

func test_huella_de_la_isla() -> void:
	var t := IslandGenerator.generate(77, 64, 16.0)
	var a := SaveGame.terrain_fingerprint(t)
	assert_eq(a, SaveGame.terrain_fingerprint(IslandGenerator.generate(77, 64, 16.0)), "misma semilla, misma huella")
	t.heights[t.idx(32, 32)] += 0.0001
	assert_eq(SaveGame.terrain_fingerprint(t), a, "un decimal de otra máquina no la cambia")
	t.heights[t.idx(32, 32)] += 3.0
	assert_ne(SaveGame.terrain_fingerprint(t), a, "otra isla, otra huella")

# ── Los archivos ─────────────────────────────────────────────────────────────

func test_escribe_y_lee() -> void:
	assert_eq(SaveStore.write("uno", SaveGame.to_text(_sample()), DIR), OK)
	var r := SaveStore.read("uno", DIR)
	assert_true(r.ok, r.error)
	assert_false(r.from_backup)
	assert_false(FileAccess.file_exists(SaveStore.path_of("uno", DIR) + ".tmp"), "no deja el temporal")

func test_la_partida_anterior_queda_de_respaldo_y_salva_una_danada() -> void:
	SaveStore.write("uno", SaveGame.to_text(_sample(5)), DIR)
	SaveStore.write("uno", SaveGame.to_text(_sample(9)), DIR)
	assert_true(FileAccess.file_exists(SaveStore.path_of("uno", DIR) + ".bak"))
	assert_eq(SaveGame.whole(SaveStore.read("uno", DIR).data.resumen, "dia"), 9, "la nueva")
	# Se corta la luz a la mitad de una escritura que no fue atómica: la principal queda rota
	var f := FileAccess.open(SaveStore.path_of("uno", DIR), FileAccess.WRITE)
	f.store_string('{"formato": "salmar-par')
	f.close()
	var r := SaveStore.read("uno", DIR)
	assert_true(r.ok, "carga el respaldo")
	assert_true(r.from_backup)
	assert_eq(SaveGame.whole(r.data.resumen, "dia"), 5, "la anterior")
	assert_string_contains(r.error, "dañada", "y dice qué tenía la principal")

func test_sin_partida_ni_respaldo() -> void:
	var r := SaveStore.read("nada", DIR)
	assert_false(r.ok)
	assert_string_contains(r.error, "no hay partida")

func test_nombres_de_ranura_seguros() -> void:
	for bad in ["", "../afuera", "con espacio", "MAYUS", "a/b", "x".repeat(33)]:
		assert_false(SaveStore.valid_slot(bad), "no vale: '%s'" % bad)
		assert_ne(SaveStore.write(bad, "{}", DIR), OK)
	for ok in ["rapido", "auto", "ranura_2"]:
		assert_true(SaveStore.valid_slot(ok))

func test_la_lista_de_partidas() -> void:
	SaveStore.write("vieja", SaveGame.to_text(_sample(3)), DIR)
	SaveStore.write("rota", "no es json", DIR)
	var l := SaveStore.list(DIR)
	assert_eq(l.size(), 2, "los .bak y .tmp no cuentan")
	var by := {}
	for e in l: by[e.slot] = e
	assert_true(by.vieja.ok)
	assert_string_contains(by.vieja.resumen, "Día 3")
	assert_false(by.rota.ok, "la dañada figura, con su error")
	SaveStore.remove("vieja", DIR)
	assert_false(SaveStore.exists("vieja", DIR))

func test_las_sondas_y_las_pruebas_guardan_aparte() -> void:
	# Sin etiqueta (la del entorno se pasa a mano: las pruebas en paralelo corren cada grupo con su SALMAR_SONDAS)
	assert_eq(SaveStore.dir_for(PackedStringArray(["--path", ".", "-s", "tools/sondas/x.gd"]), ""), SaveStore.PROBE_DIR)
	assert_eq(SaveStore.dir_for(PackedStringArray(["--script", "y.gd"]), ""), SaveStore.PROBE_DIR)
	assert_eq(SaveStore.dir_for(PackedStringArray(["--path", "."])), SaveStore.GAME_DIR, "el juego, en la suya")
	assert_true(SaveStore.base_dir().begins_with(SaveStore.PROBE_DIR), "estas pruebas corren con -s")
	assert_eq(SaveStore.dir_for(PackedStringArray(["-s", "x.gd"]), "cosecha"), SaveStore.PROBE_DIR + "_cosecha", "otra sesión, su carpeta (SALMAR_SONDAS)")
	assert_eq(SaveStore.dir_for(PackedStringArray(["-s", "x.gd"]), "../afuera"), SaveStore.PROBE_DIR, "un nombre raro no saca la carpeta de su lugar")
	assert_eq(SaveStore.dir_for(PackedStringArray(["--path", "."]), "cosecha"), SaveStore.GAME_DIR, "el juego no cambia de carpeta")
	assert_ne(SaveStore.GAME_DIR, "user://saves", "ni las partidas del juego viejo")

# ── Las secciones de cada sistema ────────────────────────────────────────────

func test_el_clima_vuelve_igual_y_no_se_recalcula_al_arrancar() -> void:
	var a := WeatherState.new(1234)
	a.force("nevada")
	a.step(23, 10.0, 0.0)
	for i in 400: a.step(23, 10.0 + i * 0.01, 0.1)   # cuatro horas nevando: se junta nieve
	assert_gt(a.snow, 0.05, "hay nieve en el suelo")
	var saved: Dictionary = SaveGame.parse(SaveGame.to_text(SaveGame.build({"clima": a.save_state()}, _world(), 23, 14.0, 0.0))).data.secciones.clima
	var b := WeatherState.new(999)   # otra semilla: todo tiene que salir de lo guardado
	b.load_state(saved)
	for k in ["forced", "rain", "wetness", "snow", "snowfall", "mist", "frost", "gale", "drought"]:
		assert_almost_eq(float(b.get(k)) if k != "forced" else 0.0, float(a.get(k)) if k != "forced" else 0.0, 0.0001, k)
	assert_eq(b.forced, "nevada")
	# El error del juego viejo: lo cargado, pisado por el primer paso del arranque. Acá el
	# siguiente cuadro sigue desde lo guardado (no lo recalcula como un salto del reloj).
	var snow := b.snow
	b.step(23, 13.99 + 0.0001, 0.016)
	assert_almost_eq(b.snow, snow, 0.01, "la nieve cargada no se recalcula")
	# Y los rayos siguen el mismo azar
	assert_eq(b._rng.randi(), a._rng.randi(), "mismo azar después de cargar")

func test_el_reloj_vuelve_igual() -> void:
	var c := GameClock.new()
	c.day = 30
	c.hour = 21.5
	c.speed = 3.0
	var saved: Dictionary = SaveGame.parse(SaveGame.to_text(SaveGame.build({"reloj": c.save_state()}, _world(), 30, 21.5, 0.0))).data.secciones.reloj
	var d := GameClock.new()
	d.load_state(saved)
	assert_eq(d.day, 30)
	assert_almost_eq(d.hour, 21.5, 0.0001)
	assert_eq(d.speed, 3.0)
	d.load_state({"dia": -4, "hora": 99.0, "velocidad": 7.0})
	assert_eq(d.day, 1, "valores imposibles se corrigen")
	assert_lt(d.hour, 24.0)
	assert_eq(d.speed, 1.0, "una velocidad que no existe vuelve a ×1")
	Engine.time_scale = 1.0
	c.free()
	d.free()

func test_autoguardado_solo_con_el_mundo_listo_y_el_reloj_andando() -> void:
	assert_true(SaveFlow.should_autosave(true, true, true, 1.0))
	assert_false(SaveFlow.should_autosave(true, false, true, 1.0), "mundo a medio armar (el error del juego viejo)")
	assert_false(SaveFlow.should_autosave(true, true, false, 1.0), "reloj parado (menú, cinemática)")
	assert_false(SaveFlow.should_autosave(true, true, true, 0.0), "en pausa")
	assert_false(SaveFlow.should_autosave(false, true, true, 1.0), "apagado")
