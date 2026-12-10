extends GutTest
## Un camino se pega a cualquiera de los cuatro lados de una obra, no solo a la puerta (pedido del
## usuario, 6-dic): Sites.sides_of (el medio de cada lado de la planta, girada) y Sites.side_near (cuál
## se elige). Puro.

func _flat_ground(_p: Vector3) -> String:
	return ""

func _hut(pos: Vector3, yaw: float) -> Dictionary:
	return {"id": 3, "tipo": "choza", "pos": pos, "yaw": yaw}

## La choza con patio (10-dic, radio 4,5): los cuatro lados quedan en el borde del patio (el círculo de
## Roads.check), adelante también, y la puerta (donde se entra y se duerme) sigue en la cabaña.
func test_los_cuatro_lados_de_una_choza_derecha() -> void:
	var s := _hut(Vector3(10, 0, 20), 0.0)
	var sides := Sites.sides_of(s)
	var reach := Sites.radius_of(s) + 0.7   # la casa con patio: con margen (la curva del camino que llega no pisa la obra)
	assert_eq(sides.size(), 4)
	assert_almost_eq(Vector3(sides[0]).distance_to(Vector3(10, 0, 20 + Sites.radius_of(s) + 0.7)), 0.0, 0.001, "adelante, enfrente del patio")
	assert_almost_eq(Sites.door_of(s).distance_to(Vector3(10, 0, 20 + 3.1)), 0.0, 0.001, "la puerta, en la cabaña")
	assert_almost_eq(Vector3(sides[1]).distance_to(Vector3(10 + reach, 0, 20)), 0.0, 0.001, "un costado")
	assert_almost_eq(Vector3(sides[2]).distance_to(Vector3(10, 0, 20 - reach)), 0.0, 0.001, "atrás")
	assert_almost_eq(Vector3(sides[3]).distance_to(Vector3(10 - reach, 0, 20)), 0.0, 0.001, "el otro costado")

## Una obra sin patio: adelante es la puerta y los lados, a 0,7 m de su planta (el leñador: 3,6 × 3,0).
func test_sin_patio_adelante_es_la_puerta() -> void:
	var s := {"id": 4, "tipo": "lenador", "pos": Vector3(10, 0, 20), "yaw": 0.0}
	var sides := Sites.sides_of(s)
	assert_eq(sides[0], Sites.door_of(s), "adelante es la puerta, como siempre")
	assert_almost_eq(Vector3(sides[0]).z, 20 + Sites.radius_of(s) + 0.7, 0.001)

func test_girada_los_lados_giran_con_ella() -> void:
	var s := _hut(Vector3.ZERO, PI * 0.5)
	var sides := Sites.sides_of(s)
	var reach := Sites.radius_of(s) + 0.7
	assert_almost_eq(Vector3(sides[0]).x, Sites.radius_of(s) + 0.7, 0.001, "girada un cuarto, adelante mira a +X")
	assert_almost_eq(Sites.door_of(s).x, 3.1, 0.001, "y la puerta también")
	assert_almost_eq(Vector3(sides[1]).z, -reach, 0.001, "y el costado queda en -Z")
	assert_almost_eq(Vector3(sides[1]).x, 0.0, 0.001)
	assert_almost_eq(Vector3(sides[2]).x, -reach, 0.001, "atrás, en -X")

func test_ningun_lado_pisa_la_obra() -> void:
	for tipo in Sites.BUILDINGS:
		var s := {"id": 1, "tipo": tipo, "pos": Vector3(5, 0, 5), "yaw": 0.7}
		var block := Sites.radius_of(s) + Roads.CLEAR
		for q in Sites.sides_of(s):
			assert_gt(Vector2(q.x - 5.0, q.z - 5.0).length(), block, "%s: el lado queda afuera de lo que Roads.check ve como la obra" % tipo)

func test_se_elige_el_lado_mas_cerca() -> void:
	var s := _hut(Vector3.ZERO, 0.0)
	assert_eq(Sites.side_near(s, Vector3(0, 0, 7)), 0, "de frente: la puerta")
	assert_eq(Sites.side_near(s, Vector3(7, 0, 1)), 1, "por el costado")
	assert_eq(Sites.side_near(s, Vector3(0.5, 0, -7)), 2, "por atrás")
	assert_eq(Sites.side_near(s, Vector3(-7, 0, -1)), 3, "por el otro costado")

func test_el_mouse_se_pega_al_lado_mas_cerca_y_el_camino_llega_sin_pisar() -> void:
	var s := _hut(Vector3(30, 0, 30), 0.3)
	var r := Roads.new()
	var doors: Array = []
	var sides := Sites.sides_of(s)
	for k in sides.size(): doors.append([sides[k], int(s.id), k])
	var side: Vector3 = sides[1]
	var out: Vector3 = (side - Vector3(s.pos)).normalized()
	var sn := r.snap(side + out * 1.5, doors)
	assert_eq(String(sn.tipo), "puerta", "se pega a la obra")
	assert_eq(int(sn.obra), 3)
	assert_eq(int(sn.lado), 1, "al costado, no a la puerta")
	assert_almost_eq(Vector3(sn.pos).distance_to(side), 0.0, 0.001, "en el medio de ese lado")
	var path := Roads.curve([side + out * 20.0, Vector3(sn.pos)])
	var blockers := [[s.pos, Sites.radius_of(s) + Roads.CLEAR, "una obra"]]
	assert_eq(r.check(path, _flat_ground, blockers, [], [{}, sn]), "", "un camino que llega al costado no pisa la obra")
	assert_eq(int(r.snap(sides[2] + Vector3(0.3, 0, 0), doors).lado), 2, "cerca de atrás, atrás")

func test_sin_lado_es_la_puerta() -> void:
	var r := Roads.new()
	var door := r.snap(Vector3(50, 0, 50), [[Vector3(51, 0, 51), 7]])
	assert_eq(int(door.lado), 0, "lo que pasa solo puertas sigue andando")

## Frente a la puerta de una obra imantada (a 2,8 m del eje del camino), un clic sobre el camino es el
## camino: ganaba la puerta y un ramal que arrancaba ahí "cruza otro camino" (el revisor del 6-dic).
func test_frente_a_la_puerta_gana_el_camino() -> void:
	var r := Roads.new()
	r.add(Roads.curve([Vector3(0, 0, 0), Vector3(30, 0, 0)]), [])
	var doors := [[Vector3(15, 0, 2.8), 5, 0]]
	for x in [14.0, 15.0, 16.0]:
		var sn := r.snap(Vector3(x, 0, 0.2), doors)
		assert_eq(String(sn.tipo), "medio", "sobre el eje, a %.0f m: el camino" % x)
	assert_eq(String(r.snap(Vector3(15, 0, 1.6), doors).tipo), "medio", "más cerca del borde que de la puerta: el camino")
	var at_door := r.snap(Vector3(15.2, 0, 2.6), doors)
	assert_eq(String(at_door.tipo), "puerta", "junto a la puerta: la puerta")
	assert_eq(int(at_door.obra), 5)
	assert_eq(String(r.snap(Vector3(40, 0, 20), [[Vector3(40.5, 0, 21), 6, 0]]).tipo), "puerta", "lejos de un camino, la puerta como siempre")

## Un lado sobre una pila del edificio o sobre la huerta de la curandera no se ofrece: el camino salía
## verde porque Roads.check solo ve el círculo de la obra (el revisor del 6-dic: la leñera, a 0,28 m).
func test_un_lado_sobre_una_pila_o_la_huerta_no_se_ofrece() -> void:
	for tipo in ["lenera", "saladero", "recolectora", "pescador", "horno_tejas", "lenador"]:
		var s := {"id": 1, "tipo": tipo, "pos": Vector3.ZERO, "yaw": 0.0}
		assert_ne(Sites.side_near(s, Vector3(Sites.radius_of(s) + 2.0, 0, -0.2)), 1, "%s: el costado +X cae sobre su pila" % tipo)
	var cura := {"id": 2, "tipo": "curandera", "pos": Vector3.ZERO, "yaw": 0.0}
	assert_ne(Sites.side_near(cura, Vector3(-4.5, 0, 0)), 3, "la curandera: ese costado da a la huerta")
	# La panadería: su costado 3 quedaba a 1,21 m de la pila, debajo del camino que llega (medio ancho 1,3 m)
	var pan := {"id": 3, "tipo": "panaderia", "pos": Vector3.ZERO, "yaw": 0.0}
	assert_false(Sites.side_open(pan, 3), "la panadería: el camino pisaba la pila")
	var dep := {"id": 4, "tipo": "deposito", "pos": Vector3.ZERO, "yaw": 0.0}
	assert_true(Sites.side_open(dep, 1) and Sites.side_open(dep, 3), "el depósito conserva sus costados (las pilas a 2,1 m: el camino no las pisa)")
	for tipo in Sites.BUILDINGS:
		var s := {"id": 1, "tipo": tipo, "pos": Vector3(5, 0, 5), "yaw": 0.4}
		var sides := Sites.sides_of(s)
		assert_eq(sides.size(), 4, "%s: los cuatro, para que el índice no cambie" % tipo)
		for k in sides.size():
			var q: Vector3 = sides[k] + (Vector3(sides[k]) - Vector3(5, 0, 5)).normalized() * 0.5
			var got := Sites.side_near(s, q)
			for e in Sites.BUILDINGS[tipo].get("pilas", []):
				var pile: Vector3 = Vector3(5, 0, 5) + Basis(Vector3.UP, 0.4) * (e[1] as Vector3)
				if got != 0: assert_gt(Vector2(sides[got].x - pile.x, sides[got].z - pile.z).length(), Sites.side_pile_clear() - 0.001, "%s: el lado %d no cae sobre su pila" % [tipo, got])

## Los lados salen del medio de la planta de verdad (`solido_c`), a 0,7 m del borde: los costados de la
## cantera quedaban 2,14 m adelante del medio, los de la curtiduría 0,9 y los del telar 0,83.
func test_los_lados_salen_del_medio_de_la_planta() -> void:
	for tipo in ["cantera", "curtiduria", "tejedor"]:
		var info: Dictionary = Sites.BUILDINGS[tipo]
		var s := {"id": 1, "tipo": tipo, "pos": Vector3(10, 0, 10), "yaw": 0.0}
		var sides := Sites.sides_of(s)
		var c := Sites.solid_center(info)
		assert_almost_eq(Vector3(sides[1]).z - 10.0, c.z, 0.001, "%s: un costado, a la altura del medio de su planta" % tipo)
		assert_almost_eq(Vector3(sides[3]).z - 10.0, c.z, 0.001, "%s: y el otro" % tipo)
		assert_almost_eq(Vector3(sides[2]).x - 10.0, c.x, 0.001, "%s: atrás, en el medio" % tipo)
		# a 0,7 m del borde de la planta, salvo que eso caiga adentro del círculo que Roads.check ve como la
		# obra (ahí ningún camino llega): entonces, justo afuera de él
		var block := Sites.radius_of(s) + Roads.CLEAR
		for k in [1, 2, 3]:
			var loc: Vector3 = Vector3(sides[k]) - Vector3(10, 0, 10) - c
			var gap := (absf(loc.x) - float(info.solido[0]) * 0.5) if k != 2 else (absf(loc.z) - float(info.solido[1]) * 0.5)
			var out := Vector2(Vector3(sides[k]).x - 10.0, Vector3(sides[k]).z - 10.0).length()
			assert_true(gap >= 0.7 - 0.001, "%s, lado %d: a 0,7 m del borde o más (%.2f)" % [tipo, k, gap])
			assert_true(absf(gap - 0.7) < 0.001 or absf(out - block) < 0.1, "%s, lado %d: a 0,7 m, o justo afuera del círculo (%.2f m del borde, %.2f del centro)" % [tipo, k, gap, out])

## La choza: atrás, a 0,7 m de su pared (antes, a la distancia de la puerta: 0,9 m de la pared).
## Atrás, a 0,7 m de la pared como mínimo; la choza con patio (10-dic), en el borde del patio.
func test_atras_de_la_choza_a_07_de_la_pared() -> void:
	var s := _hut(Vector3.ZERO, 0.0)
	var sides := Sites.sides_of(s)
	assert_almost_eq(Vector3(sides[2]).z, -(Sites.radius_of(s) + 0.7), 0.001)
	assert_lt(Vector3(sides[2]).z, -(4.4 * 0.5 + 0.7))
