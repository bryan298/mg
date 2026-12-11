extends GutTest
## El libro de cuentas de la aldea (8-dic, pedido del usuario; docs/ALDEANOS.md 5.56): quién nació, llegó, murió y se fue,
## lo que se hizo y se gastó por día, la suma por estación y que se guarde.

func _person(id: int, born: float, parents: Array = []) -> Person:
	var p := Person.new()
	p.id = id
	p.born = born
	p.parents = parents
	return p

func _stocks() -> Stocks:
	var st := Stocks.new()
	st.setup([])
	return st

func test_lo_que_subio() -> void:
	assert_eq(Ledger.delta({"madera": 10, "piedra": 3}, {"madera": 4, "piedra": 3}), {"madera": 6}, "solo lo que subió")
	assert_eq(Ledger.delta({"pan": 2}, {}), {"pan": 2}, "lo nuevo cuenta entero")
	assert_eq(Ledger.delta({"leña": 4.5}, {"leña": 2.0}), {"leña": 2.5}, "lo quemado, con decimales")

func test_quien_entro_y_quien_salio() -> void:
	var before := {1: true, 2: true, 3: true}
	var now := [{"id": 1}, {"id": 4, "padres": [1, 2], "edad": 0.1}, {"id": 5, "padres": [], "edad": 30.0}, {"id": 6, "padres": [7, 8], "edad": 9.0}]
	var ch := Ledger.people_change(before, now, {2: "frío"})
	assert_eq(ch.nac, 1, "el bebé de 1 y 2")
	assert_eq(ch.lleg, 2, "el adulto que llegó y el chico que llegó con su familia")
	assert_eq(ch.muertes, {"frío": 1}, "el 2 murió de frío")
	assert_eq(ch.fueron, 1, "el 3 no está entre los muertos: se fue")

func test_las_estaciones() -> void:
	assert_eq(Ledger.season_index(1), 0)
	assert_eq(Ledger.season_index(7), 0)
	assert_eq(Ledger.season_index(8), 1)
	assert_eq(Ledger.season_index(29), 4, "la primavera del año 2")
	assert_eq(Ledger.season_name(5), "Verano del año 2")
	var recs := [{"d": 6, "gente": 8, "nac": 0, "lleg": 0, "fueron": 0, "muertes": {}, "hecho": {"madera": 3}, "usado": {}, "comido": {"pan": 4}, "podrido": {}, "quemado": {}, "hay": {"pan": 10}},
		{"d": 7, "gente": 9, "nac": 1, "lleg": 0, "fueron": 0, "muertes": {"vejez": 1}, "hecho": {"madera": 2}, "usado": {"madera": 1}, "comido": {"pan": 5}, "podrido": {"pan": 1}, "quemado": {"leña": 1.5}, "hay": {"pan": 6, "madera": 4}},
		{"d": 8, "gente": 9, "nac": 0, "lleg": 2, "fueron": 0, "muertes": {}, "hecho": {}, "usado": {}, "comido": {}, "podrido": {}, "quemado": {}, "hay": {"pan": 5}}]
	var s := Ledger.season_sum(recs, 0)
	assert_eq(s.dias, 2)
	assert_eq(s.gente, 9, "la del último día")
	assert_eq([s.gente_min, s.gente_max], [8, 9])
	assert_eq(s.nac, 1)
	assert_eq(s.lleg, 0, "la llegada del día 8 es del verano")
	assert_eq(s.muertes, {"vejez": 1})
	assert_eq(s.hecho, {"madera": 5})
	assert_eq(s.comido, {"pan": 9})
	assert_eq(s.hay, {"pan": 6, "madera": 4}, "lo que había al terminar")
	assert_eq(Ledger.seasons_of(recs), [0, 1])
	var rows := Ledger.goods_rows(s, {"pan": 10})
	var pan: Dictionary = rows.filter(func(r): return r.tipo == "pan")[0]
	assert_eq(int(pan.comido), 9)
	assert_eq(int(pan.tendencia), -1, "bajó de 10 a 6")
	var wood: Dictionary = rows.filter(func(r): return r.tipo == "madera")[0]
	assert_eq(int(wood.tendencia), 1, "no había y ahora hay")

## Con la partida de verdad: la foto de partida, un bebé, un muerto, uno que se va y lo cosechado.
func test_el_libro_anota_el_dia() -> void:
	var pp := People.new()
	var a := pp.add(_person(0, -200.0))
	var b := pp.add(_person(0, -200.0))
	var c := pp.add(_person(0, -200.0))
	var st := _stocks()
	var s := Sites.new()
	var led := Ledger.new()
	led.start(pp.all(), st, s)
	var r0 := led.record(1, pp.all(), [], st, s)
	assert_eq([r0.nac, r0.lleg, r0.fueron], [0, 0, 0], "los del arranque no nacieron ni llegaron hoy")
	assert_eq(r0.gente, 3)
	var baby := Person.new()
	baby.born = 1.9
	baby.parents = [a.id, b.id]
	pp.add(baby)
	var deaths := Deaths.new()
	deaths.add(c, "hambre", 2.0, Vector3.ZERO, 0.0)
	pp.remove(c.id)
	st.harvested("bayas", 7)
	var r1 := led.record(2, pp.all(), deaths.dead, st, s)
	assert_eq(r1.nac, 1)
	assert_eq(r1.muertes, {"hambre": 1})
	assert_eq(r1.hecho, {"bayas": 7})
	assert_eq(r1.ninos, 1, "el bebé, entre los chicos")
	pp.remove(b.id)
	var r2 := led.record(3, pp.all(), deaths.dead, st, s)
	assert_eq(r2.fueron, 1, "se fue sin morir")
	assert_eq(r2.muertes, {}, "el muerto de ayer no se cuenta dos veces")
	var tot := led.totals()
	assert_eq([tot.nac, tot.fueron], [1, 1])
	assert_eq(tot.muertes, {"hambre": 1})
	# se guarda: lo de antes sigue y no se vuelve a contar
	var led2 := Ledger.new()
	led2.load_state(JSON.parse_string(JSON.stringify(led.save_state())))
	assert_true(led2.started())
	assert_eq(led2.days.size(), 3)
	assert_eq(led2.totals(), tot)
	assert_typeof(led2.days[1].muertes.hambre, TYPE_INT, "los números vuelven enteros")
	var r3 := led2.record(4, pp.all(), deaths.dead, st, s)
	assert_eq([r3.nac, r3.lleg, r3.fueron], [0, 0, 0], "después de cargar, nada nuevo")
	assert_eq(r3.muertes, {})

## Lo más viejo se suma aparte: los totales no se pierden.
func test_lo_viejo_se_suma() -> void:
	var led := Ledger.new()
	var pp := People.new()
	var st := _stocks()
	var s := Sites.new()
	led.start(pp.all(), st, s)
	for d in Ledger.KEEP_DAYS + 5:
		var p := Person.new()
		p.born = -100.0
		pp.add(p)   # uno que llega por día
		led.record(d + 1, pp.all(), [], st, s)
	assert_eq(led.days.size(), Ledger.KEEP_DAYS)
	assert_eq(int(led.totals().lleg), Ledger.KEEP_DAYS + 5, "los que llegaron, todos")

## El revisor del 8-dic: el que nace (o llega) y muere el mismo día cuenta las dos cosas; los muertos de una partida vieja
## van a lo de toda la partida; lo que hay queda solo en el último día de la estación; la flechita de la primera
## estación compara contra la foto de partida.
func test_lo_del_revisor() -> void:
	var ch := Ledger.people_change({1: true}, [{"id": 1}], {9: {"causa": "frío", "edad": 0.2}, 8: {"causa": "lobos", "edad": 30.0}})
	assert_eq(ch.nac, 1, "el bebé que nació y murió el mismo día")
	assert_eq(ch.lleg, 1, "el que llegó y murió el mismo día")
	assert_eq(ch.muertes, {"frío": 1, "lobos": 1})
	var pp := People.new()
	var a := pp.add(_person(0, -200.0))
	var old := Person.new()
	old.id = 99
	old.name = "Viejo"
	var deaths := Deaths.new()
	deaths.add(old, "vejez", 0.5, Vector3.ZERO, 0.0)
	var st := _stocks()
	var pile := st.add_pile("madera", Transform3D(), Vector3.ZERO)
	st.deposit_at(pile, "madera", 10)
	var s := Sites.new()
	var led := Ledger.new()
	led.start(pp.all(), st, s, deaths.dead)
	assert_eq(led.totals().muertes, {"vejez": 1}, "el muerto de antes del libro cuenta en toda la partida")
	var r1 := led.record(1, pp.all(), deaths.dead, st, s)
	assert_eq(r1.muertes, {}, "y no vuelve a contarse el primer día")
	assert_eq(led.hay_before(0), {"madera": 10}, "la primera estación: lo de la foto de partida")
	st.deposit_at(pile, "madera", 5)
	led.record(2, pp.all(), deaths.dead, st, s)
	assert_false(led.days[0].has("hay"), "el día 1 ya no guarda lo que hay (no es el último de su estación)")
	assert_eq(led.days[1].hay, {"madera": 15})
	for d in range(3, 9): led.record(d, pp.all(), deaths.dead, st, s)   # hasta el día 8: el verano
	assert_eq(led.hay_before(1), {"madera": 15}, "el verano compara contra el último día de la primavera")
	assert_eq(Ledger.season_sum(led.days, 0).hay, {"madera": 15})
	var rows := Ledger.goods_rows(Ledger.season_sum(led.days, 0), {}, false)
	assert_eq(int(rows[0].tendencia), 0, "sin base, sin flechita")
	assert_eq(a.id, pp.all()[0].id)

## Los textos que se leían mal en la partida jugada del 10-dic.
func test_la_gente_de_la_estacion_en_singular_y_plural() -> void:
	assert_eq(Ledger.people_text(8, 1, 6, 1), "Al terminar: 8 personas (1 chico, 6 adultos, 1 anciano).")
	assert_eq(Ledger.people_text(1, 0, 1, 0), "Al terminar: 1 persona (0 chicos, 1 adulto, 0 ancianos).")
