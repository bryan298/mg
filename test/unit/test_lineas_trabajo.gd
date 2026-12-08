extends GutTest
## Las líneas a los que trabajan en una obra (pedido del usuario el 6-dic, como Manor Lords): con la obra elegida,
## una línea blanca desde arriba de la obra hasta la cabeza de cada uno de los que trabajan ahí. Solo se ven.

func _person(id_job: int, at: Vector3, years: float) -> Person:
	var p := Person.new()
	p.born = Person.born_for(years, 10.0)
	p.position = at
	p.job = id_job
	return p

func test_una_linea_por_cada_uno_que_trabaja_ahi() -> void:
	var s := Sites.new()
	var lodge := s.place("lenador", Vector3(10, 0, 10))
	var other := s.place("recolectora", Vector3(60, 0, 10))
	var people: Array = [_person(lodge, Vector3(20, 0, 14), 30.0), _person(lodge, Vector3(4, 0, 30), 30.0), _person(other, Vector3(62, 0, 12), 30.0), _person(-1, Vector3(0, 0, 0), 30.0)]
	var workers := SiteCard.workers_of(lodge, people)
	assert_eq(workers.size(), 2, "solo los de su puesto")
	var flat := func(_x: float, _z: float) -> float: return 5.0
	var segs := SiteCard.worker_segments(s.get_site(lodge), workers, flat, 10.0)
	assert_eq(segs.size(), 2)
	for i in segs.size():
		var from: Vector3 = segs[i][0]
		var to: Vector3 = segs[i][1]
		assert_almost_eq(Vector2(from.x, from.z).distance_to(Vector2(10, 10)), 0.0, 0.001, "sale de la obra")
		assert_gt(from.y, 5.0 + SiteCard.LINE_FROM_Y - 0.001, "desde arriba de la obra")
		var p: Person = workers[i]
		assert_almost_eq(Vector2(to.x, to.z).distance_to(Vector2(p.position.x, p.position.z)), 0.0, 0.001, "llega a donde está")
		assert_almost_eq(to.y, 5.0 + p.head_height(10.0), 0.001, "a la altura de su cabeza")

func test_la_cabeza_de_un_chico_esta_mas_abajo() -> void:
	var grown := _person(1, Vector3.ZERO, 30.0)
	var kid := _person(1, Vector3.ZERO, 8.0)
	assert_gt(grown.head_height(10.0), kid.head_height(10.0))
	assert_gt(grown.head_height(10.0), 1.0, "un adulto pasa el metro")

func test_sin_trabajadores_no_hay_lineas() -> void:
	var s := Sites.new()
	var lodge := s.place("lenador", Vector3(10, 0, 10))
	assert_eq(SiteCard.worker_segments(s.get_site(lodge), [], func(_x, _z): return 0.0, 10.0).size(), 0)

## El arco ("curvada y bien bonita, no recta": el usuario): empieza en la obra, termina en la cabeza y sube en el
## medio, más cuanto más lejos está (con un mínimo y un tope); va siempre hacia adelante en planta.
func test_el_arco_sube_y_cae() -> void:
	var a := Vector3(0, 8, 0)
	var b := Vector3(40, 6, 0)
	var pts := SiteCard.arc_points(a, b, 20)
	assert_eq(pts.size(), 21)
	assert_almost_eq(pts[0].distance_to(a), 0.0, 0.001, "sale de la obra")
	assert_almost_eq(pts[20].distance_to(b), 0.0, 0.001, "llega a la cabeza")
	assert_almost_eq(pts[10].y - (a.y + b.y) * 0.5, 40.0 * SiteCard.ARC_RISE, 0.01, "el medio sube ARC_RISE por metro")
	for i in 20: assert_gt(pts[i + 1].x, pts[i].x, "siempre hacia adelante")
	var near := SiteCard.arc_points(Vector3(0, 8, 0), Vector3(2, 6, 0), 20)
	assert_almost_eq(near[10].y - 7.0, 1.5, 0.01, "cerca, por lo menos 1,5 m")
	var far := SiteCard.arc_points(Vector3(0, 8, 0), Vector3(200, 8, 0), 20)
	assert_almost_eq(far[10].y - 8.0, 14.0, 0.01, "lejos, no más de 14 m")
