extends GutTest
## El camino que rodea el revolcadero de un jabalí y el territorio de los lobos (6-dic; docs/ALDEANOS.md 5.27,
## SafeRoute). Con una "malla" que va en línea recta.

var line := func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b])

func test_rodea_la_zona_que_cruza() -> void:
	var zone := [Vector3(50, 0, 0), 20.0]
	var r := SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [zone], line)
	var p: PackedVector3Array = r.path
	assert_eq(int(r.rodeos), 1)
	assert_false(bool(r.sin_rodeo))
	assert_gte(SafeRoute.closest(p, zone[0]), 20.0, "no entra a la zona")
	assert_eq(p[0], Vector3.ZERO, "sale de donde estaba")
	assert_eq(p[p.size() - 1], Vector3(100, 0, 0), "y llega")
	assert_lt(SafeRoute.length(p), 160.0, "un rodeo, no la vuelta al mundo (derecho son 100 m)")

func test_el_camino_que_no_cruza_queda_igual() -> void:
	var r := SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [[Vector3(50, 0, 40), 20.0]], line)
	assert_eq(r.path, PackedVector3Array([Vector3.ZERO, Vector3(100, 0, 0)]))
	assert_eq(int(r.rodeos), 0)
	assert_eq(SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [], line).path.size(), 2, "sin zonas, el de siempre")

func test_el_que_va_adentro_entra_por_su_lado() -> void:
	# A levantar a un caído que está del otro lado del centro: rodea hasta su lado y entra por ahí, no por el medio
	var zone := [Vector3(50, 0, 0), 20.0]
	var to := Vector3(64, 0, 0)
	var p: PackedVector3Array = SafeRoute.route(Vector3.ZERO, to, [zone], line).path
	assert_eq(p[p.size() - 1], to, "llega")
	assert_gte(SafeRoute.closest(p.slice(0, p.size() - 1), zone[0]), 20.0 - 0.01, "hasta el borde de su lado, sin entrar")
	assert_almost_eq(SafeRoute._flat(p[p.size() - 2], SafeRoute.rim(zone, to)), 0.0, 0.01, "entra por el borde del lado del caído")

func test_el_que_sale_de_adentro_sale_por_su_lado() -> void:
	# El que lleva a un herido a una cama del otro lado (el revisor: cruzaba el revolcadero y caían los dos)
	var zone := [Vector3(50, 0, 0), 20.0]
	var from := Vector3(64, 0, 0)
	var p: PackedVector3Array = SafeRoute.route(from, Vector3.ZERO, [zone], line).path
	assert_eq(p[0], from)
	assert_almost_eq(SafeRoute._flat(p[1], SafeRoute.rim(zone, from)), 0.0, 0.01, "primero, al borde más cerca")
	assert_gte(SafeRoute.closest(p.slice(1), zone[0]), 20.0 - 0.01, "y de ahí, por afuera")
	assert_eq(p[p.size() - 1], Vector3.ZERO, "y llega")
	assert_eq(SafeRoute.route(Vector3(55, 0, 0), Vector3(45, 0, 0), [zone], line).path.size(), 2, "de adentro a adentro, derecho")
	assert_eq(SafeRoute.route(Vector3.ZERO, Vector3(54, 0, 0), [zone], line).path, PackedVector3Array([Vector3.ZERO, Vector3(54, 0, 0)]), "cerca del centro, ningún lado es mejor: derecho (no da la vuelta)")
	assert_eq(SafeRoute.route(Vector3.ZERO, Vector3(64, 0, 0), [zone], line, Callable(), false).path, PackedVector3Array([Vector3.ZERO, Vector3(64, 0, 0)]), "el cazador va derecho a su presa")
	assert_eq(SafeRoute.route(Vector3.ZERO, Vector3(64, 0, 0), [[Vector3(50, 0, 0), 20.0, false]], line).path, PackedVector3Array([Vector3.ZERO, Vector3(64, 0, 0)]), "a la guarida de los lobos, derecho: no da la vuelta")

func test_dos_zonas_en_el_camino() -> void:
	var a := [Vector3(40, 0, 0), 15.0]
	var b := [Vector3(110, 0, 0), 15.0]
	var r := SafeRoute.route(Vector3.ZERO, Vector3(150, 0, 0), [a, b], line)
	assert_eq(int(r.rodeos), 2)
	assert_gte(SafeRoute.closest(r.path, a[0]), 15.0, "rodea la primera…")
	assert_gte(SafeRoute.closest(r.path, b[0]), 15.0, "…y la segunda, sin perder el rodeo de la primera")
	assert_eq(r.path[r.path.size() - 1], Vector3(150, 0, 0))

func test_sin_rodeo_queda_el_de_siempre() -> void:
	var zone := [Vector3(50, 0, 0), 20.0]
	var narrow := func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, Vector3(50, 0, 0), b])   # un paso angosto: todo camino pasa por el medio
	var r := SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [zone], narrow)
	assert_true(bool(r.sin_rodeo))
	assert_eq(r.path, narrow.call(Vector3.ZERO, Vector3(100, 0, 0)))
	var stuck := func(a: Vector3, b: Vector3) -> PackedVector3Array: return PackedVector3Array([a, b]) if b == Vector3(100, 0, 0) and a == Vector3.ZERO else PackedVector3Array([a])   # a los puntos del rodeo no se llega
	assert_true(bool(SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [zone], stuck).sin_rodeo), "si el rodeo no llega, el de siempre")

func test_los_puntos_del_rodeo() -> void:
	var w := SafeRoute.waypoints(Vector3(30, 0, 0), Vector3(70, 0, 0), Vector3(50, 0, 0), 20.0, 1.0)
	assert_eq(w.size(), 3)
	for q in w: assert_almost_eq(Vector2(q.x - 50.0, q.z).length(), 20.0 + SafeRoute.CLEAR_M, 0.001, "sobre el círculo de afuera")
	assert_lt(w[0].x, 50.0, "antes")
	assert_almost_eq(w[1].x, 50.0, 0.001, "al costado")
	assert_gt(w[2].x, 50.0, "después")
	var other := SafeRoute.waypoints(Vector3(30, 0, 0), Vector3(70, 0, 0), Vector3(50, 0, 0), 20.0, -1.0)
	assert_eq(signf(w[1].z), -signf(other[1].z), "el otro lado")
	var hills := func(x: float, z: float) -> float: return 7.0
	var r := SafeRoute.route(Vector3.ZERO, Vector3(100, 0, 0), [[Vector3(50, 0, 0), 20.0]], line, hills)
	var mid: Array = Array((r.path as PackedVector3Array).slice(1, -1))
	assert_true(mid.any(func(q): return q.y == 7.0), "los puntos del rodeo, a la altura del suelo")

func test_las_cuentas_sin_muestrear() -> void:
	var c := Vector3(50, 0, 0)
	assert_almost_eq(SafeRoute.closest(PackedVector3Array([Vector3(0, 0, 10), Vector3(100, 0, 10)]), c), 10.0, 0.0001, "el punto más cerca del tramo, no de las puntas")
	assert_true(SafeRoute.enters(PackedVector3Array([Vector3(0, 0, 19.9), Vector3(100, 0, 19.9)]), [c, 20.0]), "rozándolo por adentro")
	assert_false(SafeRoute.enters(PackedVector3Array([Vector3(0, 0, 20.1), Vector3(100, 0, 20.1)]), [c, 20.0]), "por afuera")
	assert_eq(SafeRoute._cut(Vector3(0, 0, 0), Vector3(100, 0, 0), [c, 20.0]), [0.3, 0.7], "entra al 30 % y sale al 70 %")
	assert_eq(SafeRoute._cut(Vector3(0, 0, 30), Vector3(100, 0, 30), [c, 20.0]), [], "no lo toca")
