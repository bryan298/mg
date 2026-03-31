class_name IslandGenerator
extends RefCounted

## Generador de islas para el archipiélago.
## Produce N islas con datos de posición, bioma y lord IA.
## Las coordenadas de center están normalizadas (0.0–1.0).

## Actualmente limitado a 1 — lords IA deshabilitados hasta que el sistema diplomático esté listo.
## Para activar las 4 IAs (Lord Aldric, Lady Isolde, Count Reynard, Duchess Brunhild),
## sube este valor a ISLAND_PRESETS.size() y activa su lógica de economía/diplomacia.
const ISLAND_COUNT: int = 1

## Coeficientes de la elipse de máscara de isla.
## ⚠️ SYNC: estos mismos valores se usan en WorldGenerator3D._compute_height().
##    Si cambias uno aquí, cámbialo también allá — o refactoriza para llamar a get_island_mask().
const MASK_ELIPSE_X: float     = 1.3   ## Aplana la elipse en X (islas horizontalmente anchas)
const MASK_ELIPSE_Z: float     = 0.9   ## Comprime en Z
const MASK_FALLOFF_WIDTH: float = 0.28  ## Ancho de la transición tierra→mar (mayor = bordes más suaves)

## Margen mínimo entre cualquier cayo y el borde del mapa (coordenadas normalizadas).
## Impide cayos cortados por el borde del heightmap.
const BORDER_MARGIN: float = 0.12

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

var islands: Array[Dictionary] = []      ## Islas principales (jugador + IA futura)
var cay_islands: Array[Dictionary] = []  ## Cayos/micro-islas (solo terreno + árboles)
var all_land: Array[Dictionary] = []     ## Cache: islands + cay_islands → solo para heightmap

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

	# Sincronizar all_land (sin cayos todavía)
	all_land.clear()
	all_land.append_array(islands)

	if OS.is_debug_build():
		print("[IslandGen] 🏝️ %d isla(s) principal(es) generada(s)" % islands.size())

## Devuelve la máscara de isla combinada para un punto normalizado (nx, nz).
## coast_noise_a/b se usan para hacer los bordes orgánicos.
func get_island_mask(nx: float, nz: float, coast_noise_a: float, coast_noise_b: float) -> float:
	var max_mask: float = 0.0
	for island in islands:
		var cx: float = nx - island.center.x
		var cz: float = nz - island.center.y
		# Elipse ligera para islas no perfectamente circulares
		var dist := sqrt(cx * cx * MASK_ELIPSE_X + cz * cz * MASK_ELIPSE_Z) * 2.0
		var island_radius: float = (island.radius * 2.0) + coast_noise_a + coast_noise_b
		var mask := clampf((island_radius - dist) / MASK_FALLOFF_WIDTH, 0.0, 1.0)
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

## Genera 4-6 cayos/micro-islas alrededor de la isla del jugador (id=0).
## Debe llamarse DESPUÉS de generate().
## min_dist / max_dist: distancia normalizada desde el centro del jugador.
func generate_cays(seed_val: int, count: int = -1, min_dist: float = 0.40, max_dist: float = 0.52, min_radius: float = 0.13, max_radius: float = 0.20) -> void:
	cay_islands.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 55555

	var actual_count: int = count if count > 0 else rng.randi_range(4, 6)

	# Centro de la isla del jugador (normalizado)
	var player_center: Vector2 = islands[0].center if not islands.is_empty() else Vector2(0.5, 0.5)

	if OS.is_debug_build():
		print("═══════════════════════════════════════")
		print("  🌊 GENERANDO CAYOS / MICRO-ISLAS")
		print("  Centro jugador (norm): (%.3f, %.3f)" % [player_center.x, player_center.y])
		print("  Cantidad a generar: %d" % actual_count)
		print("═══════════════════════════════════════")

	var base_angle_step: float = TAU / float(actual_count)
	var next_id: int = islands.size()

	for i in range(actual_count):
		# Ángulo distribuido uniformemente + jitter
		var angle: float = base_angle_step * float(i) + rng.randf_range(-base_angle_step * 0.35, base_angle_step * 0.35)
		var dir_x: float = cos(angle)
		var dir_z: float = sin(angle)

		# ── Distancia máxima segura en esta dirección ──────────────────────
		# Calcula cuánto puede avanzar el rayo antes de tocar el margen (0.12)
		# así nunca un cayo queda pegado al borde del mapa.
		var border_margin: float = BORDER_MARGIN
		var safe_dist: float = max_dist
		if abs(dir_x) > 0.001:
			var d_x: float = ((1.0 - border_margin) - player_center.x) / dir_x if dir_x > 0.0 \
							else (player_center.x - border_margin) / (-dir_x)
			safe_dist = minf(safe_dist, d_x)
		if abs(dir_z) > 0.001:
			var d_z: float = ((1.0 - border_margin) - player_center.y) / dir_z if dir_z > 0.0 \
							else (player_center.y - border_margin) / (-dir_z)
			safe_dist = minf(safe_dist, d_z)

		# Garantizar que max efectivo >= min_dist (puede ocurrir si el player está muy al borde)
		var effective_max: float = maxf(min_dist + 0.01, safe_dist)
		var dist_norm: float = rng.randf_range(min_dist, effective_max)

		var cay_center := Vector2(
			player_center.x + dir_x * dist_norm,
			player_center.y + dir_z * dist_norm
		)

		# Clamp de seguridad (no debería actuar si el cálculo anterior es correcto)
		cay_center.x = clampf(cay_center.x, border_margin, 1.0 - border_margin)
		cay_center.y = clampf(cay_center.y, border_margin, 1.0 - border_margin)

		# Radio pequeño → islote de ~40-60m de diámetro
		var cay_radius: float = rng.randf_range(min_radius, max_radius)

		var cay: Dictionary = {
			"id": next_id + i,
			"center": cay_center,
			"radius": cay_radius,
			"biome": "temperate",
			"type": "cay",
			"lord": "",
			"aggression": rng.randf_range(0.4, 0.9),
			"economy": 0.2,
			"expansion": 0.1,
		}

		cay_islands.append(cay)
		# ❌ NO se agrega a islands[] — los cayos son ciudádanos de segunda clase en el ecosistema
		#    Solo el heightmap los necesita (via all_land)

		if OS.is_debug_build():
			var dist_from_player_norm: float = Vector2(cay_center).distance_to(player_center)
			var aggr_str: String = "baja" if cay.aggression < 0.5 else ("media" if cay.aggression < 0.75 else "alta")
			print(
				"  🪸 Cayo #%d → pos_norm=(%.3f, %.3f) | dist_norm=%.3f | radio=%.3f | agresión=%s (%.2f)" % [
					i + 1,
					cay_center.x, cay_center.y,
					dist_from_player_norm,
					cay_radius,
					aggr_str,
					cay.aggression,
				]
			)

	if OS.is_debug_build():
		print("  ✅ Total islas en escena: %d principal(es) + %d cayos" % [islands.size(), cay_islands.size()])
		print("═══════════════════════════════════════")

	# Actualizar all_land para que el heightmap incluya los cayos
	all_land.clear()
	all_land.append_array(islands)
	all_land.append_array(cay_islands)

## Devuelve las posiciones de cayos en coordenadas de mundo dado el grid_size.
func get_cay_world_positions(grid_size: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for cay in cay_islands:
		var c: Vector2 = cay.center
		result.append(Vector3(c.x * float(grid_size), 0.0, c.y * float(grid_size)))
	return result

## Distancia al centro de isla más cercana (normalizada, 0=en el centro).
func get_nearest_island_center_dist(nx: float, nz: float) -> float:
	var min_dist := 999.0
	for island in islands:
		min_dist = minf(min_dist, Vector2(nx, nz).distance_to(island.center))
	## × 2.0: la distancia entre centros de islas en espacio normalizado ronda 0.0–0.5,
	## el factor lleva el resultado al rango 0.0–1.0 para simplificar comparaciones externas.
	return min_dist * 2.0
