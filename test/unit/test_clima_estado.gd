extends GutTest
## El estado del clima (WeatherState): cómo sigue a los frentes, cómo llega de a poco, cómo
## se fuerza, qué avisa y qué le dice al juego.

const SEED := 77

## El primer día con un frente de lluvia que empieza y termina en el mismo día, de día.
func _rain_day() -> Array:
	for d in range(2, 200):
		if GameClock.season_of(d) == 3: continue
		var f := WeatherPlanner.front(SEED, d)
		if f.is_empty() or f.kind == "vendaval": continue
		if float(f.start) > 6.0 and float(f.start) + float(f.length) < 22.0: return [d, f]
	return []

## Avanza `seconds` segundos reales de a 0,1 s con el reloj quieto en `day` / `hour`.
func _run(w: WeatherState, day: int, hour: float, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		w.step(day, hour, 0.1)
		t += 0.1

func test_la_lluvia_llega_de_a_poco_y_lo_mojado_la_sigue_mas_lento() -> void:
	var r := _rain_day()
	var day: int = r[0]
	var f: Dictionary = r[1]
	var w := WeatherState.new(SEED)
	var mitad: float = float(f.start) + float(f.length) * 0.5
	w.step(day, mitad, 0.0)
	assert_gt(w.rain_target, 0.4, "en el medio del frente toca llover")
	assert_eq(w.rain, 0.0, "pero no de golpe")
	_run(w, day, mitad, 5.0)
	assert_between(w.rain, 0.1, 0.5, "a los 5 s, llegando")
	assert_lt(w.wetness, w.rain, "lo mojado viene detrás")
	_run(w, day, mitad, 40.0)
	assert_almost_eq(w.rain, w.rain_target, 0.01, "y al rato, la lluvia entera")

func test_forzar_y_volver_al_automatico() -> void:
	var w := WeatherState.new(SEED)
	w.step(10, 13.0, 0.0)
	w.force("tormenta")
	w.settle()
	assert_eq(w.rain, 1.0, "la tormenta forzada, ya")
	assert_true(w.electric, "con rayos")
	assert_eq(w.condition(), "tormenta")
	w.force("")
	_run(w, 10, 13.0, 30.0)
	var auto := WeatherState.targets(SEED, 10, 13.0)
	assert_almost_eq(w.rain, float(auto.rain), 0.01, "otra vez el clima del día")

func test_cada_clima_forzado_tiene_lo_suyo() -> void:
	var w := WeatherState.new(SEED)
	w.step(10, 13.0, 0.0)
	var esperado := {"despejado": "despejado", "lluvia": "lluvia", "tormenta": "tormenta",
		"nevada": "nevada", "vendaval": "vendaval", "niebla": "niebla", "helada": "helada"}
	for k in esperado:
		w.force(k)
		w.settle()
		assert_eq(w.condition(), esperado[k], "forzar " + k)
	w.force("vendaval")
	w.settle()
	assert_gt(float(w.wind.strength), 0.3, "el vendaval sopla fuerte")
	assert_eq(w.precipitation(), 0.0, "y no moja")

func test_avisa_cuando_cambia_el_clima() -> void:
	var w := WeatherState.new(SEED)
	var vistos: Array = []
	w.condition_changed.connect(func(k): vistos.append(k))
	w.force("despejado")
	w.step(10, 13.0, 0.0)
	w.force("lluvia")
	w.settle()
	w.force("despejado")
	w.settle()
	assert_eq(vistos.size(), 3, "el de arranque y los dos cambios")
	assert_eq(vistos[1], "lluvia")
	assert_eq(vistos[2], "despejado")
	w.step(10, 13.0, 0.1)
	assert_eq(vistos.size(), 3, "sin cambios, sin aviso")

func test_rayos_solo_con_tormenta_electrica() -> void:
	var w := WeatherState.new(SEED)
	var rayos := [0]
	w.lightning.connect(func(): rayos[0] += 1)
	w.step(10, 13.0, 0.0)
	w.force("lluvia")
	w.settle()
	_run(w, 10, 13.0, 60.0)
	assert_eq(rayos[0], 0, "la lluvia sola no trae rayos")
	w.force("tormenta")
	w.settle()
	_run(w, 10, 13.0, 60.0)
	assert_gt(rayos[0], 1, "la tormenta eléctrica sí, cada tanto")
	assert_lt(rayos[0], 10)

func test_si_el_reloj_salta_la_nieve_se_recalcula() -> void:
	var w := WeatherState.new(SEED)
	w.step(10, 12.0, 0.0)
	assert_eq(w.snow, 0.0)
	w.step(27, 12.0, 0.016)   # cargar una partida en lo hondo del invierno
	assert_almost_eq(w.snow, WeatherPlanner.snow_at(SEED, 27, 12.0), 0.001, "la nieve de ese día, no cero")

func test_la_nieve_se_junta_con_las_horas_de_juego() -> void:
	var w := WeatherState.new(SEED)
	w.force("nevada")
	w.step(24, 10.0, 0.0)
	w.settle()
	var antes := w.snow
	var h := 10.0
	for i in 100:   # dos horas de juego en pasos chicos
		h += 0.02
		w.step(24, h, 0.1)
	assert_gt(w.snow, antes + 0.3, "dos horas de nevada fuerte cubren buena parte")

func test_el_viento_sopla_en_rafagas() -> void:
	var minimo := 1.0
	var maximo := 0.0
	for i in 600:
		var s: float = WeatherState.wind_at(i * 1.7).strength
		minimo = minf(minimo, s)
		maximo = maxf(maximo, s)
	assert_gt(maximo - minimo, 0.12, "hay ráfagas y calmas")

func test_textos_del_panel() -> void:
	assert_eq(DebugPanel.hour_text(13.75), "13:45")
	assert_eq(DebugPanel.hour_text(0.0), "00:00")
	assert_true(DebugPanel.day_text(22).contains("Invierno, día 1"))
	var w := WeatherState.new(SEED)
	w.step(10, 13.0, 0.0)
	assert_true(DebugPanel.state_text(w, 10, 13.0).begins_with("Ahora: "))
	w.force("sequia")
	w.settle()
	assert_eq(w.condition(), "sequia")

## El ícono de cada aviso (paso 8.2, panel 3 de docs/referencias/fase8/clima_8.2.jpg): por el tema del
## texto; si no se sabe, la advertencia o la campanita según el tipo.
func test_el_icono_de_los_avisos() -> void:
	assert_string_contains(Notices.icon_for("Se terminó la leña en la choza: adentro hace frío.", "warning"), "firewood", "la leña antes que la choza")
	assert_string_contains(Notices.icon_for("Se mudan a la choza: Ilda, Teodric.", "info"), "houses")
	assert_string_contains(Notices.icon_for("Nuevo puesto en la cabaña del leñador: Sancho.", "info"), "axe")
	assert_string_contains(Notices.icon_for("Obra puesta: choza. Los peones le van a llevar 6 troncos.", "info"), "hammer")
	assert_string_contains(Notices.icon_for("Se pudrieron 5 pescados frescos.", "warning"), "rot")
	assert_string_contains(Notices.icon_for("Partida guardada.", "success"), "bell")
	assert_string_contains(Notices.icon_for("No se pudo guardar la partida: disco lleno.", "danger"), "warning")
	assert_string_contains(Notices.icon_for("Teodric murió (de hambre).", "danger"), "warning")
	# Lo que encontró el revisor: las mudanzas cerca del puesto son mudanzas; lo terminado, casa u obra; "comer"
	assert_string_contains(Notices.icon_for("Se mudan a la choza: Ana y Juan, cerca de su puesto en la salina.", "info"), "houses")
	assert_string_contains(Notices.icon_for("Se muda a la choza: Ana, cerca de su puesto en la cabaña del leñador.", "info"), "houses")
	assert_string_contains(Notices.icon_for("Se terminó la choza de la recolectora.", "info"), "hammer")
	assert_string_contains(Notices.icon_for("Se terminó la cabaña del leñador.", "info"), "hammer")
	assert_string_contains(Notices.icon_for("Se terminó la choza.", "info"), "houses")
	assert_string_contains(Notices.icon_for("Se acabó lo que se salvó del naufragio: ya no queda nada para comer.", "warning"), "food")
	for k in ["firewood", "houses", "axe", "hammer", "rot", "bell", "warning", "food", "salt_sack", "fish", "basket"]:
		var path: String = (Notices.HUD_ICON if k == "houses" else Notices.RES_ICON) % k
		assert_true(ResourceLoader.exists(path), "existe el ícono %s" % path)
	assert_eq(TopBar.day_text(4), "Día 4 de primavera")

## Con una carta abierta abajo, los avisos llegan hasta su borde (8.2: le tapaban el título y la cruz).
func test_los_avisos_no_tapan_la_carta() -> void:
	assert_eq(Notices.fit([40, 40, 40], 92.0, 1000.0), 3, "sin carta, todos")
	assert_eq(Notices.fit([40, 40, 40], 92.0, 92.0 + 40 + Notices.SEP + 40), 2, "el que no entra queda escondido")
	assert_eq(Notices.fit([40, 60, 20], 92.0, 92.0 + 40 + Notices.SEP + 50), 1, "uno alto no deja pasar a los viejos de abajo")
	assert_eq(Notices.fit([40], 92.0, 100.0), 0, "ni el primero, si la carta llega arriba")
	assert_eq(Notices.fit([], 92.0, 100.0), 0)

## Los avisos que esperan escondidos no gastan su tiempo, y uno repetido sube arriba (el revisor, 8.2).
func test_los_avisos_que_esperan() -> void:
	var nt := Notices.new()
	add_child_autofree(nt)
	nt.add("Se terminó la choza.")
	nt.add("Se terminó la leña en la choza: adentro hace frío.", "warning")
	nt.add("Nadie trabaja en la cabaña del leñador: faltan peones.", "warning")
	var old: Dictionary = nt.shown[2]
	(old.node as Control).visible = false   # como si una carta abierta no lo dejara entrar
	nt.tick(5.0)
	assert_eq(float(old.t), 0.0, "escondido, no gasta su tiempo")
	assert_eq(float(nt.shown[0].t), 5.0, "a la vista, sí")
	assert_true((old.node as Control).visible, "sin carta abierta vuelve a verse")
	nt.add("Se terminó la choza.")
	assert_eq(String(nt.shown[0].text), "Se terminó la choza.", "repetido, sube arriba")
	assert_eq(float(nt.shown[0].t), 0.0, "y con su tiempo renovado")
	assert_eq(nt.shown.size(), 3, "no se repite")
	assert_eq(nt._box.get_child(0), nt.shown[0].node, "la pila de la pantalla va en el mismo orden")
