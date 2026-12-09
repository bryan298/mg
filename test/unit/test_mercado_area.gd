extends GutTest
## El mercado por área (7-dic, pedido del usuario: "como Manor Lords… la gente es creativa y hace mercados rectangulares,
## triangulares, etc."; Marketplace): la forma libre, los puestos que entran enteros en filas que se miran, la cerca
## con su entrada.

func _v(x: float, z: float) -> Vector3:
	return Vector3(x, 0.0, z)

func _all_inside(poly: Array, sl: Array) -> bool:
	return sl.all(func(s): return Marketplace.fits(poly, s[0], s[1]))

func test_la_forma() -> void:
	var rect := [_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)]
	assert_almost_eq(Marketplace.area(rect), 312.0, 0.01)
	assert_eq(Marketplace.shape_why(rect), "")
	assert_eq(Marketplace.shape_why([_v(0, 0), _v(10, 0)]), "faltan puntos (por lo menos tres)")
	assert_eq(Marketplace.shape_why([_v(0, 0), _v(10, 0), _v(0, 10), _v(10, 10)]), "el borde se cruza", "un moño no")
	assert_eq(Marketplace.shape_why([_v(0, 0), _v(5, 0), _v(0, 5)]), "muy chico")
	assert_true(Marketplace.inside(rect, _v(13, 6)))
	assert_false(Marketplace.inside(rect, _v(27, 6)))
	var ele := [_v(0, 0), _v(20, 0), _v(20, 8), _v(8, 8), _v(8, 20), _v(0, 20)]   # una L (cóncava)
	assert_false(Marketplace.inside(ele, _v(14, 14)), "el rincón de afuera de la L")
	assert_true(Marketplace.inside(ele, _v(4, 14)))

## Un rectángulo: dos filas que se miran a lo largo del lado largo; uno más largo, más puestos.
func test_un_rectangulo() -> void:
	var rect := [_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)]
	var sl := Marketplace.slots(rect)
	assert_gte(sl.size(), 10, "26 × 12: dos filas de cinco o seis")
	assert_true(_all_inside(rect, sl), "todos enteros adentro")
	var faces := {}
	for s in sl: faces[str((s[1] as Vector3).snapped(Vector3.ONE * 0.01))] = true
	assert_eq(faces.size(), 2, "dos frentes: las filas se miran")
	assert_gt(Marketplace.slots([_v(0, 0), _v(40, 0), _v(40, 12), _v(0, 12)]).size(), sl.size(), "más largo, más puestos")
	assert_gt(Marketplace.slots([_v(0, 0), _v(26, 0), _v(26, 24), _v(0, 24)]).size(), sl.size(), "más ancho, más filas")

## Un triángulo y una L: entran los que caben enteros, ninguno se sale.
func test_formas_creativas() -> void:
	var tri := [_v(0, 0), _v(30, 0), _v(15, 24)]
	var st := Marketplace.slots(tri)
	assert_gt(st.size(), 3, "un triángulo grande tiene puestos")
	assert_true(_all_inside(tri, st))
	var ele := [_v(0, 0), _v(24, 0), _v(24, 10), _v(10, 10), _v(10, 24), _v(0, 24)]
	var se := Marketplace.slots(ele)
	assert_gt(se.size(), 4)
	assert_true(_all_inside(ele, se), "ninguno en el rincón de afuera de la L")
	assert_eq(Marketplace.slots([_v(0, 0), _v(10, 0), _v(0, 10), _v(10, 10)]), [], "una forma que no sirve, ninguno")

func test_la_cerca_y_lo_que_pide() -> void:
	var rect := [_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)]
	var f := Marketplace.fence(rect)
	assert_eq(f.size(), 8, "los cuatro lados, cada uno con su entrada en el medio")
	assert_almost_eq(Walls.length_of(f[0][1], f[1][0]), 3.0, 0.01, "una entrada de 3 m")
	assert_eq(Marketplace.cost(rect, 10), {"madera": 19 + 40}, "76 m de borde: 19; diez puestos: 40")
	assert_almost_eq(Marketplace.mean_dist(rect, [_v(13, 6), _v(13, 22)]), 5.0, 0.01, "adentro cuenta 0; la otra, a 10 m del borde")

## La obra: su forma, lo que pide por los puestos que entran, cada puesto una caja en la malla (los pasillos libres),
## el borde para lo que no se pisa, y guardar y cargar.
func test_la_obra_del_mercado() -> void:
	var s := Sites.new()
	var tri := [_v(0, 0), _v(30, 0), _v(15, 24)]
	var id := s.place_market(tri)
	var m := s.get_site(id)
	var n := Marketplace.slots(tri).size()
	assert_eq(int(m.puestos_n), n)
	assert_eq(Sites.pide_of(m), Marketplace.cost(tri, n))
	assert_eq(Sites.fence_obstacles(m).size(), n, "cada puesto, una caja")
	assert_lt(Sites.edge_dist(m, _v(15, 8)), 0.0, "adentro: negativo")
	assert_almost_eq(Sites.edge_dist(m, _v(15, -3)), 3.0, 0.01, "afuera: desde el borde")
	var back := Sites.new()
	back.load_state(s.save_state())
	var b := back.get_site(id)
	assert_eq(str(b.puntos), str(m.puntos), "la forma se guarda")
	assert_eq(int(b.puestos_n), n)

## Los rubros (5.51): según lo que hay en la aldea; sin pescado, no hay puesto de pescado; juntos por rubro.
func test_los_rubros() -> void:
	var all := {"verduras": 50, "pescado": 20, "lena": 30, "panos": 5}
	var r := Marketplace.assign_rubros(12, all)
	assert_eq(r, Marketplace.assign_rubros(12, all.duplicate()), "con lo mismo, el mismo reparto")
	assert_eq(r.size(), 12)
	assert_eq(r.count("verduras"), 5, "40 % de 12, redondeado")
	assert_eq(r.count("lena"), 3)
	assert_gte(r.count("pescado"), 2)
	assert_gte(r.count("panos"), 1)
	var no_fish := Marketplace.assign_rubros(8, {"verduras": 10, "lena": 10})
	assert_false(no_fish.has("pescado"), "sin pescado en la aldea, ningún puesto de pescado")
	assert_false(no_fish.has("panos"))
	assert_eq(no_fish.size(), 8)
	assert_eq(Marketplace.assign_rubros(3, {}), ["verduras", "verduras", "verduras"], "sin nada, verduras")
	assert_eq(Marketplace.assign_rubros(2, all).size(), 2, "con menos lugares que rubros, igual entran todos los lugares")
	var grouped := Marketplace.assign_rubros(10, all)
	var changes := 0
	for i in range(1, grouped.size()): if grouped[i] != grouped[i - 1]: changes += 1
	assert_eq(changes, 3, "cuatro rubros, juntos: tres cambios")
	assert_true(Marketplace.food_of_rubro("pescado_ahumado", "pescado"))
	assert_false(Marketplace.food_of_rubro("pan", "pescado"))
	assert_true(Marketplace.food_of_rubro("pan", "verduras"))

# ── La lógica (5.51) ──────────────────────────────────────────────────────────

func _stocks_with(piles: Array) -> Stocks:   # [[tipo, x, z, n], …]
	var list: Array = []
	for e in piles: list.append({"tipo": e[0], "uso": _v(float(e[1]) - 1.5, float(e[2])), "xf": Transform3D(Basis(), _v(float(e[1]), float(e[2])))})
	var st := Stocks.new()
	st.setup(list)
	for i in piles.size():
		st.piles[i].n = int(piles[i][3])
		st.piles[i].inicial = int(piles[i][3])
	return st

func _market(s: Sites, rubros: Array) -> Array:
	var id := s.place_market([_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)])
	var m := s.get_site(id)
	m.estado = "lista"
	return [id, s.open_market(id, rubros)]

func _stall(s: Sites, r: Array, rubro: String) -> Dictionary:   # el primero de ese rubro (abren intercalados, no en el orden de los lugares)
	for x in s.stalls_of_market(int(r[0])): if String(x.rubro) == rubro: return x
	return {}

func test_abre_sus_puestos() -> void:
	var s := Sites.new()
	var n := Marketplace.slots([_v(0, 0), _v(26, 0), _v(26, 12), _v(0, 12)]).size()
	var r := _market(s, Marketplace.assign_rubros(n, {"verduras": 9, "lena": 9}))
	var ids: Array = r[1]
	assert_eq(ids.size(), n, "un puesto por lugar")
	var st := s.get_site(ids[0])
	assert_eq(String(st.tipo), "puesto")
	assert_eq(String(st.estado), "lista")
	assert_eq(int(st.mercado_de), int(r[0]))
	assert_true(Market.is_stall(st))
	assert_eq(s.open_market(int(r[0]), []), [], "una sola vez")
	assert_eq(Sites.model_for(st), "puesto_" + String(st.rubro), "el modelo de su rubro")
	var back := Sites.new()
	back.load_state(s.save_state())
	assert_eq(String(back.get_site(ids[0]).rubro), String(st.rubro), "se guarda el rubro")
	assert_true(bool(back.get_site(int(r[0])).abierto))

func test_cada_rubro_trae_lo_suyo() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "pescado", "lena", "panos"])
	var ids: Array = r[1]
	var st := _stocks_with([["pescado", 40, 0, 30], ["nabo", 42, 0, 30], ["leña", 44, 0, 30], ["abrigo", 46, 0, 5]])
	var veg := _stall(s, r, "verduras")
	var fish := _stall(s, r, "pescado")
	var wood := _stall(s, r, "lena")
	assert_eq(String(Market.fill_job(veg, s, st, []).get("tipo", "")), "nabo", "el de verduras no trae pescado")
	assert_eq(String(Market.fill_job(fish, s, st, []).get("tipo", "")), "pescado", "el de pescado, pescado")
	assert_eq(String(Market.fill_job(wood, s, st, []).get("tipo", "")), "leña")
	assert_eq(int(Market.caps(wood).comida), 0, "el de leña no guarda comida")
	assert_eq(Market.supply(st, s), {"verduras": 24, "pescado": 24, "lena": 24, "panos": 5}, "lo que se puede sacar: la comida y la leña dejan 6 en la pila")

func test_el_de_panos_llena_sus_pilas() -> void:
	var s := Sites.new()
	var r := _market(s, ["panos", "panos"])
	var panos: Array = s.stalls_of_market(int(r[0])).filter(func(x): return String(x.rubro) == "panos")   # abren intercalados por rubro: no van en el orden de los lugares
	assert_eq(panos.size(), 2)
	var a: Dictionary = panos[0]
	var b: Dictionary = panos[1]
	var st := _stocks_with([["abrigo", 60, 0, 4]])
	for stall in [a, b]:
		for e in Sites.yard_piles(stall): st.add_pile(e[0], e[1], e[2], int(stall.id), e[3], Market.CLOTHES_CAP)
	assert_eq(Market.clothes_piles(a, st).size(), 3, "abrigos, túnicas y zapatos")
	var job := Market.clothes_job(a, s, st)
	assert_eq(String(job.get("tipo", "")), "abrigo")
	assert_eq(int(job.pila), 0, "de la pila de afuera")
	st.piles[0].n = 0
	st.piles[int(Market.clothes_piles(b, st).abrigo)].n = 3
	assert_true(Market.clothes_job(a, s, st).is_empty(), "no le saca al otro puesto")

## Sin rango, como Manor Lords (el usuario, 8-dic): llega a toda la aldea.
func test_llega_a_toda_la_aldea() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "lena"])
	var veg := _stall(s, r, "verduras")
	var near := s.place("choza", _v(13, 30))
	var far := s.place("choza", _v(13, 160))   # a ~150 m del borde
	for h in [near, far]: s.get_site(h).estado = "lista"
	assert_true(Market.reaches(s, veg, Sites.door_of(s.get_site(far))), "la lejana también")
	assert_eq(Market.homes_of(veg, s).size(), 2)
	s.store_food(int(veg.id), "nabo", 12)
	assert_true(Market.covers(s, s.get_site(far), "comida"), "le cubre la comida a la lejana")
	assert_false(Market.covers(s, s.get_site(near), "leña"), "la leña no: el de leña está vacío")

## Los puestos del área no tienen costo propio: su madera la pagó el área (si no, la cuenta de troncos sumaba de más).
func test_los_puestos_no_cuestan_aparte() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras"])
	assert_eq(Sites.pide_of(s.get_site(r[1][0])), {}, "sin costo propio")
	var back := Sites.new()
	back.load_state(s.save_state())
	assert_eq(Sites.pide_of(back.get_site(r[1][0])), {}, "y tampoco al cargar")

## Los mercados chicos (el revisor: el "por lo menos uno" se contaba dos veces).
func test_rubros_en_mercados_chicos() -> void:
	var all := {"verduras": 9, "pescado": 9, "lena": 9, "panos": 9}
	var six := Marketplace.assign_rubros(6, all)
	assert_eq([six.count("verduras"), six.count("pescado"), six.count("lena"), six.count("panos")], [2, 1, 2, 1])
	var four := Marketplace.assign_rubros(4, {"verduras": 9, "pescado": 9, "lena": 9})
	assert_eq([four.count("verduras"), four.count("pescado"), four.count("lena")], [2, 1, 1])
	for n in range(1, 9): assert_eq(Marketplace.assign_rubros(n, all).size(), n)

## El reacomodo (el revisor: con una foto de medianoche no cambiaba nunca, y un rubro que no había al abrir no aparecía).
func test_el_reacomodo() -> void:
	var st := func(id, r, vacio, ocioso, cambia := ""): return {"id": id, "rubro": r, "vacio": vacio, "ocioso": ocioso, "cambia_a": cambia}
	var sup := {"verduras": 30, "lena": 30, "pescado": 30}
	var out := Marketplace.rebalance([st.call(1, "verduras", false, 0), st.call(2, "verduras", false, 0), st.call(3, "verduras", true, 20), st.call(4, "lena", false, 0)], sup)
	assert_true(out.has([3, "pescado"]), "el ocioso y vacío va al que falta: %s" % str(out))
	out = Marketplace.rebalance([st.call(1, "verduras", false, 0), st.call(2, "verduras", false, 0), st.call(3, "verduras", false, 0), st.call(4, "lena", false, 0)], sup)
	assert_true(out.any(func(x): return String(x[1]) == "→pescado"), "nadie ocioso: uno de verduras deja de traer para pasar a pescado: %s" % str(out))
	out = Marketplace.rebalance([st.call(1, "verduras", true, 0, "pescado"), st.call(2, "lena", false, 0)], sup)
	assert_true(out.has([1, "pescado"]), "el que iba a cambiar, vacío, cambia")
	out = Marketplace.rebalance([st.call(1, "verduras", false, 3), st.call(2, "lena", false, 2)], {"verduras": 9, "lena": 9})
	assert_eq(out, [], "con lo que hay bien repartido, nada")

## Lo que cuenta para repartir los rubros (el revisor): lo que ya está en los puestos también, y la pila con lo justo no.
func test_lo_que_hay_cuenta_los_puestos() -> void:
	var s := Sites.new()
	var r := _market(s, ["panos", "verduras", "lena"])
	var a := _stall(s, r, "panos")
	var st := _stocks_with([["abrigo", 60, 0, 0], ["nabo", 42, 0, 6]])
	for e in Sites.yard_piles(a): st.add_pile(e[0], e[1], e[2], int(a.id), e[3], Market.CLOTHES_CAP)
	st.piles[int(Market.clothes_piles(a, st).abrigo)].n = 5
	s.store_food(int(_stall(s, r, "verduras").id), "nabo", 7)
	s.store_fuel(int(_stall(s, r, "lena").id), "leña", 4)
	var sup := Market.supply(st, s)
	assert_eq(int(sup.panos), 5, "la ropa del puesto de paños: el rubro no queda en cero porque se la llevó toda")
	assert_eq(int(sup.verduras), 7, "la pila con 6 no da nada; lo del mostrador, sí")
	assert_eq(int(sup.lena), 4)

## Las pilas de un puesto no reciben lo que deja cualquiera (el revisor): las llena su mercader; y la cerrada, nada.
func test_las_pilas_del_puesto_no_reciben() -> void:
	var st := _stocks_with([["ropa", 40, 0, 0]])
	var stall_pile := st.add_pile("ropa", Transform3D(Basis(), _v(2, 0)), _v(2, 1), 77, true, Market.CLOTHES_CAP)
	st.drop_skip = func(owner: int) -> bool: return owner == 77
	assert_eq(st.drop_pile("ropa", _v(2, 0)), 0, "la de afuera, aunque la del puesto quede más cerca")
	assert_true(st.deposit_at(stall_pile, "ropa", 2), "el mercader sí deja en la suya")
	assert_eq(int(st.piles[stall_pile].n), 2)
	st.piles[stall_pile].n = 0
	st.piles[stall_pile]["cerrada"] = true
	assert_true(st.deposit_at(stall_pile, "ropa", 3), "el que la traía a un puesto que cambió de rubro: va a otra pila")
	assert_eq(int(st.piles[stall_pile].n), 0, "la cerrada no recibe")
	assert_eq(int(st.piles[0].n), 3, "nada se pierde")

## El que deja de traer para cambiar y no se vacía vuelve a lo suyo; para cambiar se elige el que menos tiene (el revisor).
func test_el_reacomodo_no_se_traba() -> void:
	var st := func(id, r, stock, cambia := "", espera := 0): return {"id": id, "rubro": r, "stock": stock, "vacio": stock <= 0, "ocioso": 0, "cambia_a": cambia, "espera": espera}
	var sup := {"verduras": 30, "lena": 30, "pescado": 30}
	var out := Marketplace.rebalance([st.call(1, "verduras", 5, "pescado", 1), st.call(2, "lena", 3)], sup)
	assert_false(out.any(func(x): return int(x[0]) == 1), "un día esperando: sigue esperando")
	out = Marketplace.rebalance([st.call(1, "verduras", 5, "pescado", Marketplace.CHANGE_WAIT_DAYS), st.call(2, "lena", 3)], sup)
	assert_true(out.has([1, Marketplace.GIVE_UP]), "pasaron los días y no se vació: vuelve a lo suyo: %s" % str(out))
	out = Marketplace.rebalance([st.call(1, "verduras", 9), st.call(2, "verduras", 2), st.call(3, "verduras", 7), st.call(4, "lena", 4)], sup)
	assert_true(out.has([2, "→pescado"]), "deja de traer el que menos tiene: %s" % str(out))

## Cada casa, de cada cosa, del puesto más cerca que la tenga (el revisor): el de al lado con solo agua no le quita la comida.
func test_el_mas_cerca_que_lo_tenga() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "verduras"])
	var house := s.get_site(s.place("choza", _v(-18, 6)))   # sobre el eje de la fila: un puesto le queda más cerca que el otro
	house.estado = "lista"
	var both: Array = s.stalls_of_market(int(r[0])).filter(func(x): return String(x.rubro) == "verduras")
	var door := Sites.door_of(house)
	both.sort_custom(func(a, b): return Vector2(a.pos.x - door.x, a.pos.z - door.z).length() < Vector2(b.pos.x - door.x, b.pos.z - door.z).length())
	var near: Dictionary = both[0]
	var far: Dictionary = both[1]
	assert_gt(Vector2(far.pos.x - door.x, far.pos.z - door.z).length() - Vector2(near.pos.x - door.x, near.pos.z - door.z).length(), 0.5, "uno más cerca que el otro")
	s.store_water(int(near.id), 4)
	s.store_food(int(far.id), "nabo", 12)
	var job := Market.delivery_job(far, s)
	assert_eq(String(job.get("que", "")), "comida", "el de más lejos le lleva la comida: %s" % str(job))
	s.store_food(int(near.id), "nabo", 12)
	assert_true(Market.delivery_job(far, s).is_empty(), "con comida en el de al lado, va el de al lado")

## Lo del reacomodo sobrevive a guardar y cargar (el revisor).
func test_el_reacomodo_se_guarda() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "lena"])
	var veg := _stall(s, r, "verduras")
	veg["cambia_a"] = "pescado"
	veg["cambia_dia"] = 12
	veg["ocioso"] = 7
	veg["no_cambia_hasta"] = 15
	var back := Sites.new()
	back.load_state(s.save_state())
	var b := back.get_site(int(veg.id))
	assert_eq(String(b.get("cambia_a", "")), "pescado")
	assert_eq(int(b.get("cambia_dia", -1)), 12)
	assert_eq(int(b.get("ocioso", 0)), 7)
	assert_eq(int(b.get("no_cambia_hasta", -1)), 15)
	assert_false(back.get_site(int(_stall(s, r, "lena").id)).has("cambia_a"), "el que no iba a cambiar, tampoco al cargar")

## El orden del reparto (como Manor Lords): primero la casa que se quedó sin nada, después la más cerca.
func test_la_mas_cerca_primero() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras"])
	var veg := _stall(s, r, "verduras")
	var near := s.get_site(s.place("choza", _v(13, 30)))
	var far := s.get_site(s.place("choza", _v(13, 110)))
	for h in [near, far]: h.estado = "lista"
	s.store_food(int(veg.id), "nabo", 40)
	s.store_food(int(near.id), "nabo", 1)
	assert_eq(int(Market.delivery_job(veg, s).get("casa", -1)), int(far.id), "la lejana se quedó sin nada: va primero")
	s.store_food(int(far.id), "nabo", 1)
	assert_eq(int(Market.delivery_job(veg, s).get("casa", -1)), int(near.id), "las dos con poco: la más cerca")
	assert_false(MarketTool.tip_text(4, 6, "").contains("alcance"), "el cartel no habla de alcance: no tiene")

## El puesto lleno sin casas con gente dice por qué no reparte, no "lleno".
func test_sin_casas_dice_por_que() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "lena"])
	var veg := _stall(s, r, "verduras")
	s.store_food(int(veg.id), "nabo", 40)
	var st := _stocks_with([["nabo", 42, 0, 30]])
	assert_string_contains(Market.wait_why(veg, s, st, []), "no hay casas con gente")
	var house := s.get_site(s.place("choza", _v(13, 90)))
	house.estado = "lista"
	assert_false(Market.wait_why(veg, s, st, []).contains("no hay casas"), "con una casa, aunque lejos, el motivo de siempre")

## Sin rango, la casa espera al mercader del área solo mientras le quede la mitad de su marca (el asesor): si no, las
## lejanas, que el mercader atiende últimas, se quedaban cerca de cero.
func test_la_casa_no_espera_con_poco() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras"])
	var veg := _stall(s, r, "verduras")
	var house := s.get_site(s.place("choza", _v(13, 120)))
	house.estado = "lista"
	s.store_food(int(veg.id), "nabo", 20)
	assert_true(Market.covers(s, house, "comida", -1.0, 4.0, 8.0), "con la mitad de la marca, lo espera")
	assert_false(Market.covers(s, house, "comida", -1.0, 3.0, 8.0), "con menos, va ella")
	assert_true(Market.covers(s, house, "comida"), "sin decir cuánto tiene, como antes")

## El reacomodo no elige para cambiar al que descansa de un cambio abandonado ni al que no tiene mercader con mercadería
## (no se vaciaría nunca: el asesor).
func test_el_reacomodo_elige_uno_que_se_vacie() -> void:
	var st := func(id, r, stock, gente := true, descansa := false): return {"id": id, "rubro": r, "stock": stock, "vacio": stock <= 0, "ocioso": 0, "cambia_a": "", "espera": 0, "con_gente": gente, "descansa": descansa}
	var sup := {"verduras": 30, "lena": 30, "pescado": 30}
	var out := Marketplace.rebalance([st.call(1, "verduras", 1, false), st.call(2, "verduras", 2, true, true), st.call(3, "verduras", 9), st.call(4, "lena", 4)], sup)
	assert_true(out.has([3, "→pescado"]), "ni el sin mercader ni el que descansa: %s" % str(out))
	out = Marketplace.rebalance([st.call(1, "verduras", 0, false), st.call(2, "verduras", 5), st.call(3, "verduras", 9), st.call(4, "lena", 4)], sup)
	assert_true(out.has([1, "→pescado"]), "el sin mercader pero vacío, sí (cambia al toque): %s" % str(out))

## El que va a cambiar de rubro no cede casas: tiene que vaciarse (el revisor: si no era el más cerca de ninguna casa,
## no repartía y el cambio no se concretaba).
func test_el_que_cambia_no_cede() -> void:
	var s := Sites.new()
	var r := _market(s, ["verduras", "verduras"])
	var house := s.get_site(s.place("choza", _v(-18, 6)))
	house.estado = "lista"
	var both: Array = s.stalls_of_market(int(r[0])).filter(func(x): return String(x.rubro) == "verduras")
	var door := Sites.door_of(house)
	both.sort_custom(func(a, b): return Vector2(a.pos.x - door.x, a.pos.z - door.z).length() < Vector2(b.pos.x - door.x, b.pos.z - door.z).length())
	var near: Dictionary = both[0]
	var far: Dictionary = both[1]
	s.store_food(int(near.id), "nabo", 12)
	s.store_food(int(far.id), "nabo", 12)
	assert_true(Market.delivery_job(far, s).is_empty(), "el de lejos le cede la casa al de al lado")
	far["cambia_a"] = "pescado"
	assert_eq(String(Market.delivery_job(far, s).get("que", "")), "comida", "el que va a cambiar no cede: tiene que vaciarse")
	assert_false(Market.covers(null, house, "comida"), "sin obras, no cubre (el revisor)")

## La ropa que llegaba a la pila cerrada va a la abierta más cerca de ahí, nunca a la de otro puesto (el revisor).
func test_la_ropa_de_la_pila_cerrada() -> void:
	var st := _stocks_with([["ropa", 90, 0, 0], ["ropa", 12, 0, 0]])   # la primera, lejos; la segunda, cerca
	var other_stall := st.add_pile("ropa", Transform3D(Basis(), _v(10, 0)), _v(10, 1), 55, true, Market.CLOTHES_CAP)
	var closed := st.add_pile("ropa", Transform3D(Basis(), _v(9, 0)), _v(9, 1), 77, true, Market.CLOTHES_CAP)
	st.piles[closed]["cerrada"] = true
	st.drop_skip = func(owner: int) -> bool: return owner == 55 or owner == 77
	assert_true(st.deposit_at(closed, "ropa", 2))
	assert_eq(int(st.piles[1].n), 2, "a la abierta más cerca")
	assert_eq(int(st.piles[other_stall].n), 0, "no a la del otro puesto")
	assert_eq(int(st.piles[0].n), 0, "ni a la primera")
