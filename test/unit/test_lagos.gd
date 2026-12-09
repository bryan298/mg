extends GutTest
## Los lagos de agua dulce (LakePlanner): dónde van, que no son círculos y que el agua
## queda contenida.

var t: TerrainData

func before_all() -> void:
	t = IslandGenerator.generate(1234)

## Hasta dónde llega el agua en una dirección (el último punto adentro: salta el islote).
func _orilla(lake: Dictionary, nz: FastNoiseLite, dir: Vector2) -> float:
	var last := 0.0
	var r := 0.0
	while r < 220.0:
		if LakePlanner.u_at(lake, lake.center + dir * r, nz) > 0.0: last = r
		r += 0.5
	return last

func test_hay_lagos_tierra_adentro_y_lejos_del_campamento() -> void:
	assert_between(t.lakes.size(), 1, LakePlanner.MAX_LAKES, "uno a tres lagos")
	var camp := Vector2(t.spawn.x, t.spawn.z)
	for lake in t.lakes:
		var c: Vector2 = lake.center
		assert_gt(c.distance_to(camp), LakePlanner.MIN_CAMP)
		assert_gt(float(lake.level), t.sea_level + LakePlanner.MIN_LEVEL - 0.01, "agua dulce, sobre el mar")
		# Un punto bien adentro del agua (el centro puede ser el islote)
		var nz := LakePlanner._edge_noise(lake)
		var agua := 0
		var mojado := 0
		for i in 60:
			var q := c + Vector2(cos(i * 0.7), sin(i * 0.7)) * float(lake.radius) * (0.15 + 0.6 * fmod(i * 0.37, 1.0))
			if LakePlanner.u_at(lake, q, nz) > 0.25:
				agua += 1
				if t.is_lake(q.x, q.y): mojado += 1
		assert_gt(agua, 5)
		assert_eq(mojado, agua, "adentro de la forma todo es lago, no mar")

func test_no_son_circulos() -> void:
	for lake in t.lakes:
		var nz := LakePlanner._edge_noise(lake)
		var radios: Array = []
		for i in 36:
			var dir := Vector2(cos(i * TAU / 36.0), sin(i * TAU / 36.0))
			radios.append(_orilla(lake, nz, dir))
		radios.sort()
		assert_gt(radios[-1] / radios[0], 1.35, "el radio cambia mucho con la dirección: no es un círculo")

func test_el_agua_queda_contenida() -> void:
	# En la orilla de cada lago el suelo queda sobre el agua: no se derrama
	for lake in t.lakes:
		var nz := LakePlanner._edge_noise(lake)
		var c: Vector2 = lake.center
		for i in 48:
			var dir := Vector2(cos(i * TAU / 48.0), sin(i * TAU / 48.0))
			var r := _orilla(lake, nz, dir)
			var q := c + dir * (r + 3.0)
			if LakePlanner.u_at(lake, q, nz) > 0.0: continue   # (islote o borde muy curvo)
			assert_gt(t.get_height(q.x, q.y), float(lake.level), "la orilla está sobre el agua")

func test_formas_distintas_entre_lagos() -> void:
	var otra := IslandGenerator.generate(42)
	var todas: Array = t.lakes + otra.lakes
	assert_gte(todas.size(), 2, "dos islas, por lo menos dos lagos (fase 12 de Gemini: antes pasaba sin lagos)")
	if todas.size() < 2: return
	var a: Dictionary = todas[0]
	var b: Dictionary = todas[1]
	assert_true(absf(a.stretch - b.stretch) > 0.02 or absf(a.bend - b.bend) > 0.02 or a.seed != b.seed, "cada lago con su forma")

func test_juncos_nenufares_y_muelle() -> void:
	var plan := VegetationPlanner.plan(t, 1234, false)
	assert_gt(VegetationPlanner.count(plan, "juncos"), 10, "juncos en la orilla")
	assert_gt(VegetationPlanner.count(plan, "nenufares"), 3, "nenúfares flotando")
	assert_eq(VegetationPlanner.count(plan, "muelle"), t.lakes.size(), "un muelle por lago")
	for xf in plan["nenufares"]:
		var lake_level := t.water_level_at(xf.origin.x, xf.origin.z)
		assert_almost_eq(xf.origin.y, lake_level + 0.02, 0.3, "flotan en el agua del lago")
	for xf in plan.get("pine_large", []) + plan.get("oak_large", []):
		assert_false(t.is_water(xf.origin.x, xf.origin.z), "ningún árbol en el agua")

func test_el_fondo_del_lago_no_baja_del_mar() -> void:
	# Si bajara, el mar (un plano bajo toda la isla) asomaría en el medio del lago
	for s in [1234, 42, 7, 999]:
		var isla := IslandGenerator.generate(s)
		var n := isla.size + 1
		var lk: PackedFloat32Array = isla.layers["lake"]
		var wl: PackedFloat32Array = isla.layers["water_level"]
		for k in isla.heights.size():
			if wl[k] > isla.sea_level + 0.1:
				assert_gt(isla.heights[k], isla.sea_level, "semilla %d: fondo de lago sobre el mar" % s)

func test_el_agua_del_lago_mira_arriba() -> void:
	# Triángulos en orden horario visto desde arriba (el frente para Godot): al revés el
	# agua no se dibujaba y el lago parecía suelo
	var m := LakeView.lake_mesh(t, t.lakes[0])
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_gt(v.size(), 30)
	for i in range(0, v.size(), 3):
		var n := (v[i + 2] - v[i]).cross(v[i + 1] - v[i])
		assert_gt(n.y, 0.0, "cara %d hacia arriba" % (i / 3))
		if i > 60: break
