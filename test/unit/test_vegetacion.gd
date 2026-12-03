extends GutTest
## El reparto de la vegetación (VegetationPlanner) sobre una isla chica (128 × 8 m).

var t: TerrainData
var plan: Dictionary

func before_all() -> void:
	t = IslandGenerator.generate(1234, 128, 8.0)
	plan = VegetationPlanner.plan(t, 1234, false)

func _all_of(prefixes: Array) -> Array:
	var out: Array = []
	for k in plan:
		for pre in prefixes:
			if String(k).begins_with(pre):
				out.append_array(plan[k])
	return out

func test_hay_bosque_matas_rocas_y_flores() -> void:
	assert_gt(VegetationPlanner.count(plan, "pine") + VegetationPlanner.count(plan, "oak") + VegetationPlanner.count(plan, "birch"), 500, "un bosque")
	assert_gt(VegetationPlanner.count(plan, "mata"), 20)
	assert_gt(VegetationPlanner.count(plan, "roca"), 5)
	assert_gt(VegetationPlanner.count(plan, "flores"), 20)

func test_el_claro_del_campamento_queda_libre() -> void:
	var camp := Vector2(t.spawn.x, t.spawn.z)
	for xf in _all_of(["pine", "oak", "birch", "roca", "piedra_grande", "helecho"]):
		var d := Vector2(xf.origin.x, xf.origin.z).distance_to(camp)
		assert_gt(d, VegetationPlanner.CLEAR_CAMP - 3.0, "nada alto a menos de %d m del campamento" % int(VegetationPlanner.CLEAR_CAMP))
	for xf in _all_of(["mata"]):
		assert_gt(Vector2(xf.origin.x, xf.origin.z).distance_to(camp), 18.0, "alguna mata suelta en el claro, pero no encima del fogón")

func test_los_arboles_no_van_al_agua_ni_a_la_playa_ni_a_las_pendientes() -> void:
	for xf in _all_of(["pine", "oak", "birch"]):
		var h := t.get_height(xf.origin.x, xf.origin.z)
		assert_gt(h, VegetationPlanner.BEACH_H - 0.01, "un árbol en la playa o el agua")
		assert_lt(t.slope_deg(xf.origin.x, xf.origin.z), VegetationPlanner.MAX_SLOPE_TREE + 0.5)

func test_misma_semilla_mismo_bosque() -> void:
	var p2 := VegetationPlanner.plan(t, 1234, false)
	assert_eq(VegetationPlanner.count(p2, "pine"), VegetationPlanner.count(plan, "pine"))
	assert_eq(p2.keys().size(), plan.keys().size())

func test_el_pasto_no_va_a_la_playa() -> void:
	var g := VegetationPlanner.grass_plan(t, 1234)
	var xfs: Array = g.xf
	assert_gt(xfs.size(), 400)
	assert_eq(g.col.size(), xfs.size(), "un color por mata")
	for i in range(0, xfs.size(), 17):
		assert_gt(t.get_height(xfs[i].origin.x, xfs[i].origin.z), VegetationPlanner.BEACH_H)

func test_el_pasto_en_manchones_y_del_color_del_suelo() -> void:
	var g := VegetationPlanner.grass_plan(t, 1234)
	var nz := TerrainPalette.noises(1234)
	var xfs: Array = g.xf
	for i in range(0, xfs.size(), 23):
		var o: Vector3 = xfs[i].origin
		var suelo := TerrainPalette.ground_color(t, o.x, o.z, nz, VegetationPlanner.BEACH_H)
		var c: Color = g.col[i]
		assert_almost_eq(c.r, suelo.r, 0.01, "la mata lleva el color de la faceta donde nace")
		assert_almost_eq(c.g, suelo.g, 0.01)
	# Manchones: hay celdas de 30 m llenas y otras peladas, no un reparto parejo
	var celdas := {}
	for xf in xfs:
		var k := Vector2i(int(xf.origin.x / 30.0), int(xf.origin.z / 30.0))
		celdas[k] = celdas.get(k, 0) + 1
	var cuentas: Array = celdas.values()
	cuentas.sort()
	assert_gt(cuentas[-1], cuentas[cuentas.size() / 2] * 2, "unos manchones mucho más densos que la mediana")

func test_la_mata_de_pasto() -> void:
	var m := GrassView.clump_mesh()
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	assert_eq(verts.size(), GrassView.BLADES * 3 * 3, "tres triángulos por hoja")
	var alto := 0.0
	var abre := 0.0
	for i in verts.size():
		assert_gt(verts[i].y, -0.001, "nada bajo el suelo")
		alto = maxf(alto, verts[i].y)
		if uvs[i].y > 0.99: abre = maxf(abre, Vector2(verts[i].x, verts[i].z).length())
	assert_between(alto, 0.5, 1.0, "a la rodilla")
	assert_gt(abre, 0.1, "las hojas se abren hacia afuera")

func test_el_suelo_tiene_mas_que_arboles_y_rocas() -> void:
	# Bosque con tocones, troncos caídos y hongos; playa con alga y duna; prado con pasto alto.
	for k in ["tocon", "tronco_caido", "hongos", "pasto_duna", "pasto_alto", "alga_varada", "brezo"]:
		assert_gt(VegetationPlanner.count(plan, k), 3, "hay %s (%d)" % [k, VegetationPlanner.count(plan, k)])

func test_el_alga_en_la_linea_del_agua_y_la_duna_cerca_de_la_playa() -> void:
	for xf in _all_of(["alga_varada"]):
		assert_lt(t.get_height(xf.origin.x, xf.origin.z), t.sea_level + 1.0, "el alga queda donde llega la marea")
	for xf in _all_of(["pasto_duna"]):
		assert_lt(t.get_height(xf.origin.x, xf.origin.z), VegetationPlanner.BEACH_H + 3.0, "la duna no sube al monte")

func test_los_hongos_y_troncos_caidos_van_bajo_el_bosque() -> void:
	var forest := VegetationPlanner.forest_layer(t, 1234)
	t.layers["forest"] = forest
	var inside := 0
	var all := _all_of(["hongos", "tronco_caido", "tocon"])
	for xf in all:
		if t.layer_at("forest", xf.origin.x, xf.origin.z) > 0.2: inside += 1
	assert_gt(inside, all.size() * 0.6, "la mayoría bajo el bosque (%d de %d)" % [inside, all.size()])

func test_nada_crece_en_la_zona_de_un_hito() -> void:
	var c := Vector2(t.spawn.x + 120.0, t.spawn.z)
	var p2 := VegetationPlanner.plan(t, 1234, false, [[c, 25.0]])
	for k in p2:
		for xf in p2[k]:
			assert_gt(Vector2(xf.origin.x, xf.origin.z).distance_to(c), 25.0 - 2.6, "%s dentro de la zona libre" % k)

# ── Un cambio local queda local (3-dic) ───────────────────────────────────────

func test_una_zona_libre_nueva_no_mueve_el_bosque_de_afuera() -> void:
	var t2 := IslandGenerator.generate(4321, 128, 8.0)
	var a := VegetationPlanner.plan(t2, 4321, true)
	var zone := Vector2(t2.world_size() * 0.3, t2.world_size() * 0.6)
	var b := VegetationPlanner.plan(t2, 4321, true, [[zone, 25.0]])
	var outside := func(xf: Transform3D) -> bool: return Vector2(xf.origin.x, xf.origin.z).distance_to(zone) > 25.0 + 8.0
	var compared := 0
	for k in a:
		if k == "grass": continue
		var fa: Array = (a[k] as Array).filter(outside)
		var fb: Array = (b.get(k, []) as Array).filter(outside)
		assert_eq(fb.size(), fa.size(), "lo mismo de %s afuera de la zona" % k)
		if fa.size() == fb.size():
			for i in fa.size():
				assert_eq(fb[i], fa[i])
				compared += 1
	assert_gt(compared, 1000, "comparó el bosque entero")
	var ga: Array = (a.grass.xf as Array).filter(outside)
	var gb: Array = (b.grass.xf as Array).filter(outside)
	assert_eq(gb, ga, "y las matas de pasto de afuera, igual")
