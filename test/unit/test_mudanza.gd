extends GutTest
## El paso 10c (docs/ALDEANOS.md 5.10): vivir cerca del trabajo. El de la salina lejos se muda a la
## choza que tiene al lado; el peón no se va a vivir lejos del campamento; de casa en casa solo si
## ahorra camino de verdad, y cambiando con otro si entre los dos ahorran; nadie va y viene; el que
## está adentro se muda al salir; el puesto va para el que vive cerca; el que vive aparte no va a la
## plaza y espera en su casa.

const CAMP := Vector3(0, 0, 0)
const TENTS := [Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(-10, 0, 0)]
const NEAR_CAMP := Vector3(20, 0, -20)    ## la choza del campamento (su puerta, a ~26 m del centro)
const SALT_AT := Vector3(250, 0, 0)       ## la salina, en la costa lejos
const NEAR_SALT := Vector3(240, 0, 15)    ## la choza de al lado de la salina (su puerta, a ~21 m)

func _adult(pp: People, at: Vector3, name: String = "") -> Person:
	var p := pp.add(Person.new())
	p.born = Person.born_for(30.0, Clock.day)
	p.position = at
	p.name = name if name != "" else "Persona%d" % p.id
	p.needs = {"saciedad": 100.0, "hidratacion": 100.0, "descanso": 100.0, "calor": 100.0}
	return p

func _built(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	s.get_site(id).estado = "lista"
	return id

func _residents(pp: People, hut: int) -> Array:
	return pp.all().filter(func(p): return p.home == hut)

# ── De la carpa a la casa ─────────────────────────────────────────────────────

## Los de la salina, a la choza de al lado; los peones, a la del campamento; los que no entran y a
## los que la choza lejos les queda a medio día, siguen en la carpa.
func test_de_la_carpa_a_la_casa_mas_cerca_de_su_lugar() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h1 := _built(s, "choza", NEAR_CAMP)
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	for i in 6: _adult(pp, CAMP)
	var a := _adult(pp, CAMP, "Zoila Mar")
	var b := _adult(pp, CAMP, "Ciriaco Sal")
	a.job = salt
	b.job = salt
	var ch := Homes.plan(pp.all(), s, CAMP, TENTS)
	assert_eq(a.home, h2, "la salinera, a la choza de al lado de la salina")
	assert_eq(b.home, h2)
	assert_eq(_residents(pp, h1).size(), 4, "cuatro peones a la choza del campamento")
	assert_eq(_residents(pp, h2).size(), 2, "a la choza de la salina no va ningún peón: les quedaría a medio día")
	assert_eq(ch.size(), 6)
	for c in ch: assert_eq(int(c[1]), -1, "todos venían de las carpas")
	assert_eq(pp.all().filter(func(p): return p.home < 0).size(), 2, "dos siguen en la carpa")

## Con una sola choza, lejos: el peón no se muda (le sumaría más de HOME_REACH m), el salinero sí.
func test_el_peon_no_se_va_a_vivir_lejos() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	for i in 3: _adult(pp, CAMP)
	var w := _adult(pp, CAMP)
	w.job = salt
	Homes.plan(pp.all(), s, CAMP, TENTS)
	assert_eq(_residents(pp, h2), [w])

## Un chico o un anciano sin puesto cuenta desde el campamento, como el peón.
func test_el_lugar_de_todos_los_dias() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var pp := People.new()
	var p := _adult(pp, CAMP)
	assert_eq(Homes.anchor(p, s, CAMP), CAMP, "sin puesto, el campamento")
	p.job = salt
	assert_eq(Homes.anchor(p, s, CAMP), SALT_AT, "con puesto, su edificio")
	s.get_site(salt).estado = "obra"
	assert_eq(Homes.anchor(p, s, CAMP), CAMP, "un puesto sin terminar no cuenta")
	assert_eq(Homes.tent_for(p, []), Vector3.INF)

# ── De casa en casa ──────────────────────────────────────────────────────────

## Vive en el campamento y trabaja en la salina: se muda a la cama libre de al lado. El leñador, a
## quien la otra casa le ahorra poco, no se mueve.
func test_de_casa_en_casa_si_ahorra_camino() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var lodge := _built(s, "lenador", Vector3(40, 0, -20))
	var h1 := _built(s, "choza", NEAR_CAMP)
	var h2 := _built(s, "choza", NEAR_SALT)
	var h3 := _built(s, "choza", Vector3(45, 0, -30))   # a 8 m del leñador: le ahorra 12 m, no vale
	var pp := People.new()
	var w := _adult(pp, CAMP, "Zoila")
	w.job = salt
	w.home = h1
	var l := _adult(pp, CAMP, "Lope")
	l.job = lodge
	l.home = h1
	var ch := Homes.plan(pp.all(), s, CAMP, TENTS)
	assert_eq(ch, [[w.id, h1, h2]])
	assert_eq(w.home, h2)
	assert_eq(l.home, h1, "doce metros no valen una mudanza")
	assert_eq(_residents(pp, h3).size(), 0)

## Las dos casas llenas: el salinero que vive en el campamento cambia con un peón que vive al lado
## de la salina (los dos ahorran medio día). Los peones entre ellos no cambian: no ganan nada.
func test_cambian_de_casa_si_entre_los_dos_ahorran() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h1 := _built(s, "choza", NEAR_CAMP)
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	var w := _adult(pp, CAMP, "Zoila")
	w.job = salt
	w.home = h1
	for i in 3: _adult(pp, CAMP).home = h1
	for i in 4: _adult(pp, SALT_AT).home = h2
	var ch := Homes.plan(pp.all(), s, CAMP, TENTS)
	assert_eq(ch.size(), 2, "un cambio: dos mudanzas")
	assert_eq(w.home, h2)
	assert_eq(_residents(pp, h1).size(), 4, "las casas siguen con cuatro")
	assert_eq(_residents(pp, h2).size(), 4)
	assert_eq(Homes.plan(pp.all(), s, CAMP, TENTS), [], "y ahí queda: nadie va y viene")

## De una casa a una carpa, nunca: el peón que vive lejos se queda en su casa si no hay otra cama.
func test_nunca_de_una_casa_a_la_carpa() -> void:
	var s := Sites.new()
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	var p := _adult(pp, CAMP)
	p.home = h2
	assert_eq(Homes.plan(pp.all(), s, CAMP, TENTS), [])
	assert_eq(p.home, h2)

## El que está adentro de su casa (durmiendo) se muda al salir; el que duerme en la carpa sí se muda
## al terminarse una casa, y sigue abrigado como en la carpa hasta que se despierta.
func test_el_que_esta_adentro_se_muda_al_salir() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h1 := _built(s, "choza", NEAR_CAMP)
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	var w := _adult(pp, Sites.door_of(s.get_site(h1)), "Zoila")
	w.job = salt
	w.home = h1
	w.plan = [Plan.sleep("duerme")]
	var sim := PeopleSim.new()
	sim.setup(pp, null, RID(), CAMP)
	sim.sites = s
	sim.tents = TENTS.duplicate()
	add_child_autofree(sim)
	assert_eq(sim.rehouse(), [], "durmiendo en su casa no se muda")
	w.plan = []
	assert_eq(sim.rehouse(), [[w.id, h1, h2]], "despierto, sí")
	# El que duerme al raso, en su manta (8-dic: sin carpas)
	var q := _adult(pp, CAMP, "Lope")
	q.position = Homes.tent_for(q, TENTS)   # en el campamento
	var nap := Plan.sleep("duerme al raso, sobre su manta")
	nap["raso"] = true
	q.plan = [nap]
	var ch := sim.rehouse()
	assert_eq(ch, [[q.id, -1, h1]], "de la carpa a la casa, aunque duerma")
	sim.air_c = 0.0
	assert_almost_eq(sim.felt_of(q), Climate.felt(0.0, "carpa", {}, q.traits, false) + Climate.BLANKETS_C, 0.01, "sigue al raso, en su manta, hasta despertarse")
	q.position = Sites.door_of(s.get_site(h1))
	q.plan = [Plan.sleep("duerme en su casa")]   # ya se levantó y se acostó en la casa nueva
	assert_almost_eq(sim.felt_of(q), Climate.felt(0.0, "casa_fria", {}, q.traits, false) + Climate.BLANKETS_C, 0.01, "en su casa (sin leña), la casa")

# ── El puesto para el vecino ──────────────────────────────────────────────────

## Un puesto en la salina: va el que VIVE al lado, aunque ahora esté en el campamento, y no el que
## está parado más cerca.
func test_el_puesto_va_para_el_que_vive_cerca() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h2 := _built(s, "choza", NEAR_SALT)
	s.set_cupo(salt, 1)
	var pp := People.new()
	var a := _adult(pp, CAMP, "A")
	var b := _adult(pp, Vector3(1, 0, 0), "B")
	b.home = h2
	var c := _adult(pp, Vector3(120, 0, 0), "C")
	Jobs.assign(pp.all(), s, float(Clock.day))
	assert_eq(b.job, salt, "el vecino")
	assert_eq(a.job, -1)
	assert_eq(c.job, -1)
	assert_eq(Jobs.base_of(b, s), Sites.door_of(s.get_site(h2)))
	assert_eq(Jobs.base_of(c, s), c.position, "sin casa, desde donde está")

# ── El que vive aparte ───────────────────────────────────────────────────────

func _ctx(p: Person, s: Sites, hour: float) -> Dictionary:
	var home := Homes.home_of(p, s)
	return {"hour": hour, "camp": CAMP, "from": p.position, "sites": s, "day": Clock.day, "home": home,
		"tent": Sites.door_of(home) if not home.is_empty() else Homes.tent_for(p, TENTS), "bed": "su choza"}

## Sin nada que hacer, espera en su casa y no en el campamento; al atardecer no va a la plaza. El
## vecino del campamento sí.
func test_el_que_vive_aparte_espera_en_su_casa_y_no_va_a_la_plaza() -> void:
	var s := Sites.new()
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	var far := _adult(pp, NEAR_SALT + Vector3(5, 0, 5))
	far.home = h2
	var d := Decider.choose(far, _ctx(far, s, 10.0))
	assert_eq(d.why[0][0], "casa")
	assert_false(d.why.any(func(e): return e[0] == "campamento"))
	assert_eq(d.plan.map(func(x): return x.k), ["ir", "esperar"])
	var to := Plan.target(d.plan[0])
	assert_lt(Vector2(to.x - NEAR_SALT.x, to.y - NEAR_SALT.z).length(), 8.0, "espera en la puerta de su casa")
	assert_string_contains(Plan.describe(d.plan[1]), "su choza")
	var ev := Decider.choose(far, _ctx(far, s, 18.0))
	assert_false(ev.why.any(func(e): return e[0] == "plaza"), "al atardecer no va a la plaza: llegaría de noche")
	var near := _adult(pp, CAMP + Vector3(3, 0, 0))
	var en := Decider.choose(near, _ctx(near, s, 18.0))
	assert_true(en.why.any(func(e): return e[0] == "plaza"), "el de la carpa sí")
	assert_eq(Decider.choose(near, _ctx(near, s, 10.0)).why[0][0], "campamento")
	assert_true(Decider.lives_apart(Sites.door_of(s.get_site(h2)), CAMP))
	assert_false(Decider.lives_apart(TENTS[0], CAMP))
	assert_false(Decider.lives_apart(Vector3.INF, CAMP))

# ── Lo que se dice ──────────────────────────────────────────────────────────

func test_los_avisos_y_la_carta() -> void:
	var s := Sites.new()
	var salt := _built(s, "salina", SALT_AT)
	var h1 := _built(s, "choza", NEAR_CAMP)
	var h2 := _built(s, "choza", NEAR_SALT)
	var pp := People.new()
	var a := _adult(pp, CAMP, "Zoila Mar")
	var b := _adult(pp, CAMP, "Ciriaco Sal")
	a.job = salt
	b.job = salt
	var lines := Homes.news(Homes.plan(pp.all(), s, CAMP, TENTS), pp, s, CAMP, TENTS)
	assert_eq(lines.size(), 1)
	assert_eq(lines[0], "Se mudan a la choza: Zoila y Ciriaco, cerca de su puesto en la salina.")
	assert_string_contains(Homes.where_text(a, s, CAMP), "Vive en la choza, a 2")
	assert_string_contains(Homes.where_text(a, s, CAMP), "m de su puesto.")
	var c := _adult(pp, CAMP, "Lope")
	assert_eq(Homes.where_text(c, s, CAMP), "Duerme al raso, sobre su manta, en el campamento.")
	c.home = h1
	assert_string_contains(Homes.where_text(c, s, CAMP), "del campamento.")
	# De casa en casa: cuánto le ahorra
	a.home = h1
	c.home = -1
	var ch := Homes.plan([a], s, CAMP, TENTS)
	var moved := Homes.news(ch, pp, s, CAMP, TENTS)
	assert_eq(moved.size(), 1)
	assert_string_contains(moved[0], "Zoila se muda a otra choza, cerca de la salina: le ahorra unos 2")
	var one := Homes.news([[c.id, -1, h1]], pp, s, CAMP, TENTS)
	assert_eq(one[0], "Se muda a la choza: Lope.")
