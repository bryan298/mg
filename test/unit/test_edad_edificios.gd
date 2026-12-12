extends GutTest
## El paso del tiempo en lo construido (12-dic, BuildingAge): se ve, no cambia nada de la simulación. Recién hecho se ve
## igual que antes; con los años se destiñe, se raya, junta musgo y barro. La edad sale del día en que se terminó cada obra
## (`lista_dia`, Sites), que se guarda con la partida. Todo lo construido envejece y la casa mejorada vuelve a verse nueva
## (el usuario, 12-dic).

# ── Cuánto se gasta con los años (PROPUESTO: un año son 28 días) ─────────────

func test_recien_hecho_no_tiene_desgaste() -> void:
	assert_eq(BuildingAge.wear(0.0), 0.0)
	assert_eq(BuildingAge.grime(0.0), 0.0)
	assert_eq(BuildingAge.wear(-3.0), 0.0, "una fecha del futuro (un reloj que volvió atrás) no la rejuvenece de más")

func test_con_los_anios_se_gasta_y_el_barro_llega_antes() -> void:
	assert_almost_eq(BuildingAge.wear(28.0), 1.0 - exp(-1.0), 0.0001, "en un año, gastada en un 63 %")
	assert_gt(BuildingAge.wear(84.0), 0.94, "a los tres, casi del todo")
	assert_lt(BuildingAge.wear(84.0), 1.0)
	var prev := 0.0
	for d in range(0, 120, 4):
		var w := BuildingAge.wear(float(d))
		assert_true(w >= prev, "no vuelve atrás (%d días)" % d)
		prev = w
	assert_gt(BuildingAge.grime(7.0), BuildingAge.wear(7.0), "el barro al pie sale antes que el desgaste")

# ── Qué envejece ──────────────────────────────────────────────────────────────

func _mat(rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m

func test_la_madera_y_la_paja_envejecen_lo_que_brilla_el_metal_y_el_agua_no() -> void:
	assert_true(BuildingAge.ages(_mat()), "madera, paja, piedra: mate")
	var glow := _mat()
	glow.emission_enabled = true
	assert_false(BuildingAge.ages(glow), "la ventana encendida y el farol")
	var iron := _mat(0.42)
	iron.metallic = 0.78
	assert_false(BuildingAge.ages(iron), "el hierro")
	assert_false(BuildingAge.ages(_mat(0.1)), "el agua de la fuente (lisa)")
	assert_false(BuildingAge.ages(_mat(0.38)), "la fruta (lisa)")
	assert_false(BuildingAge.ages(null))
	assert_false(BuildingAge.ages(ShaderMaterial.new()), "un shader propio se deja como está")

func test_el_material_que_envejece_copia_al_de_siempre() -> void:
	var src := _mat(0.83)
	src.albedo_color = Color(0.7, 0.6, 0.5)
	src.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := BuildingAge.aged_material(src)
	assert_not_null(am)
	assert_eq(am.shader, BuildingAge.SHADER, "de las dos caras, como el glTF")
	assert_eq(am.get_shader_parameter("albedo"), src.albedo_color)
	assert_almost_eq(float(am.get_shader_parameter("roughness")), 0.83, 0.0001)
	assert_true(bool(am.get_shader_parameter("vertex_color")))
	assert_true(bool(am.get_shader_parameter("vertex_srgb")), "el color del vértice de ColorMerge viene en sRGB")
	assert_same(BuildingAge.aged_material(src), am, "uno solo por material: lo comparten todos los edificios")
	var back := _mat()
	back.cull_mode = BaseMaterial3D.CULL_BACK
	assert_eq(BuildingAge.aged_material(back).shader, BuildingAge.SHADER_BACK, "el de una cara, de una cara")
	var glow := _mat()
	glow.emission_enabled = true
	assert_null(BuildingAge.aged_material(glow))

func test_vestir_un_edificio_cambia_solo_lo_que_envejece() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var mesh := ArrayMesh.new()
	var wood := _mat()
	var glow := _mat()
	glow.emission_enabled = true
	for mat in [wood, glow]:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	root.add_child(mi)
	var luz := MeshInstance3D.new()   # una malla que solo brilla: no se toca ni se le pone edad
	var only_glow := ArrayMesh.new()
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	only_glow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	only_glow.surface_set_material(0, glow)
	luz.mesh = only_glow
	root.add_child(luz)
	var dressed := BuildingAge.dress(root)
	assert_eq(dressed, [mi], "solo las mallas con algo que envejece")
	assert_eq(mi.get_surface_override_material(0), BuildingAge.aged_material(wood))
	assert_null(mi.get_surface_override_material(1), "lo que brilla queda con el suyo")
	assert_null(luz.get_surface_override_material(0))
	assert_eq(BuildingAge.dress(root), dressed, "vestirlo de nuevo deja lo mismo")
	BuildingAge.set_age(dressed, 28.0)
	assert_almost_eq(float(mi.get_instance_shader_parameter("wear")), BuildingAge.wear(28.0), 0.0001)
	assert_almost_eq(float(mi.get_instance_shader_parameter("grime")), BuildingAge.grime(28.0), 0.0001)

# ── Cuándo se terminó cada obra (Sites.lista_dia) ─────────────────────────────

func _sites_at(day: Array) -> Sites:
	var s := Sites.new()
	s.now_days = func() -> float: return float(day[0])
	return s

func _finish(s: Sites, tipo: String, at: Vector3) -> int:
	var id := s.place(tipo, at)
	var h := s.get_site(id)
	for k in Sites.pide_of(h):
		s.reserve_haul(id, k, 1, int(Sites.pide_of(h)[k]))
		s.deliver(id, k, int(Sites.pide_of(h)[k]), 1)
	assert_true(s.work(id, Sites.work_of(h), 1), "terminada")
	return id

func test_al_terminarse_anota_el_dia() -> void:
	var day := [12.25]
	var s := _sites_at(day)
	var id := s.place("deposito", Vector3(10, 0, 10))
	assert_false(s.get_site(id).has("lista_dia"), "la obra a medio hacer no tiene edad")
	id = _finish(s, "deposito", Vector3(30, 0, 30))
	assert_almost_eq(float(s.get_site(id).lista_dia), 12.25, 0.0001)
	var none := Sites.new()   # sin reloj (otras pruebas): no anota, se ve nueva
	var id2 := _finish(none, "deposito", Vector3(10, 0, 10))
	assert_false(none.get_site(id2).has("lista_dia"))

func test_la_casa_mejorada_se_ve_nueva_otra_vez() -> void:
	var day := [3.0]
	var s := _sites_at(day)
	var id := _finish(s, "choza", Vector3(20, 0, 0))
	assert_almost_eq(float(s.get_site(id).lista_dia), 3.0, 0.0001)
	day[0] = 40.0
	s.unlock_all = true
	assert_true(s.start_upgrade(id))
	var cost := HouseLevels.upgrade_cost(2)
	for k in cost:
		s.reserve_haul(id, k, 7, int(cost[k]))
		s.deliver(id, k, int(cost[k]), 7)
	assert_true(s.work(id, HouseLevels.upgrade_seconds(2), 7), "mejorada")
	assert_almost_eq(float(s.get_site(id).lista_dia), 40.0, 0.0001, "obra nueva: arranca de cero")

func test_el_dia_se_guarda_y_una_partida_vieja_carga_como_del_primer_dia() -> void:
	var day := [21.5]
	var s := _sites_at(day)
	var id := _finish(s, "deposito", Vector3(10, 2, 10))
	var half := s.place("deposito", Vector3(40, 2, 40))
	var data := s.save_state()
	var q := Sites.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": data}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_almost_eq(float(q.get_site(id).lista_dia), 21.5, 0.01, "vuelve con su día")
	assert_false(q.get_site(half).has("lista_dia"), "la obra a medio hacer sigue sin edad")
	# Una partida de antes (sin el día): tan vieja como la aldea
	for sd in data.obras: (sd as Dictionary).erase("lista_dia")
	var old := Sites.new()
	old.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"o": data}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.o)
	assert_almost_eq(float(old.get_site(id).lista_dia), 1.0, 0.0001)

func test_la_vista_cuenta_la_edad_desde_ese_dia() -> void:
	var v := SitesView.new()
	autofree(v)
	var day := [50.0]
	v.now_days = func() -> float: return float(day[0])
	assert_almost_eq(v.age_of({"lista_dia": 22.0}), 28.0, 0.0001)
	assert_eq(v.age_of({}), 0.0, "sin el día, recién hecha")
	assert_eq(v.age_of({"lista_dia": 60.0}), 0.0, "nunca menos de cero")
	assert_almost_eq(v.age_of({"lista_dia": -34.0}), 84.0, 0.0001, "un día antes del primero también es un día (no quiere decir 'sin día')")

func test_lo_anotado_envejece_con_el_tiempo_y_lo_que_ya_no_existe_se_olvida() -> void:
	var mi := MeshInstance3D.new()
	add_child_autofree(mi)
	BuildingAge.track("prueba_edad", [mi], 10.0)
	BuildingAge.tick(38.0)
	assert_almost_eq(float(mi.get_instance_shader_parameter("wear")), BuildingAge.wear(28.0), 0.0001, "un año después")
	BuildingAge.track("prueba_nueva", [mi], NAN)
	assert_eq(float(mi.get_instance_shader_parameter("wear")), 0.0, "sin día, recién hecha")
	BuildingAge.untrack("prueba_nueva")
	var gone := MeshInstance3D.new()
	BuildingAge.track("prueba_borrada", [gone], 10.0)
	gone.free()
	BuildingAge.tick(40.0)
	assert_false(BuildingAge._tracked.has("prueba_borrada"), "lo que se borró no queda anotado")
	BuildingAge.untrack("prueba_edad")
