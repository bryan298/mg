extends GutTest
## Los que llegan por mar (paso 11.5·2): cuándo se anuncia una familia, de cuántos, los avisos y el
## guardado. (La playa, el bote y la caminata, en la sonda: sonda_llegadas.gd.)

func test_cuando_llega_una_familia() -> void:
	assert_false(Arrivals.should_announce(5, 0, -1, 4, 20.0, 0.0), "no antes del verano del primer año")
	assert_true(Arrivals.should_announce(8, 1, -1, 4, 20.0, 0.1), "con camas y comida, en el verano")
	assert_false(Arrivals.should_announce(9, 1, 1, 4, 20.0, 0.1), "una por estación")
	assert_true(Arrivals.should_announce(16, 2, 1, 4, 20.0, 0.1), "en la estación siguiente, otra")
	assert_false(Arrivals.should_announce(9, 1, -1, 1, 20.0, 0.1), "con una sola cama libre, no")
	assert_false(Arrivals.should_announce(9, 1, -1, 4, 3.0, 0.1), "sin comida guardada, no")
	assert_false(Arrivals.should_announce(15, 2, 1, 4, 10.0, 0.1), "en otoño, sin comida hasta la primavera, no (7-dic)")
	assert_true(Arrivals.should_announce(15, 2, 1, 4, 14.0, 0.1), "con comida hasta la primavera, sí")
	assert_false(Arrivals.should_announce(9, 1, -1, 4, 20.0, 0.9), "y no todos los días: es una chance")

func test_de_cuantos() -> void:
	assert_eq(Arrivals.family_size(4, 0.0), 2, "la pareja sola")
	assert_eq(Arrivals.family_size(4, 0.5), 3, "con un hijo")
	assert_eq(Arrivals.family_size(4, 0.99), 4, "con dos")
	assert_eq(Arrivals.family_size(2, 0.99), 2, "lo que entra en las camas")
	assert_eq(Arrivals.family_size(9, 0.99), Arrivals.FAMILY_MAX)

func test_los_avisos() -> void:
	assert_eq(Arrivals.announce_text(3), "Se ve un bote a lo lejos: mañana llega una familia de 3.")
	assert_eq(Arrivals.arrive_text(["Ana", "Bruno", "Cata"]), "Llegó un bote con Ana, Bruno y Cata. Caminan hasta la aldea.")
	assert_eq(Arrivals.arrive_text(["Ana"]), "Llegó un bote con Ana. Caminan hasta la aldea.")

func test_se_guarda() -> void:
	var a := Arrivals.new()
	a.last_season = 2
	a.pending = {"day": 17, "size": 3, "seed": 99}
	a.boats = [{"pos": Vector3(10, 1, 20), "yaw": 0.5}]
	var b := Arrivals.new()
	b.load_state(JSON.parse_string(JSON.stringify(a.save_state())))
	assert_eq(b.last_season, 2)
	assert_eq(b.pending, {"day": 17, "size": 3, "seed": 99})
	assert_eq(b.boats.size(), 1)
	assert_almost_eq(Vector3(b.boats[0].pos).distance_to(Vector3(10, 1, 20)), 0.0, 0.001)
	var c := Arrivals.new()
	c.load_state({"viene": {"size": 40}, "botes": ["roto", {"pos": [1, 2]}]})
	assert_eq(int(c.pending.size), Arrivals.FAMILY_MAX, "lo raro se ordena al cargar")
	assert_eq(c.boats.size(), 0)

func test_la_familia() -> void:
	var people := People.new()
	people.create_survivors(1234, Vector3(50, 0, 50), null, 30.0)
	var before := people.count()
	var names: Array = people.all().map(func(p): return p.name.get_slice(" ", 0))
	var fam := people.add_family(4, 77, Vector3(10, 0, 10), null, 30.0)
	assert_eq(fam.size(), 4)
	assert_eq(people.count(), before + 4)
	assert_eq([fam[0].sex, fam[1].sex], ["m", "f"], "primero la pareja")
	for i in 2:
		var age: float = fam[i].age(30.0)
		assert_true(age >= 20.0 and age <= 40.0, "la pareja, de 20 a 40: %.1f" % age)
	for i in range(2, 4):
		var age: float = fam[i].age(30.0)
		assert_true(age >= 2.0 and age <= 12.0, "los hijos, de 2 a 12: %.1f" % age)
	assert_eq(fam.map(func(p): return p.family).reduce(func(a, b): return a if a == b else -99), fam[0].family, "todos con el mismo número de familia")
	assert_true(fam[0].family >= 0)
	for p in fam:
		assert_false(p.name.get_slice(" ", 0) in names, "nombre que no está en la aldea: " + p.name)
		names.append(p.name.get_slice(" ", 0))
	var otra := people.add_family(2, 78, Vector3(10, 0, 10), null, 30.0)
	assert_ne(otra[0].family, fam[0].family, "la familia siguiente, con otro número")

func test_la_tirada_es_del_dia() -> void:
	# Sale de la semilla de la isla y del día: guardar y cargar la mañana no la repite (el revisor)
	assert_eq(ArrivalsRun.day_rng(1234, 9).randf(), ArrivalsRun.day_rng(1234, 9).randf(), "el mismo día, la misma")
	assert_ne(ArrivalsRun.day_rng(1234, 9).randf(), ArrivalsRun.day_rng(1234, 10).randf(), "otro día, otra")
	assert_ne(ArrivalsRun.day_rng(1234, 9).randf(), ArrivalsRun.day_rng(99, 9).randf(), "otra isla, otra")

func test_bajan_de_viaje_no_naufragos() -> void:
	var people := People.new()
	var fam := people.add_family(2, 5, Vector3.ZERO, null, 30.0)
	for k in Needs.KEYS: assert_eq(Needs.value(fam[0], k), People.ARRIVAL_NEEDS, k)

## El camino de la playa a la aldea no cruza un lugar peligroso (el año emulado del 6-dic, semilla 1234: trece
## familias llegaron por mar y el jabalí del revolcadero que había en el camino mató a casi todas).
func test_el_camino_de_la_playa_no_cruza_el_revolcadero() -> void:
	var wallow := Vector3(50, 0, 0)
	var danger := func(q: Vector3) -> bool: return q.distance_to(wallow) < 15.0
	var straight := PackedVector3Array([Vector3(0, 0, 0), Vector3(100, 0, 0)])   # dos puntos lejos del revolcadero, pero el tramo lo cruza
	assert_true(Arrivals.path_crosses(straight, danger), "se prueba el tramo, no solo sus puntas")
	var around := PackedVector3Array([Vector3(0, 0, 0), Vector3(50, 0, 30), Vector3(100, 0, 0)])
	assert_false(Arrivals.path_crosses(around, danger), "rodeándolo, no")
	assert_true(Arrivals.path_crosses(PackedVector3Array([Vector3(45, 0, 5)]), danger), "un punto adentro")
	assert_false(Arrivals.path_crosses(straight, Callable()), "sin fauna, ninguna playa es peligrosa")
