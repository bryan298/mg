class_name IslandGenerator
extends RefCounted

## Generador de islas para el archipiélago.
## Produce N islas con datos de posición, bioma y lord IA.
## Las coordenadas de center están normalizadas (0.0–1.0).

const ISLAND_COUNT: int = 1 # Genera 5 islas contando al jugador

## Posiciones pre-diseñadas para que las islas queden bien distribuidas.
## Coordenadas normalizadas (0=borde, 1=borde opuesto).
## Jugador al centro, AIs en las 4 esquinas — bien separadas por océano.
const ISLAND_PRESETS: Array = [
	# id=0 → jugador (centro del mapa)
	{"center": Vector2(0.50, 0.50), "radius": 0.90, "biome": "temperate", "type": "player",
	 "lord": "", "aggression": 0.0, "economy": 0.5, "expansion": 0.5},
	# id=1 → AI 1 (esquina superior izquierda)
	{"center": Vector2(0.15, 0.15), "radius": 0.85, "biome": "forest", "type": "ai",
	 "lord": "Lord Aldric", "aggression": 0.7, "economy": 0.4, "expansion": 0.8},
	# id=2 → AI 2 (esquina superior derecha)
	{"center": Vector2(0.85, 0.15), "radius": 0.85, "biome": "arid", "type": "ai",
	 "lord": "Lady Isolde", "aggression": 0.2, "economy": 0.9, "expansion": 0.3},
	# id=3 → AI 3 (esquina inferior izquierda)
	{"center": Vector2(0.15, 0.85), "radius": 0.85, "biome": "highland", "type": "ai",
	 "lord": "Count Reynard", "aggression": 0.5, "economy": 0.5, "expansion": 0.5},
	# id=4 → AI 4 (esquina inferior derecha)
	{"center": Vector2(0.85, 0.85), "radius": 0.88, "biome": "swamp", "type": "ai",
	 "lord": "Duchess Brunhild", "aggression": 0.9, "economy": 0.3, "expansion": 0.9},
]

var islands: Array[Dictionary] = []

func generate(seed_val: int, count: int = ISLAND_COUNT) -> void:
	islands.clear()
	count = mini(count, ISLAND_PRESETS.size())
	for i in range(count):
		var preset: Dictionary = ISLAND_PRESETS[i].duplicate()
		preset["id"] = i
		# Pequeña variación aleatoria en posición y radio para que no sea idéntico cada seed
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_val + i * 7919
		preset["center"] += Vector2(
			rng.randf_range(-0.03, 0.03),
			rng.randf_range(-0.03, 0.03)
		)
		preset["radius"] += rng.randf_range(-0.008, 0.008)
		islands.append(preset)

## Devuelve la máscara de isla combinada para un punto normalizado (nx, nz).
## coast_noise_a/b se usan para hacer los bordes orgánicos.
func get_island_mask(nx: float, nz: float, coast_noise_a: float, coast_noise_b: float) -> float:
	var max_mask: float = 0.0
	for island in islands:
		var cx: float = nx - island.center.x
		var cz: float = nz - island.center.y
		# Elipse ligera para islas no perfectamente circulares
		var dist := sqrt(cx * cx * 1.3 + cz * cz * 0.9) * 2.0
		var island_radius: float = (island.radius * 2.0) + coast_noise_a + coast_noise_b
		var mask := clampf((island_radius - dist) / 0.28, 0.0, 1.0)
		mask = mask * mask * (3.0 - 2.0 * mask)
		max_mask = maxf(max_mask, mask)
	return max_mask

## Para un punto (nx, nz) normalizado, devuelve el índice de la isla más cercana (-1 = océano).
func get_nearest_island_id(nx: float, nz: float) -> int:
	var best_id: int = -1
	var best_dist: float = INF
	for island in islands:
		var d := Vector2(nx, nz).distance_to(island.center)
		if d < best_dist:
			best_dist = d
			best_id = island.id
	return best_id

## Devuelve el bioma de la isla más cercana a un punto normalizado.
func get_biome_at(nx: float, nz: float) -> String:
	var id := get_nearest_island_id(nx, nz)
	if id < 0 or id >= islands.size(): return "ocean"
	return islands[id].get("biome", "temperate")

## Devuelve el centro en coordenadas normalizadas de la isla del jugador (id=0).
func get_player_island_center() -> Vector2:
	if islands.is_empty(): return Vector2(0.5, 0.65)
	return islands[0].center

## Devuelve el centro de una isla en coordenadas de mundo (requiere grid_size).
func get_world_center(island_id: int, grid_size: int) -> Vector3:
	if island_id < 0 or island_id >= islands.size(): return Vector3.ZERO
	var c: Vector2 = islands[island_id].center
	return Vector3(c.x * float(grid_size), 0.0, c.y * float(grid_size))

## Distancia al centro de isla más cercana (normalizada, 0=en el centro).
func get_nearest_island_center_dist(nx: float, nz: float) -> float:
	var min_dist := 999.0
	for island in islands:
		min_dist = minf(min_dist, Vector2(nx, nz).distance_to(island.center))
	return min_dist * 2.0
