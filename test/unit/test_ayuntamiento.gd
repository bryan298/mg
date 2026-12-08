extends GutTest
## El ayuntamiento (8-dic, pedido del usuario; docs/AYUNTAMIENTO.md): lo que desbloquea cada nivel, las torres, las
## casas, lo que pide subir y que todo lo que se construye esté en algún nivel.

func test_sin_ayuntamiento_solo_sobrevivir() -> void:
	for t in ["choza", "deposito", "recolectora", "lenador", "lenera", "pescador", "pozo", "fosa", "ayuntamiento"]:
		assert_true(TownHall.unlocked(t, 0), "%s, desde el principio" % t)
	for t in ["cazador", "granja", "molino", "mina_hierro", "torre_vigia"]:
		assert_false(TownHall.unlocked(t, 0), "%s pide el ayuntamiento" % t)
	assert_eq(TownHall.locked_text("cazador", 0), "Pide la casa comunal (el ayuntamiento).")
	assert_eq(TownHall.locked_text("molino", 1), "Pide el ayuntamiento de nivel 2 (salón del pueblo).")
	assert_eq(TownHall.locked_text("molino", 2), "")

func test_cada_nivel_desbloquea_y_nada_se_repite() -> void:
	var seen := {}
	for t in TownHall.BASE: seen[t] = 0
	for n in range(1, TownHall.MAX_LEVEL + 1):
		for t in TownHall.LEVELS[n].desbloquea:
			assert_false(seen.has(t), "%s en dos niveles" % t)
			seen[t] = n
			assert_eq(TownHall.level_needed(t), n)
	for o in BuildTool.OPTIONS:
		assert_true(seen.has(String(o[0])), "%s no está en ningún nivel" % o[0])

## Lo que pide un material se desbloquea donde ese material ya se puede hacer (las tejas, los tablones, los lingotes).
func test_los_materiales_vienen_antes() -> void:
	var maker := {"tablones": "aserradero", "tejas": "horno_tejas", "lingote": "horno_metales", "arcilla": "barrero"}
	for o in BuildTool.OPTIONS:
		var t := String(o[0])
		for k in Sites.BUILDINGS[t].pide:
			if maker.has(k): assert_lte(TownHall.level_needed(String(maker[k])), TownHall.level_needed(t), "%s pide %s antes de poder hacerse" % [t, k])
	for n in range(2, TownHall.MAX_LEVEL + 1):
		for k in TownHall.upgrade_cost(n):
			if maker.has(k): assert_lt(TownHall.level_needed(String(maker[k])), n, "el nivel %d pide %s" % [n, k])

func test_las_torres_y_las_casas() -> void:
	assert_eq(TownHall.towers_allowed(0), 0)
	for n in range(1, 6): assert_eq(TownHall.towers_allowed(n), n, "una torre por nivel")
	assert_string_contains(TownHall.locked_text("torre_vigia", 2, 2), "Ya hay 2 torres")
	assert_eq(TownHall.locked_text("torre_vigia", 2, 1), "")
	assert_eq(TownHall.house_level_allowed(0), 1)
	assert_eq(TownHall.house_level_allowed(3), 2, "la casa con el ayuntamiento de nivel 3")
	assert_eq(TownHall.house_level_allowed(4), 3, "la casa de piedra con el 4")
	assert_eq(TownHall.level_for_house(2), 3)
	assert_eq(TownHall.level_for_house(3), 4)

func test_lo_que_pide_subir() -> void:
	var town := {"casas_con_gente": 5, "pozo": true, "comidas": 2}
	assert_true(TownHall.can_upgrade(town, 2))
	town.comidas = 1
	assert_false(TownHall.can_upgrade(town, 2))
	var req := TownHall.requirements(town, 2)
	assert_eq(req.size(), 3)
	assert_false(bool(req[2][2]), "faltan comidas")
	var t4 := {"casas_por_nivel": {2: 4, 3: 2}, "ropa_y_lena": true}
	assert_true(TownHall.can_upgrade(t4, 4), "la de piedra cuenta también como de nivel 2")
	assert_false(TownHall.can_upgrade({}, 3), "sin foto, no")
	assert_eq(TownHall.upgrade_cost(1), {}, "el 1 es la obra")
	assert_eq(TownHall.upgrade_cost(2), {"tablones": 6, "piedra": 4, "madera": 4})
	assert_eq(TownHall.title(5), "Salón del concejo")

## La foto de la aldea que piden los niveles: las casas con gente, el pozo, la comida de 3 días, la ropa y la leña.
func test_la_foto_de_la_aldea() -> void:
	var s := Sites.new()
	var a := s.place("choza", Vector3(0, 0, 0))
	var b := s.place("choza", Vector3(20, 0, 0))
	var empty := s.place("choza", Vector3(40, 0, 0))
	for id in [a, b, empty]: s.get_site(id).estado = "lista"
	var pp := People.new()
	var p1 := Person.new()
	p1.born = -200.0
	p1.home = a
	pp.add(p1)
	var p2 := Person.new()
	p2.born = -200.0
	p2.home = b
	pp.add(p2)
	s.note_meal(a, "pan", 9.5)
	s.note_meal(b, "nabo", 9.8)
	var photo := s.town_photo(pp.all(), 3, 10.0)
	assert_eq(photo.casas_con_gente, 2, "la vacía no cuenta")
	assert_eq(photo.casas_por_nivel, {1: 2})
	assert_eq(photo.comidas, 2, "pan y nabo en la aldea")
	assert_true(photo.pan)
	assert_false(photo.pozo)
	assert_eq(photo.hierbas, 3)
	assert_false(photo.ropa_y_lena, "sin ropa")
	var w := s.place("pozo", Vector3(60, 0, 0))
	s.get_site(w).estado = "lista"
	assert_true(s.town_photo(pp.all(), 0, 10.0).pozo)
	assert_eq(s.town_photo(pp.all(), 0, 14.0).comidas, 0, "lo de hace más de 3 días ya no cuenta")

## La ficha (8-dic, panel 9): lo que cumple con ✓, lo que falta con ✗, las torres y el botón solo si se puede.
func test_la_ficha_del_ayuntamiento() -> void:
	var hall := {"id": 1, "tipo": TownHall.TIPO, "estado": "lista", "nivel": 1}
	var tx := SiteCard.town_text(hall, {"casas_con_gente": 5, "pozo": false, "comidas": 2}, 1)
	assert_eq(String(tx.titulo), "PARA SER SALÓN DEL PUEBLO")
	assert_eq(int(tx.siguiente), 2)
	assert_false(bool(tx.puede), "sin pozo, no")
	assert_string_contains(String(tx.lineas), "✗")
	assert_string_contains(String(tx.lineas), "✓")
	assert_eq(String(tx.torres), "Torres de vigía: 1 de 1")
	tx = SiteCard.town_text(hall, {"casas_con_gente": 5, "pozo": true, "comidas": 2}, 0)
	assert_true(bool(tx.puede), "con todo, se puede")
	hall["nivel"] = TownHall.MAX_LEVEL
	tx = SiteCard.town_text(hall, {}, 5)
	assert_eq(int(tx.siguiente), -1, "el último no crece")

## La casa comunal pide 2 chozas con gente (8-dic: primero la choza): sin ellas, el candado lo dice.
func test_la_casa_comunal_pide_chozas_con_gente() -> void:
	var s := Sites.new()
	var pp := People.new()
	s.town_people = func() -> Array: return pp.all()
	assert_eq(s.build_locked(TownHall.TIPO), "Pide 2 casas con gente (hay 0).")
	var homes: Array = []
	for k in 2:
		var h := s.place("choza", Vector3(20 + k * 12, 0, 0))
		s.get_site(h).estado = "lista"
		homes.append(h)
	assert_ne(s.build_locked(TownHall.TIPO), "", "terminadas pero vacías, todavía no")
	for h in homes:
		var p := pp.add(Person.new())
		p.born = Person.born_for(30.0, 10.0)
		p.home = h
	assert_eq(s.build_locked(TownHall.TIPO), "", "con gente en las dos, se puede")

## La mejora por el camino del juego: el material, el trabajo, el aviso, los desbloqueos y las torres; cancelar
## devuelve lo llevado; a medias se guarda y se carga.
func test_la_mejora_del_ayuntamiento_entera() -> void:
	var s := Sites.new()
	var id := s.place(TownHall.TIPO, Vector3(10, 0, 10))
	var hall := s.get_site(id)
	hall.estado = "lista"
	assert_ne(s.build_locked("molino"), "", "el molino pide el nivel 2")
	assert_true(s.start_town_upgrade(id))
	assert_false(s.start_town_upgrade(id), "una mejora por vez")
	var cost := TownHall.upgrade_cost(2)
	assert_false(s.supplied(id))
	var k0: String = cost.keys()[0]
	assert_true(s.reserve_haul(id, k0, 7, int(cost[k0])))
	assert_true(s.deliver(id, k0, int(cost[k0]), 7))
	var saved := s.save_state()   # a medias: con parte del material
	var back := Sites.new()
	back.load_state(saved)
	var bh := back.get_site(id)
	assert_true(bh.has("mejora"), "la mejora a medias se guarda")
	assert_eq(int(bh.mejora.nivel), 2)
	assert_eq(int(bh.mejora.llego.get(k0, 0)), int(cost[k0]), "con lo que ya le llevaron")
	var returned := back.cancel_upgrade(id)
	assert_eq(returned, {k0: int(cost[k0])}, "cancelar devuelve lo llevado")
	assert_eq(Sites.level_of(bh), 1)
	for k in cost:
		if k == k0: continue
		assert_true(s.reserve_haul(id, k, 7, int(cost[k])))
		assert_true(s.deliver(id, k, int(cost[k]), 7), "llega %s" % k)
	assert_true(s.supplied(id), "con todo el material, se levanta")
	var lvl := [0]
	s.upgraded.connect(func(_i: int, l: int): lvl[0] = l)
	assert_false(s.work(id, 10.0, 7), "a medias")
	assert_true(s.work(id, TownHall.upgrade_seconds(2), 7), "terminada")
	assert_eq(lvl[0], 2, "avisa que subió")
	assert_eq(s.town_level(), 2)
	assert_eq(Sites.model_for(hall), "ayuntamiento_2")
	assert_eq(s.build_locked("molino"), "", "el salón del pueblo deja el molino")
	assert_eq(TownHall.towers_allowed(s.town_level()), 2, "y dos torres")
	s.place("torre_vigia", Vector3(40, 0, 40))
	assert_eq(s.build_locked("torre_vigia"), "", "la segunda torre")
