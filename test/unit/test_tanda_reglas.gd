extends GutTest
## Las reglas de la tanda del 10-dic (decisiones del usuario después de jugar): elegir qué hace un taller de dos o más
## recetas, el que espera en su puesto ayuda como peón todo el año, la pesca se agota y los talleres no se llevan lo que
## esperan las obras.

func _adult(pp: People, at: Vector3) -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, 2)
	p.position = at
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

## Una pila de cada cosa cerca de `center`, todas vacías salvo lo que se pide.
func _stocks(center: Vector3, fill: Dictionary) -> Stocks:
	var piles: Array = []
	var k := 0
	for kind in PeopleBalance.FOODS.keys() + PeopleBalance.ITEMS.keys():
		var c := center + Vector3(6.0, 0.0, -6.0 + k * 2.0)
		piles.append({"tipo": kind, "uso": c + Vector3(-1.5, 0, 0), "xf": Transform3D(Basis(), c)})
		k += 1
	var st := Stocks.new()
	st.setup(piles)
	for i in st.piles.size():
		st.piles[i].n = int(fill.get(st.piles[i].tipo, 0))
		st.piles[i].inicial = int(st.piles[i].n)
	return st

func _taller(s: Sites, st: Stocks, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	for e in Sites.yard_piles(s.get_site(id)): st.add_pile(e[0], e[1], e[2], id, e[3])
	return id

func _ctx(p: Person, st: Stocks, s: Sites, id: int) -> Dictionary:
	return {"hour": 10.0, "camp": Vector3.ZERO, "from": p.position, "stocks": st, "sites": s, "day": 2, "air": 15.0, "job": s.get_site(id)}

func _round_trip(s: Sites) -> Sites:
	var back := Sites.new()
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": s.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	return back

## 1. El jugador elige qué hace el taller de dos recetas (o automático); el Decider hace solo esa, y se guarda.
func test_el_taller_hace_la_receta_elegida() -> void:
	assert_eq(Crafts.choices("ahumadero"), ["carne_ahumada", "pescado_ahumado"])
	assert_eq(Crafts.choices("arqueria"), ["flechas", "arco"])
	assert_eq(Crafts.choices("corral_cabras"), ["leche", "queso"], "el corral de cabras: la leche sola o el queso")
	assert_eq(Crafts.choices("molino"), [], "con una sola receta no hay qué elegir")
	var st := _stocks(Vector3.ZERO, {"carne": 8, "leña": 10})
	var s := Sites.new()
	var id := _taller(s, st, "ahumadero", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	# Automático, con carne: ahuma carne
	var d := Decider.choose(p, _ctx(p, st, s, id))
	assert_eq(d.why[0][0], "oficio")
	assert_eq(st.piles[d.reserve].tipo, "leña", "primero la leña del fogón")
	# Elegido el pescado: no toca la carne aunque haya; espera el pescado
	s.set_recipe(id, "pescado_ahumado")
	assert_eq(String(s.get_site(id).get("receta", "")), "pescado_ahumado")
	var w := Decider.choose(p, _ctx(p, st, s, id))
	assert_eq(w.why[0][0], "puesto", "con carne y sin pescado, espera: hace solo lo elegido")
	assert_true("no hay pescado fresco" in String(w.plan[-1].que), String(w.plan[-1].que))
	# Se guarda en la partida; lo que no es de ese taller no se acepta
	assert_eq(String(_round_trip(s).get_site(id).get("receta", "")), "pescado_ahumado", "la receta elegida se guarda")
	s.set_recipe(id, "queso")
	assert_eq(String(s.get_site(id).get("receta", "")), "pescado_ahumado", "el ahumadero no hace queso")
	s.set_recipe(id, "")
	assert_false(s.get_site(id).has("receta"), "automático otra vez")
	assert_false(_round_trip(s).get_site(id).has("receta"), "y así se guarda")
	# El corral de cabras con la leche: no hace queso y la leche no se guarda para un queso
	var pen := {"tipo": "corral_cabras", "receta": "leche"}
	assert_eq(Crafts.chosen(pen), [], "solo ordeña")
	assert_eq(Livestock.recipe_floor("corral_cabras", "leche", "leche"), 0, "la leche queda libre")
	assert_eq(Livestock.recipe_floor("corral_cabras", "leche", "queso"), int(Crafts.recipe("corral_cabras").n_de), "con el queso, el piso de siempre")
	assert_eq(Crafts.chosen({"tipo": "ahumadero", "receta": "arco"}), Crafts.recipes("ahumadero"), "algo que no es suyo: automático")
	# La ficha: un botón por receta más "Automático"; el elegido queda apretado
	var flat := TerrainData.new(110, 2.0)
	for i in flat.heights.size(): flat.heights[i] = 0.0
	var world := Node3D.new()
	add_child_autofree(world)
	var card := SiteCard.new()
	add_child_autofree(card)
	card.setup(s, flat, world)
	card.stocks = st
	card.people = pp
	card.select(id)
	var row: Node = card.find_child("Receta", true, false)
	assert_true(row != null and row.visible, "el ahumadero muestra qué hace")
	var fish_btn: Button = card.find_child("Receta_pescado_ahumado", true, false)
	var auto_btn: Button = card.find_child("Receta_auto", true, false)
	assert_true(fish_btn != null and auto_btn != null, "los botones de la carne, del pescado y automático")
	assert_true(auto_btn.button_pressed, "sin elegir: automático")
	fish_btn.pressed.emit()
	assert_eq(String(s.get_site(id).get("receta", "")), "pescado_ahumado", "el botón elige")
	assert_eq(SiteCard.recipe_choice_text(""), "Automático")

## 2. El que espera en su puesto porque le falta lo que pide (o su pila está llena) ayuda como peón todo el año; el parado
## por su meta, no. Y lo de peón no le gana a la leña con frío ni a comer, que a esperar sí le ganan.
func test_el_que_espera_insumo_ayuda_como_peon_todo_el_año() -> void:
	var st := _stocks(Vector3.ZERO, {"madera": 10})
	var s := Sites.new()
	var id := _taller(s, st, "molino", Vector3(20, 0, 0))   # sin grano
	var obra := s.place("choza", Vector3(30, 0, 10))
	assert_gt(s.missing(obra, "madera"), 0)
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var d := Decider.choose(p, _ctx(p, st, s, id))
	assert_eq(GameClock.season_of(2), 0, "en primavera")
	assert_eq(d.why[0][0], "acarrear", "sin grano, lleva madera a la choza: %s" % str(d.why))
	# Parado por su meta: espera como siempre
	s.get_site(id)["parado"] = true
	var w := Decider.choose(p, _ctx(p, st, s, id))
	assert_eq(w.why[0][0], "puesto", "el parado por su meta no ayuda fuera del invierno")
	# La cuenta del puntaje: acarrear (0,56) y construir (0,57) le ganaban a la leña con frío (3 atados, −3 °C)
	var wood := Decider.firewood_score(3.0, -3.0)
	assert_almost_eq(wood, 0.5575, 0.001)
	var sc := {"puesto": Decider.JOB_IDLE_SCORE, "acarrear": Decider.HAUL_SCORE, "construir": Decider.BUILD_SCORE, "abastecer": wood}
	Decider.helper_below_needs(sc)
	assert_lt(float(sc.acarrear), wood, "la leña con frío le gana a acarrear")
	assert_lt(float(sc.construir), wood, "y a construir")
	assert_gt(float(sc.acarrear), Decider.JOB_IDLE_SCORE, "pero acarrear le sigue ganando a esperar")
	var hungry := {"puesto": Decider.JOB_IDLE_SCORE, "construir": Decider.BUILD_SCORE, "comer": 0.5}
	Decider.helper_below_needs(hungry)
	assert_lt(float(hungry.construir), 0.5, "comer le gana (a esperar también le ganaba)")
	var fed := {"puesto": Decider.JOB_IDLE_SCORE, "construir": Decider.BUILD_SCORE, "comer": 0.3}
	Decider.helper_below_needs(fed)
	assert_eq(float(fed.construir), Decider.BUILD_SCORE, "lo que no le ganaba a esperar no cambia nada")

## 3. La pesca se agota en el lugar: cada pesca resta lo que da, se repone de a poco y en cero no se pesca. Se guarda.
func test_la_pesca_se_agota_y_se_repone() -> void:
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "mar"}])
	assert_eq(h.fish_left(0, 10.0), PeopleBalance.FISH_STOCK, "lleno")
	var total := 0
	for i in 10:
		h.rested.clear()   # sin el descanso de 3 h: se pesca seguido, a la misma hora
		var got := h.take(0, 1, 2, true, 10.0)
		if got.is_empty(): break
		total += int(got.n)
	assert_eq(total, int(PeopleBalance.FISH_STOCK), "sacó los %d y nada más" % int(PeopleBalance.FISH_STOCK))
	h.rested.clear()
	assert_false(h.ready(0, 2, 10.0), "en cero no se pesca")
	assert_eq(h.why_none(Vector3.ZERO, 5.0, "pesca", 2, 10.0), "agotado")
	var hut := {"tipo": "pescador", "pos": Vector3.ZERO}
	assert_eq(Decider.zone_why(h, hut, Sites.BUILDINGS.pescador, 2, 10.0), "los peces de su zona se acabaron por un tiempo")
	var one := 24.0 / PeopleBalance.FISH_REGEN_DAY   # las horas en que vuelve uno
	assert_false(h.ready(0, 2, 10.0 + one - 0.1))
	assert_true(h.ready(0, 2, 10.0 + one + 0.1), "vuelve de a poco")
	assert_almost_eq(h.fish_left(0, 10.0 + 24.0 * 100.0), PeopleBalance.FISH_STOCK, 0.001, "y no pasa del tope")
	# Se guarda
	var back := Harvest.new()
	back.build({})
	back.add_fishing([{"pos": Vector3(0, 0, 0), "mira": Vector3(3, 0, 0), "agua": "mar"}])
	back.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"c": h.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.c)
	assert_false(back.ready(0, 2, 10.5), "lo pescado se guarda")
	assert_almost_eq(back.fish_left(0, 10.0 + one), 1.0, 0.01)

## 4. El taller no se lleva lo que esperan las obras: el aserradero con la madera que le falta a la choza espera (y ayuda
## a llevarla); lo que sobra, sí lo asierra.
func test_el_taller_no_se_lleva_lo_de_las_obras() -> void:
	var s := Sites.new()
	var obra := s.place("choza", Vector3(30, 0, 10))
	var need := s.missing(obra, "madera")
	assert_gt(need, 0)
	var st := _stocks(Vector3.ZERO, {"madera": need})
	var id := _taller(s, st, "aserradero", Vector3(20, 0, 0))
	var pp := People.new()
	var p := _adult(pp, Vector3(18, 0, 2))
	p.job = id
	var c := Decider.craft_try(Crafts.recipe("aserradero"), s.get_site(id), st, Callable(), s)
	assert_eq(String(c.why), Decider.works_why("madera"), "la madera que hay la espera la choza")
	assert_eq(Decider.works_left(st, s, "madera"), 0)
	var d := Decider.choose(p, _ctx(p, st, s, id))
	assert_ne(d.why[0][0], "oficio", "no asierra la madera de la choza")
	assert_eq(d.why[0][0], "acarrear", "se la lleva a la choza: %s" % str(d.why))
	# Con madera de más, asierra la que sobra
	for i in st.piles.size(): if st.piles[i].tipo == "madera": st.piles[i].n = need + 2
	var e := Decider.choose(p, _ctx(p, st, s, id))
	assert_eq(e.why[0][0], "oficio", "lo que sobra es del taller")
	assert_eq(st.piles[e.reserve].tipo, "madera")

## El revisor (10-dic): la reserva no cuenta la obra que nadie va a abastecer (bloqueada o junto a lobos), como next_haul:
## si no, el aserradero quedaba parado mientras hubiera lobos junto a la choza.
func test_la_reserva_no_cuenta_la_obra_bloqueada() -> void:
	var s := Sites.new()
	var obra := s.place("choza", Vector3(30, 0, 10))
	var need := s.missing(obra, "madera")
	var st := _stocks(Vector3.ZERO, {"madera": need})
	var id := _taller(s, st, "aserradero", Vector3(20, 0, 0))
	assert_eq(Decider.works_need(s, "madera", 10.0), need, "abierta, cuenta")
	s.mark_unreachable(obra, 50.0)
	assert_eq(Decider.works_need(s, "madera", 10.0), 0, "bloqueada, no")
	assert_eq(String(Decider.craft_try(Crafts.recipe("aserradero"), s.get_site(id), st, Callable(), s, 10.0).why), "", "y el aserradero asierra")
	var near_wolves := func(q: Vector3) -> bool: return q.distance_to(Vector3(30, 0, 10)) < 5.0
	assert_eq(Decider.works_need(s, "madera", -1.0, near_wolves), 0, "junto a lobos, tampoco")

## El revisor (10-dic): con los peces de su zona agotados, el pescador ayuda como peón mientras se reponen.
func test_con_la_pesca_agotada_el_pescador_ayuda() -> void:
	var s := Sites.new()
	var hut := s.place("pescador", Vector3(0, 0, 0))
	s.get_site(hut).estado = "lista"
	var obra := s.place("choza", Vector3(10, 0, 10))
	var st := _stocks(Vector3.ZERO, {"madera": s.missing(obra, "madera")})
	for e in Sites.yard_piles(s.get_site(hut)): st.add_pile(e[0], e[1], e[2], hut, e[3])
	var h := Harvest.new()
	h.build({})
	h.add_fishing([{"pos": Vector3(6, 0, 0), "mira": Vector3(9, 0, 0), "agua": "mar"}])
	for i in 10:
		h.rested.clear()
		if h.take(0, 99, 2, true, 10.0).is_empty(): break
	h.rested.clear()
	assert_eq(h.why_none(Sites.zone_center(s.get_site(hut)), float(Sites.BUILDINGS.pescador.zona), "pesca", 2, 10.0), "agotado")
	var pp := People.new()
	var p := _adult(pp, Vector3(2, 0, 2))
	p.job = hut
	var ctx := _ctx(p, st, s, hut)
	ctx["harvest"] = h
	ctx["now"] = 10.0
	var d := Decider.choose(p, ctx)
	assert_true(d.why[0][0] in ["acarrear", "construir"], "ayuda con la choza en vez de esperar: %s" % str(d.why.slice(0, 3)))
