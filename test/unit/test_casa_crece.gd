extends GutTest
## La casa que crece (HouseLevels): los tres niveles, lo que pide cada mejora, lo que tiene que tener
## cubierto una casa para subir y lo que la carta le dice al jugador cuando falta algo. Puro.

## Una casa que tiene todo para subir al nivel 2 (choza de 4 adultos, todos con ropa).
func _choza_lista() -> Dictionary:
	return {"nivel": 1, "comidas": {"galleta": 0.5, "pescado": 2.0}, "dias_sin_lena_3d": 0,
		"adultos": 4, "con_ropa": 4, "con_zapatos": 0}

## Una casa que tiene todo para subir al nivel 3.
func _casa_lista() -> Dictionary:
	return {"nivel": 2, "comidas": {"galleta": 0.5, "pescado": 2.0, "pan": 1.0}, "dias_sin_lena_3d": 0,
		"adultos": 4, "con_ropa": 4, "con_zapatos": 4}

## Cumple + falta = todos los requisitos del nivel (cuando el salto de nivel vale).
func _completo(r: Dictionary, target: int) -> void:
	assert_eq((r.cumple as Array).size() + (r.falta as Array).size(), HouseLevels.needs_for(target).size(),
		"cada requisito está en una de las dos listas")

func test_los_tres_niveles() -> void:
	assert_eq(HouseLevels.title(1), "Choza")
	assert_eq(HouseLevels.title(2), "Casa")
	assert_eq(HouseLevels.title(3), "Casa de piedra", "sin capitalize(): no 'Casa De Piedra'")
	assert_eq(HouseLevels.model(1), "choza")
	assert_eq(HouseLevels.model(2), "casa")
	assert_eq(HouseLevels.model(3), "casa_piedra")
	assert_eq(HouseLevels.beds(1), 4, "la choza de hoy (Sites.BUILDINGS): 4 camas")
	assert_eq(HouseLevels.pantry(1), 12, "y su despensa de 12 (PeopleBalance.HOME_FOOD)")
	assert_eq(HouseLevels.warmth(1), 0.0, "la choza no suma calor")

func test_camas_calor_y_despensa_crecen_con_el_nivel() -> void:
	assert_eq([HouseLevels.beds(1), HouseLevels.beds(2), HouseLevels.beds(3)], [4, 6, 8])
	assert_eq([HouseLevels.warmth(1), HouseLevels.warmth(2), HouseLevels.warmth(3)], [0.0, 2.0, 4.0])
	assert_eq([HouseLevels.pantry(1), HouseLevels.pantry(2), HouseLevels.pantry(3)], [12, 16, 20])
	for n in [1, 2]:
		assert_gt(HouseLevels.beds(n + 1), HouseLevels.beds(n), "más camas al subir")
		assert_gt(HouseLevels.warmth(n + 1), HouseLevels.warmth(n), "más calor al subir")
		assert_gt(HouseLevels.pantry(n + 1), HouseLevels.pantry(n), "más despensa al subir")

func test_el_nivel_que_sigue() -> void:
	assert_eq(HouseLevels.next_level(1), 2)
	assert_eq(HouseLevels.next_level(2), 3)
	assert_eq(HouseLevels.next_level(3), -1, "la de piedra es lo último")
	assert_eq(HouseLevels.next_level(0), -1, "un nivel que no existe no sigue a nada")
	assert_eq(HouseLevels.next_level(4), -1)
	assert_eq(HouseLevels.next_level(-1), -1)
	assert_true(HouseLevels.valid(1) and HouseLevels.valid(3))
	assert_false(HouseLevels.valid(0) or HouseLevels.valid(4))

func test_lo_que_cuesta_cada_mejora() -> void:
	assert_eq(HouseLevels.upgrade_cost(2), {"tablones": 6, "tejas": 8, "piedra": 2})
	assert_eq(HouseLevels.upgrade_cost(3), {"piedra": 10, "tejas": 10, "tablones": 4})
	assert_eq(HouseLevels.upgrade_seconds(2), 80.0)
	assert_eq(HouseLevels.upgrade_seconds(3), 120.0)
	assert_eq(HouseLevels.upgrade_cost(1), {}, "a la choza no se llega mejorando: se construye")
	assert_eq(HouseLevels.upgrade_seconds(1), 0.0)
	assert_eq(HouseLevels.upgrade_cost(4), {}, "a un nivel que no existe no se sube")
	assert_eq(HouseLevels.upgrade_cost(0), {})
	assert_eq(HouseLevels.upgrade_seconds(4), 0.0)
	assert_eq(HouseLevels.upgrade_seconds(-2), 0.0)

func test_el_costo_es_una_copia() -> void:
	var c := HouseLevels.upgrade_cost(2)
	c["piedra"] = 0
	c["tejas"] -= 8
	assert_eq(int(HouseLevels.LEVELS[2].pide.piedra), 2, "descontar lo entregado no toca LEVELS")
	assert_eq(HouseLevels.upgrade_cost(2), {"tablones": 6, "tejas": 8, "piedra": 2})
	var needs := HouseLevels.needs_for(2)
	needs[0]["texto"] = "otra cosa"
	needs.append({"clave": "x", "texto": "x"})
	assert_eq(HouseLevels.needs_for(2).size(), 3, "los requisitos también son copias")
	assert_eq(String(HouseLevels.needs_for(2)[0].texto), "Comida variada: 2 tipos en 3 días")

func test_los_requisitos_de_cada_nivel() -> void:
	var claves := func(level: int) -> Array: return HouseLevels.needs_for(level).map(func(n): return n.clave)
	assert_eq(claves.call(2), ["comida_variada", "lena", "ropa"])
	assert_eq(claves.call(3), ["comida_variada", "lena", "ropa", "pan", "zapatos"],
		"lo del 2 más pan y zapatos, con UNA sola comida variada")
	assert_eq(HouseLevels.needs_for(1), [], "la choza no pide nada: se construye")
	assert_eq(HouseLevels.needs_for(0), [])
	assert_eq(HouseLevels.needs_for(9), [])
	var textos := func(level: int) -> Array: return HouseLevels.needs_for(level).map(func(n): return n.texto)
	assert_eq(textos.call(2), ["Comida variada: 2 tipos en 3 días", "Leña todos los días", "Ropa de lino o abrigo para los adultos"])
	assert_eq(textos.call(3)[0], "Comida variada: 3 tipos en 3 días", "al 3 la variedad sube a 3 tipos")
	assert_eq(textos.call(3)[3], "Pan en los últimos 3 días")
	assert_eq(textos.call(3)[4], "Zapatos para los adultos")

# ── Al nivel 2 ─────────────────────────────────────────────────────────────

func test_al_2_con_todo_cubierto() -> void:
	var r := HouseLevels.check(_choza_lista(), 2)
	assert_true(r.puede)
	assert_eq(r.cumple, ["comida_variada", "lena", "ropa"])
	assert_eq(r.falta, [])
	_completo(r, 2)

func test_al_2_sin_comida_variada() -> void:
	var h := _choza_lista()
	h.comidas = {"galleta": 0.5}
	var r := HouseLevels.check(h, 2)
	assert_false(r.puede)
	assert_eq(r.falta, ["falta comida variada: 1 de 2 tipos en 3 días"])
	assert_eq(r.cumple, ["lena", "ropa"])
	_completo(r, 2)
	h.comidas = {}
	assert_eq(HouseLevels.check(h, 2).falta, ["falta comida variada: 0 de 2 tipos en 3 días"])
	h.erase("comidas")
	assert_eq(HouseLevels.check(h, 2).falta, ["falta comida variada: 0 de 2 tipos en 3 días"], "sin la clave, no comieron nada")

func test_al_2_la_ventana_de_3_dias() -> void:
	var h := _choza_lista()
	h.comidas = {"galleta": 0.0, "pescado": 2.9}
	assert_true(HouseLevels.check(h, 2).puede, "hace 2,9 días todavía cuenta")
	h.comidas = {"galleta": 0.0, "pescado": 3.0}
	assert_eq(HouseLevels.check(h, 2).falta, ["falta comida variada: 1 de 2 tipos en 3 días"], "hace 3 días ya no")
	h.comidas = {"galleta": 0.0, "pescado": 15}
	assert_false(HouseLevels.check(h, 2).puede, "hace dos semanas, tampoco (entero)")
	h.comidas = {"galleta": 0, "pescado": 1}
	assert_true(HouseLevels.check(h, 2).puede, "los días pueden venir enteros")

func test_las_comidas_que_no_valen() -> void:
	assert_eq(HouseLevels.eaten_kinds({"queso": -0.01, "pescado": 1.0}), ["pescado", "queso"],
		"un negativo (el reloj corrido) es recién comido")
	assert_eq(HouseLevels.eaten_kinds({"queso": "ayer", "pescado": null, "nabo": NAN, "habas": INF, "carne": -INF}), [],
		"lo que no es un número finito no cuenta")
	var h := _choza_lista()
	h.comidas = "galleta y pescado"
	assert_eq(HouseLevels.check(h, 2).falta, ["falta comida variada: 0 de 2 tipos en 3 días"], "unas comidas que no son un diccionario no cuentan")

func test_al_2_sin_lena() -> void:
	var h := _choza_lista()
	h.dias_sin_lena_3d = 1
	var r := HouseLevels.check(h, 2)
	assert_false(r.puede)
	assert_eq(r.falta, ["falta leña: 1 día sin leña en los últimos 3"])
	assert_eq(r.cumple, ["comida_variada", "ropa"])
	h.dias_sin_lena_3d = 2
	assert_eq(HouseLevels.check(h, 2).falta, ["falta leña: 2 días sin leña en los últimos 3"])
	h.dias_sin_lena_3d = 7
	assert_eq(HouseLevels.check(h, 2).falta, ["falta leña: 3 días sin leña en los últimos 3"], "más de 3 se dice como 3")
	h.erase("dias_sin_lena_3d")
	assert_eq(HouseLevels.check(h, 2).falta, ["falta leña: 3 días sin leña en los últimos 3"], "sin la clave, no cumple")
	h.dias_sin_lena_3d = "nunca"
	assert_false(HouseLevels.check(h, 2).puede, "un texto tampoco")
	h.dias_sin_lena_3d = -2
	assert_true(HouseLevels.check(h, 2).puede, "un negativo se recorta a 0")

func test_al_2_sin_ropa() -> void:
	var h := _choza_lista()
	h.con_ropa = 2
	var r := HouseLevels.check(h, 2)
	assert_false(r.puede)
	assert_eq(r.falta, ["falta ropa: 2 de 4 adultos con ropa"])
	assert_eq(r.cumple, ["comida_variada", "lena"])
	h.adultos = 1
	h.con_ropa = 0
	assert_eq(HouseLevels.check(h, 2).falta, ["falta ropa: 0 de 1 adulto con ropa"], "en singular")
	h.adultos = 3
	h.con_ropa = 9
	assert_true(HouseLevels.check(h, 2).puede, "más que los adultos se recorta: alcanza")
	h.con_ropa = -1
	assert_eq(HouseLevels.check(h, 2).falta, ["falta ropa: 0 de 3 adultos con ropa"])
	h.erase("con_ropa")
	assert_eq(HouseLevels.check(h, 2).falta, ["falta ropa: 0 de 3 adultos con ropa"], "sin la clave, nadie")

func test_al_2_sin_adultos() -> void:
	var h := _choza_lista()
	h.adultos = 0
	h.con_ropa = 0
	var r := HouseLevels.check(h, 2)
	assert_false(r.puede, "una casa vacía o solo con chicos no sube")
	assert_eq(r.falta, ["falta ropa: no vive ningún adulto"], "sin '0 de 0'")
	_completo(r, 2)
	h.erase("adultos")
	assert_eq(HouseLevels.check(h, 2).falta, ["falta ropa: no vive ningún adulto"], "sin la clave, tampoco")
	h.adultos = -3
	h.con_ropa = 2
	assert_eq(HouseLevels.check(h, 2).falta, ["falta ropa: no vive ningún adulto"])

func test_al_2_varias_cosas_en_el_orden_de_la_carta() -> void:
	var r := HouseLevels.check({"nivel": 1, "comidas": {}, "dias_sin_lena_3d": 3, "adultos": 2, "con_ropa": 1}, 2)
	assert_false(r.puede)
	assert_eq(r.cumple, [])
	assert_eq(r.falta, ["falta comida variada: 0 de 2 tipos en 3 días", "falta leña: 3 días sin leña en los últimos 3",
		"falta ropa: 1 de 2 adultos con ropa"])
	_completo(r, 2)

func test_al_2_no_pide_zapatos_ni_pan() -> void:
	var h := _choza_lista()
	h.con_zapatos = 0
	h.comidas = {"queso": 1.0, "manzanas": 1.5}
	assert_true(HouseLevels.check(h, 2).puede, "zapatos y pan son del nivel 3")

func test_una_foto_vacia_no_sube() -> void:
	var r := HouseLevels.check({}, 2)
	assert_false(r.puede, "sin datos, nada se cumple: el nivel por defecto es 1")
	assert_eq(r.cumple, [])
	assert_eq((r.falta as Array).size(), 3)
	_completo(r, 2)

# ── Al nivel 3 ─────────────────────────────────────────────────────────────

func test_al_3_con_todo_cubierto() -> void:
	var r := HouseLevels.check(_casa_lista(), 3)
	assert_true(r.puede)
	assert_eq(r.cumple, ["comida_variada", "lena", "ropa", "pan", "zapatos"])
	assert_eq(r.falta, [])
	_completo(r, 3)

func test_al_3_dos_tipos_no_alcanzan() -> void:
	var h := _casa_lista()
	h.comidas = {"galleta": 0.5, "pan": 1.0}
	var r := HouseLevels.check(h, 3)
	assert_false(r.puede)
	assert_eq(r.falta, ["falta comida variada: 2 de 3 tipos en 3 días"], "el pan cuenta como un tipo, pero son 2 de 3")
	assert_true("pan" in r.cumple)
	_completo(r, 3)

func test_al_3_sin_pan() -> void:
	var h := _casa_lista()
	h.comidas = {"galleta": 0.5, "pescado": 2.0, "queso": 1.0}
	var r := HouseLevels.check(h, 3)
	assert_eq(r.falta, ["falta pan: no comieron pan en 3 días"], "con 3 tipos, solo falta el pan")
	assert_eq(r.cumple, ["comida_variada", "lena", "ropa", "zapatos"])
	h.comidas = {"galleta": 0.5, "pescado": 2.0, "queso": 1.0, "pan": 3.5}
	assert_eq(HouseLevels.check(h, 3).falta, ["falta pan: no comieron pan en 3 días"], "pan de hace 3,5 días no cuenta")

func test_al_3_sin_zapatos() -> void:
	var h := _casa_lista()
	h.con_zapatos = 3
	var r := HouseLevels.check(h, 3)
	assert_false(r.puede)
	assert_eq(r.falta, ["faltan zapatos: 3 de 4 adultos con zapatos"])
	h.adultos = 1
	h.con_ropa = 1
	h.con_zapatos = 0
	assert_eq(HouseLevels.check(h, 3).falta, ["faltan zapatos: 0 de 1 adulto con zapatos"])
	h.erase("con_zapatos")
	assert_eq(HouseLevels.check(h, 3).falta, ["faltan zapatos: 0 de 1 adulto con zapatos"], "sin la clave, nadie")

func test_al_3_sigue_pidiendo_lo_del_2() -> void:
	var h := _casa_lista()
	h.dias_sin_lena_3d = 1
	h.con_ropa = 3
	var r := HouseLevels.check(h, 3)
	assert_eq(r.falta, ["falta leña: 1 día sin leña en los últimos 3", "falta ropa: 3 de 4 adultos con ropa"])
	assert_eq(r.cumple, ["comida_variada", "pan", "zapatos"])
	_completo(r, 3)

func test_al_3_sin_adultos() -> void:
	var h := _casa_lista()
	h.adultos = 0
	var r := HouseLevels.check(h, 3)
	assert_false(r.puede)
	assert_eq(r.falta, ["falta ropa: no vive ningún adulto", "faltan zapatos: no vive ningún adulto"])
	_completo(r, 3)

# ── De a un nivel ──────────────────────────────────────────────────────────

func test_solo_se_sube_de_a_uno() -> void:
	var r := HouseLevels.check(_casa_lista(), 2)
	assert_false(r.puede, "ya es casa")
	assert_eq(r.falta, ["ya es casa"])
	assert_eq(r.cumple, [], "sin mirar los requisitos")
	var lista := _choza_lista()
	lista.con_zapatos = 4
	lista.comidas = {"galleta": 0.5, "pescado": 2.0, "pan": 1.0}
	r = HouseLevels.check(lista, 3)
	assert_false(r.puede, "de choza a piedra no se saltea, aunque tenga todo")
	assert_eq(r.falta, ["primero tiene que ser casa"])
	assert_eq(HouseLevels.check(lista, 1).falta, ["ya es choza"], "bajar tampoco")
	var piedra := _casa_lista()
	piedra.nivel = 3
	assert_eq(HouseLevels.check(piedra, 3).falta, ["ya es casa de piedra"])
	assert_eq(HouseLevels.check(piedra, 4).falta, ["no existe el nivel 4"], "después de la de piedra no hay nada")

func test_niveles_fuera_de_rango() -> void:
	assert_eq(HouseLevels.check(_choza_lista(), 0).falta, ["no existe el nivel 0"])
	assert_eq(HouseLevels.check(_choza_lista(), -1).falta, ["no existe el nivel -1"])
	var rota := _choza_lista()
	rota.nivel = 7
	var r := HouseLevels.check(rota, 2)
	assert_false(r.puede)
	assert_eq(r.falta, ["la casa tiene un nivel que no existe (7)"])
	rota.nivel = "dos"
	assert_true(HouseLevels.check(rota, 2).puede, "un nivel que no es número se toma como la choza")
	rota.nivel = 1.0
	assert_true(HouseLevels.check(rota, 2).puede, "un float redondo vale (lo que trae un JSON)")
	# Lo de la casa se lleva al nivel más cercano: una familia nunca se queda sin camas.
	assert_eq(HouseLevels.beds(0), 4)
	assert_eq(HouseLevels.beds(-5), 4)
	assert_eq(HouseLevels.beds(9), 8)
	assert_eq(HouseLevels.pantry(0), 12)
	assert_eq(HouseLevels.pantry(4), 20)
	assert_eq(HouseLevels.warmth(4), 4.0)
	assert_eq(HouseLevels.warmth(-1), 0.0)
	assert_eq(HouseLevels.model(0), "choza")
	assert_eq(HouseLevels.model(4), "casa_piedra")
	assert_eq(HouseLevels.title(0), "Choza")
	assert_eq(HouseLevels.title(4), "Casa de piedra")
