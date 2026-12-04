extends GutTest
## La forma de los campos de cuatro puntos (FieldShape, puro): el orden del frente, qué figuras
## sirven, las celdas de adentro con sus dueñas, el recorte y lo que se pisa.

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> Array:
	return [Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(c.x, 0, c.y), Vector3(d.x, 0, d.y)]

func test_el_frente_manda_y_el_campo_queda_de_su_lado() -> void:
	var pts := _quad(Vector2(0, 0), Vector2(20, 0), Vector2(20, -12), Vector2(0, -12))
	var c := FieldShape.canonical(pts)
	var poly := FieldShape.local_poly(c)
	for p in poly: assert_true(p.y >= -0.001, "todo del mismo lado del frente: %s" % str(poly))
	assert_almost_eq((poly[1] - poly[0]).length(), 20.0, 0.001, "el frente sigue siendo el mismo segmento")
	assert_almost_eq(poly[1].y, 0.0, 0.001, "y queda sobre la x local")
	assert_eq(FieldShape.canonical(c), c, "ya en orden, no cambia")

func test_un_rectángulo_viejo_da_las_mismas_celdas_en_el_mismo_orden() -> void:
	var pts := FieldShape.rect(Vector3(100, 0, 50), 0.4, 7, 5)
	var s := FieldShape.cells_of(FieldShape.local_poly(FieldShape.canonical(pts)))
	assert_eq((s.cells as Array).size(), 35)
	assert_eq(s.cells[0], Vector2i(0, 0))
	assert_eq(s.cells[1], Vector2i(1, 0), "a lo largo del frente")
	assert_eq(s.cells[7], Vector2i(0, 1), "y después la fila siguiente")
	assert_eq((s.draw as Array).size(), 35, "sin puntas: cada celda se dibuja a sí misma")

func test_qué_figuras_sirven() -> void:
	assert_eq(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(24, 0), Vector2(30, 20), Vector2(-4, 16))), "", "un trapecio torcido sirve")
	assert_string_contains(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(20, 0), Vector2(0, 20), Vector2(20, 20))), "se cruzan")
	assert_string_contains(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(20, 0), Vector2(10, 4), Vector2(10, 20))), "hacia adentro")
	assert_string_contains(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(30, 0), Vector2(30, 5), Vector2(0, 5))), "angosto")
	assert_string_contains(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(80, 0), Vector2(80, 20), Vector2(0, 20))), "muy largo")
	assert_ne(FieldShape.why_bad(_quad(Vector2(0, 0), Vector2(30, 0), Vector2(40, 6), Vector2(10, 6))), "")

func test_las_celdas_siguen_al_área_y_las_puntas_tienen_dueña() -> void:
	var pts := FieldShape.canonical(_quad(Vector2(0, 0), Vector2(28, 0), Vector2(36, 22), Vector2(-6, 18)))
	var poly := FieldShape.local_poly(pts)
	var s := FieldShape.cells_of(poly)
	var n := (s.cells as Array).size()
	assert_almost_eq(float(n) * 16.0, FieldShape.area(poly), 16.0 * 4.0, "las celdas del campo cubren el área (±4 celdas)")
	var total := 0.0
	for e in s.draw:
		assert_true(int(e[1]) >= 0 and int(e[1]) < n, "toda punta tiene dueña del campo")
		total += FieldShape.area(FieldShape.clip(FieldShape.cell_poly(e[0]), poly))
	assert_almost_eq(total, FieldShape.area(poly), 0.01, "lo que se dibuja es la figura entera, sin huecos ni de más")
	var order: Array = s.cells
	for k in range(1, order.size()):
		var a: Vector2i = order[k - 1]
		var b: Vector2i = order[k]
		assert_true(b.y > a.y or (b.y == a.y and b.x > a.x), "fila por fila desde el frente")

func test_recorte_y_adentro() -> void:
	var tri := PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(0, 4)])
	var cut := FieldShape.clip(FieldShape.cell_poly(Vector2i(0, 0)), tri)
	assert_almost_eq(FieldShape.area(cut), 8.0, 0.001, "media celda")
	assert_true(FieldShape.contains(tri, Vector2(1, 1)))
	assert_false(FieldShape.contains(tri, Vector2(3, 3)))
	assert_eq(FieldShape.clip(FieldShape.cell_poly(Vector2i(5, 5)), tri).size(), 0, "lejos: nada")

func test_lo_que_se_pisa_y_la_distancia() -> void:
	var a := _quad(Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20))
	var b := _quad(Vector2(20, 0), Vector2(40, 0), Vector2(40, 20), Vector2(20, 20))
	var c := _quad(Vector2(15, 5), Vector2(30, 5), Vector2(30, 15), Vector2(15, 15))
	assert_false(FieldShape.overlap(a, b), "pegados borde con borde no se pisan")
	assert_true(FieldShape.overlap(a, c))
	assert_eq(FieldShape.distance_to(a, Vector3(10, 0, 10)), 0.0)
	assert_almost_eq(FieldShape.distance_to(a, Vector3(25, 0, 10)), 5.0, 0.001)

func test_lo_que_se_carga_es_más_suelto_que_lo_que_se_traza() -> void:
	var thin := _quad(Vector2(0, 0), Vector2(30, 0), Vector2(30, 7.9), Vector2(0, 7.9))
	assert_ne(FieldShape.why_bad(thin), "", "no se traza de 7,9 m de ancho")
	assert_true(FieldShape.loadable(thin), "pero uno guardado así no se pierde al cargar")
	assert_false(FieldShape.loadable(_quad(Vector2(0, 0), Vector2(20, 0), Vector2(0, 20), Vector2(20, 20))), "los lados cruzados no")
	assert_false(FieldShape.loadable(_quad(Vector2(0, 0), Vector2(20, 0), Vector2(10, 4), Vector2(10, 20))), "con una esquina hacia adentro no")
	assert_false(FieldShape.loadable([Vector3.ZERO, Vector3(1, 0, 0), Vector3(INF, 0, 0), Vector3(0, 0, 1)]), "con un punto roto no")

func test_la_dueña_de_cada_celda_se_busca_rápido() -> void:
	var s := FieldShape.cells_of(FieldShape.local_poly(FieldShape.canonical(_quad(Vector2(0, 0), Vector2(28, 0), Vector2(36, 22), Vector2(-6, 18)))))
	for e in s.draw: assert_eq(int(s.owner[e[0]]), int(e[1]))
	assert_eq((s.owner as Dictionary).size(), (s.draw as Array).size())
