class_name WorldNoise
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldNoise.gd — Configuración de Noise para terreno y biomas
## ═══════════════════════════════════════════════════════════

var w: Variant  # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world

func setup_noise() -> void:
	# Terreno base — ondulado suave, escala media
	w._height_noise = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.005, 5)

	# Crestas — hace que las montañas sean más nítidas
	w._ridge_noise  = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.009, 4)

	# Micro bumps — imperfecciones en el suelo
	w._micro_noise  = make_noise(FastNoiseLite.TYPE_SIMPLEX,        randi(), 0.04,  2)

	# Bioma — transiciones lentas y amplias
	w._biome_noise  = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.003, 3)

	# Bosque — parches irregulares
	w._forest_noise = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.007, 4)

	# Río — meandros naturales (frecuencia alta para curvas visibles)
	w._river_noise  = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, w._river_seed, 1.0, 3)

	# Humedad
	w._moisture_noise = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.006, 3)

	# Lagos — deformación orgánica de bordes
	w._lake_noise = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.15, 4)

	# Tributarios — meandro
	w._tributary_noise = make_noise(FastNoiseLite.TYPE_SIMPLEX_SMOOTH, randi(), 0.02, 3)


func make_noise(type: int, seed_val: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.seed = seed_val
	n.frequency = freq
	n.fractal_octaves = octaves
	return n
