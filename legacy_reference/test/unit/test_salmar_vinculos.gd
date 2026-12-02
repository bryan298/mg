extends GutTest
## Parejas y peleas (Bonds).

func _p(name: String, gender: String, age: float, mother: String = "", partner: String = "") -> Dictionary:
	return {"name": name, "gender": gender, "age": age, "mother": mother, "partner": partner}

func test_quien_puede_juntarse() -> void:
	assert_true(Bonds.can_pair(_p("Ana", "female", 25), _p("Bruno", "male", 27)))
	assert_false(Bonds.can_pair(_p("Ana", "female", 25), _p("Eva", "female", 27)), "esta versión: hombre y mujer")
	assert_false(Bonds.can_pair(_p("Ana", "female", 25), _p("Bruno", "male", 12)), "un chico no")
	assert_false(Bonds.can_pair(_p("Ana", "female", 25, "", "Ciro"), _p("Bruno", "male", 27)), "ya tiene pareja")
	assert_false(Bonds.can_pair(_p("Ana", "female", 40), _p("Bruno", "male", 20, "Ana")), "madre e hijo")
	assert_false(Bonds.can_pair(_p("Ana", "female", 20, "Lía"), _p("Bruno", "male", 22, "Lía")), "hermanos")

func test_clave_de_una_pelea() -> void:
	assert_eq(Bonds.key("Bruno", "Ana"), "Ana|Bruno")
	assert_eq(Bonds.key("Ana", "Bruno"), "Ana|Bruno", "el orden no importa")

func test_las_peleas_se_pasan() -> void:
	var r := {"Ana|Bruno": 20}
	assert_true(Bonds.is_rival(r, "Bruno", "Ana", 20))
	assert_false(Bonds.is_rival(r, "Bruno", "Ana", 21), "a las dos semanas se les pasa")
	assert_false(Bonds.is_rival(r, "Ana", "Ciro", 10))

func test_de_mal_animo_se_pelea_mas() -> void:
	assert_true(Bonds.quarrel_chance(30.0, 80.0) > Bonds.quarrel_chance(70.0, 80.0))

func test_la_pareja_es_familia_en_el_duelo() -> void:
	var gente := [{"name": "Bruno", "mother": "", "home": 2, "partner": "Ana"}, {"name": "Ciro", "mother": "", "home": 3, "partner": ""}]
	var kin := Mourning.kin_of({"name": "Ana", "mother": "", "home": 1, "partner": "Bruno"}, gente)
	assert_eq(kin, ["Bruno"] as Array[String], "aunque no vivan en la misma casa")

func test_sin_sistema_como_antes() -> void:
	var prev = Bonds.current
	Bonds.current = null
	assert_eq(Bonds.partner_of("Ana"), "")
	assert_eq(Bonds.rivals_of("Ana"), [])
	Bonds.current = prev

func test_guardado() -> void:
	var b := Bonds.new()
	b.partners = {"Ana": "Bruno", "Bruno": "Ana"}
	b.rivals = {"Ciro|Dora": 30}
	var b2 := Bonds.new()
	b2.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))
	assert_eq(b2.partners.get("Ana"), "Bruno")
	assert_eq(b2.rivals.get("Ciro|Dora"), 30)
	b.free()
	b2.free()
