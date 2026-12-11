extends GutTest
## La obra que nadie construye lo dice (el año emulado del 5-dic: la choza del pescador, puesta el día 5,
## seguía al 0 % el día 18 porque los seis adultos tenían puesto; lo más criticado de Farthest Frontier:
## cosas que no se hacen sin que se sepa por qué).

func test_la_regla() -> void:
	assert_eq(Sites.stalled_why(false, 0, 0, 0, false), "nadie la construye: no hay peones libres (todos tienen puesto)")
	assert_eq(Sites.stalled_why(true, 0, 0, 0, false), "", "terminada")
	assert_eq(Sites.stalled_why(false, 1, 0, 0, false), "", "alguien la construye")
	assert_eq(Sites.stalled_why(false, 0, 2, 0, false), "", "viene material")
	assert_eq(Sites.stalled_why(false, 0, 0, 1, false), "", "hay un peón libre")
	assert_eq(Sites.stalled_why(false, 0, 0, 0, true), "", "una casa: la ayudan los del puesto parado")
	assert_eq(Notices.icon_for("La choza del pescador no avanza: nadie la construye: no hay peones libres (todos tienen puesto). Sacá a alguien de un puesto.", "warning").get_file(), "icon_hammer_resource.png")

func test_avisa_una_vez_y_vuelve_a_poder_avisar() -> void:
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(40, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var job := s.place("recolectora", Vector3(20, 5, 20))
	s.get_site(job).estado = "lista"
	var pp := People.new()
	var a := pp.add(Person.new())
	a.born = Person.born_for(30.0, 10.0)
	a.position = Vector3(20, 5, 24)
	a.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	a.job = job
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	var said: Array = []
	var on := func(text, _k): said.append(text)
	Events.notify.connect(on)
	var stale := s.place("deposito", Vector3(40, 5, 20))   # ya trabada al cargar la partida
	sim._check_stalled()   # la primera vuelta (al cargar) solo anota: no repite de golpe los avisos
	assert_true(said.is_empty(), "al cargar no avisa de golpe: %s" % str(said))
	assert_true(bool(s.get_site(stale).get("aviso_peones", false)), "pero la anota")
	var obra := s.place("pescador", Vector3(50, 5, 50))   # una obra nueva, después de cargar
	sim._check_stalled()
	sim._check_stalled()
	assert_eq(said.filter(func(x): return "no avanza" in x).size(), 1, "avisa una vez: %s" % str(said))
	assert_string_contains(String(said[0]), "La choza del pescador no avanza")
	a.job = -1   # quedó un peón libre: se destraba
	sim._check_stalled()
	assert_false(bool(s.get_site(obra).get("aviso_peones", false)), "destrabada, puede volver a avisar")
	Events.notify.disconnect(on)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

## Con peones pero ocupados en otras obras: a los tres días sin avanzar, avisa que le den prioridad (la leñera
## del 5-dic, puesta el día 4, seguía al 0 % a fin de año).
func test_la_obra_que_no_avanza_hace_dias() -> void:
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H - 1.0, 2, false), "", "todavía no")
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H, 0, false), "", "sin peones avisa el otro aviso")
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H, 2, true), "", "con prioridad ya está pedida")
	assert_string_contains(Sites.slow_why(Sites.SLOW_OBRA_H, 2, false), "dale prioridad")
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H, 2, false, "madera"), "le falta madera y no queda en las pilas", "si falta material, la prioridad no la destraba: lo dice")
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H, 0, true, "piedra"), "le falta piedra y no queda en las pilas", "con prioridad o sin peones, igual")
	var keep := [Clock.day, Clock.hour]
	Clock.day = 10
	Clock.hour = 9.0
	var flat := TerrainData.new(40, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 5.0
	var s := Sites.new()
	var obra := s.place("lenera", Vector3(50, 5, 50))
	var pp := People.new()
	var a := pp.add(Person.new())   # un peón libre (que está en otra cosa)
	a.born = Person.born_for(30.0, 10.0)
	a.position = Vector3(20, 5, 24)
	a.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	var sim := PeopleSim.new()
	sim.query = func(x: Vector3, y: Vector3) -> PackedVector3Array: return PackedVector3Array([x, Vector3(y.x, x.y, y.z)])
	sim.sync_paths = true
	sim.setup(pp, flat, RID(), Vector3.ZERO)
	sim.sites = s
	add_child_autofree(sim)
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		piles.append({"tipo": kind, "uso": Vector3(10, 5, 10 + k), "xf": Transform3D(Basis(), Vector3(9, 5, 10 + k))})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	st.deposit("madera", 5)   # hay madera: lo que la frena son los peones con otras obras
	sim.stocks = st
	var said: Array = []
	var on := func(text, _k): said.append(text)
	Events.notify.connect(on)
	sim._check_stalled()
	Clock.day = 13
	Clock.hour = 10.0
	sim._check_stalled()
	sim._check_stalled()
	var slow: Array = said.filter(func(x): return "no avanza hace" in x)
	assert_eq(slow.size(), 1, "avisa una vez: %s" % str(said))
	assert_string_contains(String(slow[0]), "La leñera no avanza hace 3 días: los peones están con otras obras")
	s.get_site(obra).llego = {"madera": 1}   # llegó algo: se destraba
	sim._check_stalled()
	assert_false(bool(s.get_site(obra).get("aviso_lento", false)))
	Events.notify.disconnect(on)
	Clock.day = int(keep[0])
	Clock.hour = float(keep[1])

func test_le_faltan_en_plural() -> void:
	assert_eq(Sites.slow_why(Sites.SLOW_OBRA_H, 2, false, "troncos"), "le faltan troncos y no queda en las pilas", "la partida jugada del 10-dic: decía 'le falta troncos'")
