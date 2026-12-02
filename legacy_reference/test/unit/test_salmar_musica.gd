extends GutTest
## Cuándo suena qué (MusicDirector): lógica pura, sin audio.

func _dir() -> MusicDirector:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return MusicDirector.new(r)

func _correr(d: MusicDirector, segundos: float, season: int, threat: bool, paso: float = 0.5) -> Array[Dictionary]:
	var todo: Array[Dictionary] = []
	var t := 0.0
	while t < segundos:
		todo.append_array(d.tick(paso, season, threat, false))
		t += paso
	return todo

func test_arranca_con_la_pieza_de_la_estacion_tras_un_silencio_corto() -> void:
	var d := _dir()
	assert_eq(d.tick(1.0, 2, false, false).size(), 0, "primero, unos segundos de solo ambiente")
	var cmds := _correr(d, MusicDirector.FIRST_SILENCE, 2, false)
	assert_eq(cmds.size(), 1)
	assert_eq(cmds[0].track, "otono", "en otoño, la de otoño")
	assert_false(cmds[0].loop)

func test_despues_de_cada_pieza_hay_un_silencio_largo() -> void:
	var d := _dir()
	_correr(d, 10.0, 0, false)
	assert_eq(d.state, MusicDirector.State.CALM)
	d.tick(0.5, 0, false, true)             # terminó la pieza
	assert_eq(d.state, MusicDirector.State.SILENCE)
	assert_between(d.silence_left, MusicDirector.SILENCE_MIN, MusicDirector.SILENCE_MAX)
	assert_eq(_correr(d, MusicDirector.SILENCE_MIN - 1.0, 0, false).size(), 0, "nada suena durante el silencio")

func test_rota_las_dos_de_la_estacion_el_tema_y_la_vecina() -> void:
	var d := _dir()
	var pistas: Array[String] = []
	for i in 6:
		pistas.append(d.next_calm_track(1))     # verano
		d.current = pistas[-1]
	assert_eq(pistas, ["verano", "tema", "verano_b", "primavera", "verano", "tema"] as Array[String])
	for i in range(1, pistas.size()):
		assert_ne(pistas[i], pistas[i - 1], "no suena dos veces seguidas la misma")

func test_si_cambia_la_estacion_no_repite_la_que_sono() -> void:
	var d := _dir()
	d.current = "tema"
	d.calm_count = 1                             # le tocaría el tema
	assert_ne(d.next_calm_track(3), "tema")

func test_la_amenaza_corta_la_calma_y_entra_el_bucle() -> void:
	var d := _dir()
	_correr(d, 10.0, 1, false)
	var cmds := d.tick(0.5, 1, true, false)
	assert_eq(cmds.size(), 1)
	assert_eq(cmds[0].track, "velas_negras")
	assert_true(cmds[0].loop)
	assert_eq(_correr(d, 30.0, 1, true).size(), 0, "mientras dura la amenaza, no se reinicia")

func test_la_tension_se_va_despacio_y_no_por_un_parpadeo() -> void:
	var d := _dir()
	d.tick(0.5, 0, true, false)
	# La amenaza se va un momento y vuelve: la música no se corta
	assert_eq(_correr(d, MusicDirector.THREAT_RELEASE - 2.0, 0, false).size(), 0)
	assert_eq(d.tick(0.5, 0, true, false).size(), 0)
	# Ahora sí se va del todo
	var cmds := _correr(d, MusicDirector.THREAT_RELEASE + 1.0, 0, false)
	assert_eq(cmds.size(), 1)
	assert_eq(cmds[0].cmd, "stop")
	assert_eq(d.state, MusicDirector.State.SILENCE)
	assert_almost_eq(d.silence_left, MusicDirector.AFTER_TENSION_SILENCE, 1.0)
