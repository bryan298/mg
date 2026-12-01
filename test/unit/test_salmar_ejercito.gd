extends GutTest
## Ejército en compañías (SALMAR_GUERRA.md, fase 2): formación, flanco, moral, topes y equipo.

func test_formacion_cerrada_y_abierta() -> void:
	var cerrada := Army.formation_slots(6, "lanceros", "cerrada")
	assert_eq(cerrada.size(), 6)
	# Dos filas de tres: la primera en el estandarte (y=0), la segunda detrás.
	assert_eq(cerrada[0].y, 0.0)
	assert_eq(cerrada[3].y, 1.5)
	assert_almost_eq(cerrada[1].x, 0.0, 0.001, "centrada")
	var abierta := Army.formation_slots(6, "lanceros", "abierta")
	assert_gt(absf(abierta[0].x), absf(cerrada[0].x), "abierta se separa más")

func test_el_lugar_mira_hacia_donde_marcha() -> void:
	var b := Vector3(10, 0, 10)
	var frente := Army.slot_world(b, Vector2(0, -1), Vector2(0, 0))
	assert_eq(frente, b, "la primera fila, en el estandarte")
	var atras := Army.slot_world(b, Vector2(0, -1), Vector2(0, 2))
	assert_almost_eq(atras.z, 12.0, 0.001, "la segunda fila, detrás de donde mira")
	var costado := Army.slot_world(b, Vector2(1, 0), Vector2(3, 0))
	assert_almost_eq(costado.z, 13.0, 0.001, "mirando al este, el costado es norte-sur")

func test_flanco_y_espalda() -> void:
	var f := Vector2(0, -1)
	assert_eq(Army.flank_mult(f, Vector2(0, -1)), 1.0, "de frente")
	assert_eq(Army.flank_mult(f, Vector2(1, 0)), 1.25, "de costado")
	assert_eq(Army.flank_mult(f, Vector2(0, 1)), 1.5, "por la espalda")
	assert_eq(Army.flank_kind(1.5), "espalda")
	assert_eq(Army.flank_kind(1.0), "")

func test_moral_y_desbande() -> void:
	var m := 100.0
	for i in 4: m = Army.morale_after(m, "baja")
	assert_eq(m, 28.0)
	assert_false(Army.routs(m))
	m = Army.morale_after(m, "espalda")
	assert_true(Army.routs(m), "por debajo de 25 se desbanda")
	assert_eq(Army.morale_after(99.0, "enemigo_cae"), 100.0, "no pasa de 100")

func test_topes() -> void:
	assert_eq(Army.militia_cap(6), 12, "un cuartel, dos compañías")
	assert_eq(Army.retinue_cap(0), 4)
	assert_eq(Army.retinue_cap(2), 12, "el séquito crece con el nivel")

func test_equipo_segun_la_clase() -> void:
	var g := Army.gear_for("lanceros", ["barracks"], {"wood": 10, "iron_ingot": 5})
	assert_eq(g.weapon, "spear")
	var sin_hierro := Army.gear_for("lanceros", ["barracks"], {"wood": 10})
	assert_eq(sin_hierro.weapon, "club", "sin hierro, garrote")
	assert_eq(Army.gear_for("arqueros", ["barracks"], {"wood": 10}).weapon, "bow")
	assert_eq(Army.gear_for("arqueros", [], {"wood": 10}).weapon, "fists", "sin cuartel no hay arcos")
	assert_eq(Army.gear_for("espadachines", ["salt_steel"], {"salt_steel": 2}).weapon, "salt_sword")
	assert_eq(Army.gear_for("espadachines", ["blacksmith"], {"iron_ingot": 4, "wood": 2}).weapon, "sword")

func test_compania_guardada() -> void:
	var a := Army.new()
	add_child_autofree(a)
	a.companies = [{"id": 3, "kind": "arqueros", "name": "Arqueros I", "members": ["Aldo"], "banner": Vector3(1, 2, 3),
		"facing": Vector2(1, 0), "formation": "abierta", "stance": "atacar", "raised": true, "morale": 70.0, "routed": false}]
	a._next_id = 4
	var b := Army.new()
	add_child_autofree(b)
	b.deserialize(a.serialize())
	assert_eq(b.companies.size(), 1)
	assert_eq(b.companies[0].banner, Vector3(1, 2, 3))
	assert_eq(b.companies[0].facing, Vector2(1, 0))
	assert_false(b.companies[0].raised, "al cargar, todos en sus casas")
	assert_eq(b._next_id, 4)

func test_una_compania_no_se_lleva_a_toda_la_aldea() -> void:
	assert_eq(Army.company_size(10, 12, 7, 7), 4, "con 7 adultos, la mitad para arriba")
	assert_eq(Army.company_size(8, 8, 3, 7), 3, "la segunda toma lo que queda, hasta 3")
	assert_eq(Army.company_size(10, 12, 2, 2), 2, "nunca más de los libres")
	assert_eq(Army.company_size(10, 2, 30, 30), 2, "ni más de lo que deja el cuartel")
	assert_eq(Army.company_size(6, 4, 30, 30), 4)

func test_hacia_donde_mira() -> void:
	# Los modelos miran a +Z; uno que se mueve mira hacia donde va; quieto, a su blanco.
	assert_eq(Army.facing_from(Vector3(0, 0, 1), Vector3.ZERO, Vector3.ZERO), Vector2(0, 1))
	assert_eq(Army.facing_from(Vector3(0, 0, 1), Vector3(-2, 0, 0), Vector3.ZERO), Vector2(-1, 0), "el bandido que corre mira hacia donde va")
	assert_eq(Army.facing_from(Vector3(0, 0, 1), Vector3.ZERO, Vector3(3, 0, 0)), Vector2(1, 0), "quieto, mira a su blanco")
	# Un aldeano que camina hacia +X (rotation.y = atan2(1, 0)) tiene el frente en +X:
	var v := Node3D.new()
	v.rotation.y = atan2(1.0, 0.0)
	var f := Vector2(v.transform.basis.z.x, v.transform.basis.z.z)
	assert_almost_eq(f.x, 1.0, 0.001)
	assert_eq(Army.flank_mult(f, Vector2(-1, 0)), 1.5, "un golpe desde atrás de lo que camina es por la espalda")
	v.free()
