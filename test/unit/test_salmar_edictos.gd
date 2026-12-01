extends GutTest
## Edictos del Consejo (EdictSystem): raciones, jornada larga, toque de queda y fiesta.

func _gasto(r: String, comidas: int) -> int:
	var total := 0
	for i in range(1, comidas + 1):
		total += EdictSystem.meal_units(r, i)
	return total

func test_raciones_gastan_25_por_ciento_menos_o_mas() -> void:
	assert_eq(_gasto("normales", 40), 40, "una unidad por comida")
	assert_eq(_gasto("escasas", 40), 30, "una de cada cuatro no se cobra")
	assert_eq(_gasto("abundantes", 40), 50, "una de cada cuatro se cobra doble")
	assert_eq(EdictSystem.meal_units("cualquiera", 3), 1, "un valor raro cobra lo normal")

func test_jornada_larga_y_toque_de_queda() -> void:
	assert_eq(EdictSystem.work_end_for(18.0, false, false), 18.0, "sin edictos, igual")
	assert_eq(EdictSystem.work_end_for(18.0, true, false), 19.0, "una hora más")
	assert_eq(EdictSystem.work_end_for(20.0, false, true), 17.0, "el noctámbulo también vuelve a las 17")
	assert_eq(EdictSystem.work_end_for(16.0, false, true), 16.0, "el madrugador ya terminaba antes")
	assert_eq(EdictSystem.work_end_for(18.0, true, true), 17.0, "con los dos, manda el toque de queda")

func test_leva() -> void:
	assert_eq(EdictSystem.work_end_for(18.0, false, false, true), 17.0, "una hora de instrucción")
	assert_eq(EdictSystem.work_end_for(18.0, true, false, true), 18.0, "jornada larga y leva se compensan")
	assert_eq(EdictSystem.mood_buffs_for("normales", false, false, true), {"edicto_leva": -3.0})
	assert_false(EdictSystem.can_lift_levy(5, 5), "recién firmada")
	assert_false(EdictSystem.can_lift_levy(5, 32), "un día antes del año")
	assert_true(EdictSystem.can_lift_levy(5, 33), "al año se puede levantar")
	var prev = EdictSystem.current
	EdictSystem.current = null
	assert_eq(EdictSystem.militia_slot_mult_now(), 1, "sin edictos, los lugares de siempre")
	EdictSystem.current = prev

func test_fiebre_con_toque_de_queda() -> void:
	assert_eq(EdictSystem.fever_mult_for(false), 1.0)
	assert_eq(EdictSystem.fever_mult_for(true), 0.25)

func test_animo_por_edicto() -> void:
	assert_eq(EdictSystem.mood_buffs_for("normales", false, false), {}, "sin edictos, nada")
	var b := EdictSystem.mood_buffs_for("escasas", true, true)
	assert_eq(b.get("edicto_raciones_escasas"), -8.0)
	assert_eq(b.get("edicto_jornada_larga"), -4.0)
	assert_eq(b.get("edicto_toque_de_queda"), -3.0)
	assert_eq(EdictSystem.mood_buffs_for("abundantes", false, false), {"edicto_raciones_abundantes": 6.0})

func test_un_edicto_levantado_deja_de_pesar() -> void:
	var buffs := [
		{"name": "edicto_raciones_escasas", "amount": -8.0, "timer": 100.0},
		{"name": "edicto_jornada_larga", "amount": -4.0, "timer": 100.0},
		{"name": "favorite_food", "amount": 8.0, "timer": 30.0},
	]
	var keep := EdictSystem.mood_buffs_for("abundantes", true, false)
	var out := EdictSystem.strip_stale(buffs, keep)
	var names: Array = out.map(func(b): return b.name)
	assert_false("edicto_raciones_escasas" in names, "las raciones cambiaron")
	assert_true("edicto_jornada_larga" in names, "la jornada sigue")
	assert_true("favorite_food" in names, "los buffs que no son de edictos no se tocan")

func test_fiesta_solo_en_otono_y_una_vez_por_ano() -> void:
	assert_true(EdictSystem.can_celebrate(2, 0, -1), "otoño del primer año")
	assert_false(EdictSystem.can_celebrate(1, 0, -1), "en verano no")
	assert_false(EdictSystem.can_celebrate(2, 0, 0), "ya se hizo este año")
	assert_true(EdictSystem.can_celebrate(2, 1, 0), "al año siguiente sí")

func test_sin_sistema_todo_como_antes() -> void:
	var prev = EdictSystem.current
	EdictSystem.current = null
	assert_eq(EdictSystem.meal_units_now(), 1)
	assert_eq(EdictSystem.work_end_now(18.0), 18.0)
	assert_eq(EdictSystem.fever_mult_now(), 1.0)
	EdictSystem.current = prev

func test_guardado() -> void:
	var e := EdictSystem.new()
	e.rations = "escasas"
	e.long_day = true
	e.festival_year = 2
	e.levy = true
	e.levy_day = 9
	var d := e.serialize()
	var f := EdictSystem.new()
	f.deserialize(d)
	assert_eq(f.rations, "escasas")
	assert_true(f.long_day)
	assert_false(f.curfew)
	assert_eq(f.festival_year, 2)
	assert_true(f.levy)
	assert_eq(f.levy_day, 9)
	f.deserialize({})
	assert_eq(f.rations, "normales", "una partida vieja arranca sin edictos")
	e.free()
	f.free()
