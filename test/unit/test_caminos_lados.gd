extends GutTest
## Un camino se pega a cualquiera de los cuatro lados de una obra, no solo a la puerta (pedido del
## usuario, 6-dic): Sites.sides_of (el medio de cada lado de la planta, girada) y Sites.side_near (cuál
## se elige). Puro.

func _flat_ground(_p: Vector3) -> String:
	return ""

func _hut(pos: Vector3, yaw: float) -> Dictionary:
	return {"id": 3, "tipo": "choza", "pos": pos, "yaw": yaw}

func test_los_cuatro_lados_de_una_choza_derecha() -> void:
	var s := _hut(Vector3(10, 0, 20), 0.0)
	var sides := Sites.sides_of(s)
	assert_eq(sides.size(), 4)
	assert_eq(sides[0], Sites.door_of(s), "adelante es la puerta, como siempre")
	# la choza: planta de 5,5 × 4,4 y radio 2,4 → a 0,7 m del borde (y nunca más cerca que el radio)
	assert_almost_eq(Vector3(sides[1]).distance_to(Vector3(10 + 2.75 + 0.7, 0, 20)), 0.0, 0.001, "un costado, al borde de la planta")
	assert_almost_eq(Vector3(sides[2]).distance_to(Vector3(10, 0, 20 - 2.4 - 0.7)), 0.0, 0.001, "atrás, a la distancia de la puerta")
	assert_almost_eq(Vector3(sides[3]).distance_to(Vector3(10 - 2.75 - 0.7, 0, 20)), 0.0, 0.001, "el otro costado")

func test_girada_los_lados_giran_con_ella() -> void:
	var s := _hut(Vector3.ZERO, PI * 0.5)
	var sides := Sites.sides_of(s)
	assert_eq(sides[0], Sites.door_of(s))
	assert_almost_eq(Vector3(sides[0]).x, 3.1, 0.001, "girada un cuarto, la puerta mira a +X")
	assert_almost_eq(Vector3(sides[1]).z, -3.45, 0.001, "y el costado queda en -Z")
	assert_almost_eq(Vector3(sides[1]).x, 0.0, 0.001)
	assert_almost_eq(Vector3(sides[2]).x, -3.1, 0.001, "atrás, en -X")

func test_ningun_lado_pisa_la_obra() -> void:
	for tipo in Sites.BUILDINGS:
		var s := {"id": 1, "tipo": tipo, "pos": Vector3(5, 0, 5), "yaw": 0.7}
		var block := Sites.radius_of(s) + Roads.CLEAR
		for q in Sites.sides_of(s):
			assert_gt(Vector2(q.x - 5.0, q.z - 5.0).length(), block, "%s: el lado queda afuera de lo que Roads.check ve como la obra" % tipo)

func test_se_elige_el_lado_mas_cerca() -> void:
	var s := _hut(Vector3.ZERO, 0.0)
	assert_eq(Sites.side_near(s, Vector3(0, 0, 6)), 0, "de frente: la puerta")
	assert_eq(Sites.side_near(s, Vector3(5, 0, 1)), 1, "por el costado")
	assert_eq(Sites.side_near(s, Vector3(0.5, 0, -5)), 2, "por atrás")
	assert_eq(Sites.side_near(s, Vector3(-6, 0, -1)), 3, "por el otro costado")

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
