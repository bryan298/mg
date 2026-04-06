class_name BiomeColorizer
extends RefCounted
## Genera colores de bioma según altura, pendiente, profundidad y distancia al océano.
## Extraído de WorldGenerator3D para mantener responsabilidad única.

# ── Constantes de color por bioma ─────────────────────────────────────────────
const BIOME_DEEP_WATER := Color(0.08, 0.28, 0.62)
const BIOME_WATER      := Color(0.18, 0.55, 0.88)
const BIOME_SAND       := Color(0.70, 0.62, 0.40)
const BIOME_GRASS      := Color(0.15, 0.45, 0.08)
const BIOME_GRASS_DARK := Color(0.10, 0.35, 0.05)
const BIOME_FOREST     := Color(0.06, 0.28, 0.04)
const BIOME_ROCK       := Color(0.45, 0.44, 0.42)
const BIOME_ROCK_DARK  := Color(0.35, 0.33, 0.30)
const BIOME_SNOW       := Color(0.92, 0.92, 0.95)

# ── Referencia al world (para acceder a heights, masks, noise, etc.) ──────────
var _world = null  # WorldGenerator3D

func _init(world) -> void:
	_world = world

# ══════════════════════════════════════════════════════════════════════════════
# API Pública
# ══════════════════════════════════════════════════════════════════════════════

func biome_color(h: float, x: int, z: int, is_ocean: bool = true) -> Color:
	"""Determina el color de un vértice del terreno según su altura y contexto."""
	var gs: int = _world.grid_size
	var slope := 0.0
	if x > 0 and x < gs and z > 0 and z < gs:
		var hw: int = _world._hw
		var dh_x: float = _world._heights[z * hw + x + 1] - _world._heights[z * hw + x - 1]
		var dh_z: float = _world._heights[(z + 1) * hw + x] - _world._heights[(z - 1) * hw + x]
		slope = sqrt(dh_x * dh_x + dh_z * dh_z) / (2.0 * _world.cell_size)

	# ═══ 1. BAJO EL AGUA ═══
	if h < _world.sea_level:
		var depth: float = _world.sea_level - h
		# Si está etiquetado como océano o físicamente al lado del agua de mar, es playa
		if is_ocean or _world.get_ocean_dist(x, z) <= 2:
			const WET_SAND    := Color(0.58, 0.50, 0.32)   # arena húmeda dorada
			const CORAL_LIGHT := Color(0.78, 0.52, 0.38)   # coral naranja claro
			const CORAL_ROCK  := Color(0.55, 0.40, 0.30)   # coral oscuro
			const REEF_TEAL   := Color(0.18, 0.42, 0.38)   # arrecife verdoso
			const REEF_DARK   := Color(0.12, 0.28, 0.24)   # arrecife profundo
			const ABYSS       := Color(0.06, 0.14, 0.24)   # abismo azul

			if depth < 0.5:
				# Orilla: arena mojada con tono dorado
				return BIOME_SAND.lerp(WET_SAND, clampf(depth / 0.5, 0.0, 1.0))
			elif depth < 1.5:
				# Laguna poco profunda: arena → coral naranja
				return WET_SAND.lerp(CORAL_LIGHT, clampf((depth - 0.5) / 1.0, 0.0, 1.0))
			elif depth < 3.0:
				# Zona de coral: naranja → marrón rojizo
				return CORAL_LIGHT.lerp(CORAL_ROCK, clampf((depth - 1.5) / 1.5, 0.0, 1.0))
			elif depth < 5.0:
				# Arrecife: marrón → verde azulado
				return CORAL_ROCK.lerp(REEF_TEAL, clampf((depth - 3.0) / 2.0, 0.0, 1.0))
			elif depth < 8.0:
				# Arrecife profundo
				return REEF_TEAL.lerp(REEF_DARK, clampf((depth - 5.0) / 3.0, 0.0, 1.0))
			else:
				# Abismo
				return REEF_DARK.lerp(ABYSS, clampf((depth - 8.0) / 6.0, 0.0, 1.0))
		else:
			const LAKE_BED  := Color(0.28, 0.26, 0.18)
			const LAKE_DEEP := Color(0.18, 0.20, 0.14)
			if depth < 0.5:
				return BIOME_GRASS_DARK.lerp(LAKE_BED, clampf(depth / 0.5, 0.0, 1.0))
			else:
				return LAKE_BED.lerp(LAKE_DEEP, clampf((depth - 0.5) / 2.5, 0.0, 1.0))

	# ═══ 2. SOBRE EL AGUA ═══
	var h_norm := clampf(h / (_world.max_height * _world.relief_scale), 0.0, 1.0)
	var biome: Color

	if h_norm > 0.55:
		biome = BIOME_ROCK.lerp(BIOME_SNOW, clampf((h_norm - 0.55) / 0.18, 0.0, 1.0))
	elif slope > 1.5:
		biome = BIOME_ROCK_DARK.lerp(BIOME_ROCK, clampf(h_norm, 0.0, 1.0))
	elif h_norm > 0.40:
		biome = BIOME_GRASS_DARK.lerp(BIOME_ROCK, clampf((h_norm - 0.40) / 0.15, 0.0, 1.0))
	elif h_norm > 0.28:
		biome = BIOME_GRASS_DARK.lerp(BIOME_FOREST, clampf((h_norm - 0.28) / 0.12, 0.0, 1.0))
	else:
		var gv: float = _world._detail_noise.get_noise_2d(float(x) * 2.0, float(z) * 2.0) * 0.12
		biome = BIOME_GRASS.lerp(BIOME_GRASS_DARK, clampf(h_norm * 2.5 + gv, 0.0, 1.0))

	# ── Transición arena ──────────────────────────────────────────────────
	var w_im: int = gs + 1
	var im_idx: int = z * w_im + x
	var mask_val: float = 1.0
	if im_idx >= 0 and im_idx < _world._island_masks.size():
		mask_val = _world._island_masks[im_idx]

	# Usar ocean_dist para suavizar el borde de sierra
	var od: int = _world.get_ocean_dist(x, z)          # 0=orilla, 255=lejos

	# Jitter con dos frecuencias distintas para romper el patrón de cuadrícula
	var jitter_a: float = _world._detail_noise.get_noise_2d(float(x) * 1.1, float(z) * 1.1) * 0.08
	var jitter_b: float = _world._base_noise.get_noise_2d(float(x) * 0.4, float(z) * 0.4) * 0.05
	var jitter: float = jitter_a + jitter_b

	# Suavizando od_t con jitter para eliminar la vista de "sierra discreta" de los enteros
	var od_t: float = clampf((float(od) / 35.0) + (jitter * 0.8), 0.0, 1.0)

	# Combinar mask y ocean_dist: tomar el MÁS RESTRICTIVO (más cercano a playa)
	# mask_t: 0=playa, 1=interior  |  od_t: 0=orilla, 1=lejos
	var mask_t: float = clampf(mask_val + jitter, 0.0, 1.0)
	var sand_t: float = minf(mask_t, od_t)   # el mínimo fuerza arena donde cualquiera de los dos lo pide

	# Curva suave doble
	sand_t = sand_t * sand_t * (3.0 - 2.0 * sand_t)
	sand_t = sand_t * sand_t * (3.0 - 2.0 * sand_t)

	return BIOME_SAND.lerp(biome, sand_t)

func get_ground_color(x: float, z: float) -> Color:
	"""Color del terreno en coordenadas mundo (para minimapa, fog, etc.)."""
	var gx: int = clampi(int(x), 0, _world.grid_size)
	var gz: int = clampi(int(z), 0, _world.grid_size)
	var h: float = _world.get_cell_height(gx, gz)
	return biome_color(h, gx, gz)
