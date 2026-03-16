class_name WorldAssets
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldAssets.gd — Carga de Modelos 3D para Generación
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world

func load_assets() -> void:
	var kp: String = "res://assets/kenney/"

	_load_list(kp, w._tree_scenes, [
		"tree_default.glb", "tree_detailed.glb", "tree_fat.glb", "tree_oak.glb",
		"tree_blocks.glb", "tree_plateau.glb", "tree_simple.glb", "tree_small.glb",
		"tree_tall.glb", "tree_thin.glb", "tree_default_dark.glb", "tree_detailed_dark.glb",
		"tree_oak_dark.glb", "tree_default_fall.glb", "tree_detailed_fall.glb",
		"tree_oak_fall.glb", "tree_blocks_fall.glb", "tree_fat_fall.glb",
	])
	_load_list(kp, w._pine_scenes, [
		"tree_pineDefaultA.glb", "tree_pineDefaultB.glb",
		"tree_pineRoundA.glb", "tree_pineRoundB.glb", "tree_pineRoundC.glb",
		"tree_pineRoundD.glb", "tree_pineRoundE.glb", "tree_pineRoundF.glb",
		"tree_pineTallA.glb", "tree_pineTallB.glb", "tree_pineTallC.glb",
		"tree_pineTallD.glb", "tree_pineTallA_detailed.glb",
		"tree_pineSmallA.glb", "tree_pineSmallB.glb", "tree_pineSmallC.glb",
		"tree_cone.glb", "tree_cone_dark.glb", "tree_cone_fall.glb",
	])
	_load_list(kp, w._palm_scenes, [
		"tree_palm.glb", "tree_palmBend.glb", "tree_palmShort.glb",
		"tree_palmTall.glb", "tree_palmDetailedShort.glb", "tree_palmDetailedTall.glb"
	])
	_load_list(kp, w._rock_scenes, [
		"rock_largeA.glb", "rock_largeB.glb", "rock_largeC.glb",
		"rock_largeD.glb", "rock_largeE.glb", "rock_largeF.glb",
		"rock_smallA.glb", "rock_smallB.glb", "rock_smallC.glb",
		"rock_smallD.glb", "rock_smallE.glb", "rock_smallF.glb",
		"rock_tallA.glb", "rock_tallB.glb", "rock_tallC.glb",
	])
	_load_list(kp, w._stone_scenes, [
		"stone_largeA.glb", "stone_largeB.glb", "stone_largeC.glb",
		"stone_smallA.glb", "stone_smallB.glb", "stone_smallC.glb",
	])
	_load_list(kp, w._stump_scenes, [
		"stump_old.glb", "stump_oldTall.glb", "stump_round.glb",
		"stump_roundDetailed.glb", "stump_square.glb",
	])
	_load_list(kp, w._log_scenes, [
		"log.glb", "log_large.glb", "log_stack.glb", "log_stackLarge.glb",
	])
	_load_list(kp, w._lily_scenes, [
		"lily_large.glb", "lily_small.glb",
	])
	_load_list(kp, w._bridge_scenes, [
		"bridge_wood.glb", "bridge_stone.glb",
	])
	w._campfire_scene = _try_load(kp + "campfire_stones.glb")
	w._canoe_scene = _try_load(kp + "canoe.glb")
	w._tent_scene = _try_load(kp + "tent_detailedOpen.glb")
	_load_list(kp, w._bush_scenes, [
		"plant_bush.glb", "plant_bushDetailed.glb", "plant_bushLarge.glb",
		"plant_bushSmall.glb",
	])
	# ── Arbustos procedurales (generados con Blender) ──
	var bp: String = "res://assets/bushes/"
	_load_list(bp, w._bush_scenes, [
		"bush_01_small_round.glb", "bush_02_medium_round.glb",
		"bush_03_large_round.glb", "bush_04_small_cluster.glb",
		"bush_05_berry_bush.glb", "bush_06_flat_shrub.glb",
	])
	_load_list(kp, w._grass_scenes, [
		"grass.glb", "grass_large.glb", "grass_leafs.glb", "grass_leafsLarge.glb",
	])
	_load_list(kp, w._flower_scenes, [
		"flower_purpleA.glb", "flower_purpleB.glb", "flower_purpleC.glb",
		"flower_redA.glb", "flower_redB.glb", "flower_redC.glb",
		"flower_yellowA.glb", "flower_yellowB.glb", "flower_yellowC.glb",
	])
	_load_list(kp, w._mushroom_scenes, [
		"mushroom_red.glb", "mushroom_redGroup.glb", "mushroom_redTall.glb",
		"mushroom_tan.glb", "mushroom_tanGroup.glb", "mushroom_tanTall.glb",
	])
	_load_list(kp, w._plant_scenes, [
		"plant_flatShort.glb", "plant_flatTall.glb",
		"plant_bushTriangle.glb", "plant_bushLargeTriangle.glb",
	])

func _load_list(base: String, target: Array[PackedScene], names: Array) -> void:
	# Fase 1: Solicitar todas las cargas en paralelo
	var valid_paths: Array[String] = []
	for n in names:
		var path: String = base + n
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path, "PackedScene", false)
			valid_paths.append(path)
	
	# Fase 2: Recoger resultados (ya deberían estar en cache)
	for path in valid_paths:
		# Esperar a que termine (usualmente instantáneo porque ya empezó)
		var status: int = ResourceLoader.load_threaded_get_status(path)
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			status = ResourceLoader.load_threaded_get_status(path)
		
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var s: PackedScene = ResourceLoader.load_threaded_get(path)
			if s: target.append(s)

func _try_load(path: String) -> PackedScene:
	if ResourceLoader.exists(path): return load(path)
	return null
