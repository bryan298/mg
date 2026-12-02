extends GutTest
## La gente lejana (LOD 2): camina en cuadros horneados y no salta (VillagerMultiMesh).

const VMM = preload("res://scripts/entities/villagers/VillagerMultiMesh.gd")

func test_el_cuadro_de_la_caminata_da_la_vuelta() -> void:
	assert_eq(VMM.walk_frame(0.0, 0.0), 0)
	var seen := {}
	for k in 60:
		var f: int = VMM.walk_frame(k / 7.0, 0.0)
		assert_between(f, 0, VMM.WALK_FRAMES - 1)
		seen[f] = true
	assert_eq(seen.size(), VMM.WALK_FRAMES, "pasa por todos los cuadros")

func test_cada_uno_pisa_a_su_tiempo() -> void:
	# Con desfases distintos, a la misma hora no muestran todos el mismo cuadro.
	var frames := {}
	for k in 6:
		frames[VMM.walk_frame(3.3, k / 6.0)] = true
	assert_gt(frames.size(), 3, "el desfase reparte los pasos")

func test_la_posicion_se_suaviza_entre_saltos() -> void:
	var a := Vector3(0, 0, 0)
	var b := Vector3(1, 0, 0)
	assert_eq(VMM.smooth(a, b, 0.0), a, "arranca donde se veía")
	assert_almost_eq(VMM.smooth(a, b, VMM.SIM_STEP / 2.0).x, 0.5, 0.001, "a mitad de paso, a mitad de camino")
	assert_eq(VMM.smooth(a, b, VMM.SIM_STEP * 3.0), b, "no se pasa del destino")
