extends Node3D
## La partida: arma el mundo en orden y avisa cuando está listo.
## (El menú, la carga y la cinemática del inicio llegan en sus módulos.)

@export var world_seed: int = 0   ## 0 = al azar

var terrain_view: TerrainView = null
var water: Water = null
var atmosphere: Atmosphere = null
var camera_rig: RtsCamera = null
var vegetation: VegetationView = null
var grass: GrassView = null
var nav: NavBuilder = null
var build_ms: Dictionary = {}

## "semilla=N" en los argumentos (después de "--"): reproduce una isla.
static func seed_from_args() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("semilla="): return int(a.get_slice("=", 1))
	return 0

func _ready() -> void:
	Game.reset()
	Game.world = self
	Game.seed = world_seed if world_seed != 0 else seed_from_args()
	if Game.seed == 0: Game.seed = randi() % 1_000_000 + 1
	var t0 := Time.get_ticks_msec()
	var t := IslandGenerator.generate(Game.seed)
	Game.terrain = t
	build_ms["isla"] = Time.get_ticks_msec() - t0

	t0 = Time.get_ticks_msec()
	terrain_view = TerrainView.new()
	terrain_view.name = "Terreno"
	add_child(terrain_view)
	terrain_view.build(t)
	build_ms["terreno"] = Time.get_ticks_msec() - t0

	t0 = Time.get_ticks_msec()
	water = Water.new()
	water.name = "Agua"
	add_child(water)
	water.build(t)
	atmosphere = Atmosphere.new()
	atmosphere.name = "Atmosfera"
	add_child(atmosphere)
	atmosphere.build()
	atmosphere.terrain_material = terrain_view.material
	build_ms["agua_cielo"] = Time.get_ticks_msec() - t0

	t0 = Time.get_ticks_msec()
	var plan := VegetationPlanner.plan(t, Game.seed)
	build_ms["reparto_vegetacion"] = Time.get_ticks_msec() - t0
	t0 = Time.get_ticks_msec()
	vegetation = VegetationView.new()
	vegetation.name = "Vegetacion"
	add_child(vegetation)
	vegetation.build(plan)
	grass = GrassView.new()
	grass.name = "Pasto"
	add_child(grass)
	grass.build(plan.get("grass", []))
	build_ms["vegetacion"] = Time.get_ticks_msec() - t0
	print("[Mundo] vegetación: %d objetos en %d nodos, %d matas de pasto" % [vegetation.instance_count, vegetation.node_count, grass.instance_count])

	camera_rig = RtsCamera.new()
	camera_rig.name = "CamaraRTS"
	camera_rig.terrain = t
	add_child(camera_rig)
	camera_rig.focus(t.spawn, 55.0)
	print("[Mundo] semilla %d · %s · %d trozos, %d triángulos" % [Game.seed, str(build_ms), terrain_view.chunk_count, terrain_view.triangle_count])
	# La navegación se hornea en hilos aparte; el mundo está listo cuando termina.
	nav = NavBuilder.new()
	nav.name = "Navegacion"
	add_child(nav)
	nav.baked.connect(func():
		print("[Mundo] navegación: %d teselas en %d ms" % [nav.tiles, nav.bake_ms])
		Events.world_ready.emit())
	nav.build(t, plan)
