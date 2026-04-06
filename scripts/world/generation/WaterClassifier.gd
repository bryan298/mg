class_name WaterClassifier
extends RefCounted
## Clasifica agua del mundo: ocean_mask, distancia al océano,
## distancia desde costa hacia océano (shore_dist), y detección de lagos.
## Extraído de WorldGenerator3D para responsabilidad única.

# ── Datos de clasificación ────────────────────────────────────────────────────
var ocean_mask: PackedByteArray
var ocean_dist: PackedByteArray    # Distancia en celdas al borde del océano (255 = lejos)
var shore_dist: PackedFloat32Array # Distancia desde costa hacia océano (pre-computada)
var lake_cells: Dictionary = {}    # Pre-calculadas en classify()

# ══════════════════════════════════════════════════════════════════════════════
# API Pública
# ══════════════════════════════════════════════════════════════════════════════

func get_ocean_dist(x: int, z: int, grid_size: int) -> int:
	var w: int = grid_size + 1
	var idx: int = z * w + x
	if idx < 0 or idx >= ocean_dist.size(): return 255
	if ocean_mask[idx] == 1: return 0 # Las celdas de océano tienen distancia 0
	return ocean_dist[idx]

func is_ocean_v(x: int, z: int, grid_size: int) -> bool:
	var w: int = grid_size + 1
	if x < 0 or x >= w or z < 0 or z >= w: return true
	var idx: int = z * w + x
	if idx < 0 or idx >= ocean_mask.size(): return true
	return ocean_mask[idx] == 1

func is_lake_at(wx: float, wz: float, heights: PackedFloat32Array,
		hw: int, cell_size: float, grid_size: int, sea_level: float) -> bool:
	var gx: int = clampi(int(wx / cell_size), 0, grid_size)
	var gz: int = clampi(int(wz / cell_size), 0, grid_size)
	var lidx: int = gz * hw + gx
	if lidx < 0 or lidx >= heights.size(): return false
	return heights[lidx] < sea_level and not is_ocean_v(gx, gz, grid_size)

# ══════════════════════════════════════════════════════════════════════════════
# Clasificación Principal
# ══════════════════════════════════════════════════════════════════════════════

func classify(heights: PackedFloat32Array, hw: int, grid_size: int,
		sea_level: float, island_gen) -> void:
	"""Ejecuta toda la clasificación de agua: ocean_mask, lagos, BFS distancias."""
	var gs: int = grid_size
	var w: int = gs + 1
	var total: int = w * w

	_build_ocean_mask(heights, hw, gs, w, total, sea_level)
	_detect_lakes(heights, hw, gs, w, sea_level, island_gen)
	_compute_ocean_dist(gs, w, total)
	_compute_shore_dist(gs, w, total)

# ══════════════════════════════════════════════════════════════════════════════
# Fases internas
# ══════════════════════════════════════════════════════════════════════════════

func _build_ocean_mask(heights: PackedFloat32Array, hw: int, gs: int,
		w: int, total: int, sea_level: float) -> void:
	ocean_mask = PackedByteArray()
	ocean_mask.resize(total)
	ocean_mask.fill(0)

	# Cola rápida con PackedInt32Array + índice de lectura
	var queue := PackedInt32Array()
	queue.resize(total) # Pre-alocar tamaño máximo
	var q_write: int = 0
	var q_read: int = 0

	# Semillas: bordes del mapa que están bajo el agua
	for i in range(w):
		if heights[i] < sea_level:
			ocean_mask[i] = 1; queue[q_write] = i; q_write += 1
		var bot: int = gs * w + i
		if heights[gs * hw + i] < sea_level and ocean_mask[bot] == 0:
			ocean_mask[bot] = 1; queue[q_write] = bot; q_write += 1
		var left: int = i * w
		if heights[i * hw] < sea_level and ocean_mask[left] == 0:
			ocean_mask[left] = 1; queue[q_write] = left; q_write += 1
		var right: int = i * w + gs
		if heights[i * hw + gs] < sea_level and ocean_mask[right] == 0:
			ocean_mask[right] = 1; queue[q_write] = right; q_write += 1

	# Flood-fill optimizado: sin crear arrays temporales
	while q_read < q_write:
		var idx: int = queue[q_read]; q_read += 1
		@warning_ignore("integer_division")
		var cz: int = idx / w
		var cx: int = idx % w

		# Vecino derecho
		if cx < gs:
			var ni: int = idx + 1
			if ocean_mask[ni] == 0 and heights[cz * hw + cx + 1] < sea_level:
				ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino izquierdo
		if cx > 0:
			var ni: int = idx - 1
			if ocean_mask[ni] == 0 and heights[cz * hw + cx - 1] < sea_level:
				ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino abajo
		if cz < gs:
			var ni: int = idx + w
			if ocean_mask[ni] == 0 and heights[(cz + 1) * hw + cx] < sea_level:
				ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1
		# Vecino arriba
		if cz > 0:
			var ni: int = idx - w
			if ocean_mask[ni] == 0 and heights[(cz - 1) * hw + cx] < sea_level:
				ocean_mask[ni] = 1; queue[q_write] = ni; q_write += 1

func _detect_lakes(heights: PackedFloat32Array, hw: int, gs: int,
		w: int, sea_level: float, island_gen) -> void:
	# Pre-calcular celdas de lago — solo cerca de islas (evita recorrer 1M celdas)
	lake_cells.clear()
	var raw_lake_cells: Dictionary = {}
	for island in island_gen.islands:
		var icx: int = int(island.center.x * float(gs))
		var icz: int = int(island.center.y * float(gs))
		var r: int = 250
		var lx0: int = maxi(0, icx - r)
		var lx1: int = mini(gs - 1, icx + r)
		var lz0: int = maxi(0, icz - r)
		var lz1: int = mini(gs - 1, icz + r)
		for lz in range(lz0, lz1):
			for lx in range(lx0, lx1):
				var is_lake: bool = false
				if heights[lz * hw + lx] < sea_level and ocean_mask[lz * w + lx] == 0: is_lake = true
				elif heights[lz * hw + lx + 1] < sea_level and ocean_mask[lz * w + lx + 1] == 0: is_lake = true
				elif heights[(lz + 1) * hw + lx] < sea_level and ocean_mask[(lz + 1) * w + lx] == 0: is_lake = true
				elif heights[(lz + 1) * hw + lx + 1] < sea_level and ocean_mask[(lz + 1) * w + lx + 1] == 0: is_lake = true
				if is_lake:
					raw_lake_cells[Vector2i(lx, lz)] = true

	# Filtrar micro-lagos: eliminar clusters de < MIN_LAKE_SIZE celdas
	const MIN_LAKE_SIZE: int = 60
	var visited: Dictionary = {}
	for cell in raw_lake_cells:
		if visited.has(cell): continue
		# Flood-fill para encontrar el cluster completo
		var cluster: Array[Vector2i] = []
		var ff_queue: Array[Vector2i] = [cell]
		while not ff_queue.is_empty():
			var c: Vector2i = ff_queue.pop_back()
			if visited.has(c): continue
			if not raw_lake_cells.has(c): continue
			visited[c] = true
			cluster.append(c)
			ff_queue.append(Vector2i(c.x + 1, c.y))
			ff_queue.append(Vector2i(c.x - 1, c.y))
			ff_queue.append(Vector2i(c.x, c.y + 1))
			ff_queue.append(Vector2i(c.x, c.y - 1))
		# Solo mantener lagos grandes
		if cluster.size() >= MIN_LAKE_SIZE:
			for lc in cluster:
				lake_cells[lc] = true

	# Elevar terreno en micro-lagos eliminados para que no queden hoyos visibles
	# NOTA: modifica heights in-place (PackedFloat32Array es por referencia)
	for cell in raw_lake_cells:
		if not lake_cells.has(cell):
			var cx: int = cell.x
			var cz: int = cell.y
			var cidx: int = cz * hw + cx
			if cidx >= 0 and cidx < heights.size():
				if heights[cidx] < sea_level:
					heights[cidx] = sea_level + 0.1

func _compute_ocean_dist(gs: int, w: int, total: int) -> void:
	# ═══ Pre-calcular distancia al borde oceánico (BFS) ═══
	const BEACH_MAX_DIST: int = 60
	ocean_dist = PackedByteArray()
	ocean_dist.resize(total)
	ocean_dist.fill(255)
	var bdist_q := PackedInt32Array()
	bdist_q.resize(total)
	var bd_w: int = 0
	var bd_r: int = 0
	# Semillas: celdas de TIERRA adyacentes al océano (dist=0)
	for idx in range(total):
		if ocean_mask[idx] == 1: continue # Solo celdas de tierra
		@warning_ignore("integer_division")
		var bz: int = idx / w
		var bx: int = idx % w
		var near_ocean := false
		if bx < gs and ocean_mask[idx + 1] == 1: near_ocean = true
		elif bx > 0 and ocean_mask[idx - 1] == 1: near_ocean = true
		elif bz < gs and ocean_mask[idx + w] == 1: near_ocean = true
		elif bz > 0 and ocean_mask[idx - w] == 1: near_ocean = true
		if near_ocean:
			ocean_dist[idx] = 0
			bdist_q[bd_w] = idx; bd_w += 1
	# BFS expandir (solo por tierra)
	while bd_r < bd_w:
		var bi: int = bdist_q[bd_r]; bd_r += 1
		var bd: int = ocean_dist[bi]
		if bd >= BEACH_MAX_DIST: continue
		@warning_ignore("integer_division")
		var bz2: int = bi / w
		var bx2: int = bi % w
		if bx2 < gs:
			var ni: int = bi + 1
			if ocean_dist[ni] == 255 and ocean_mask[ni] == 0:
				ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bx2 > 0:
			var ni: int = bi - 1
			if ocean_dist[ni] == 255 and ocean_mask[ni] == 0:
				ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bz2 < gs:
			var ni: int = bi + w
			if ocean_dist[ni] == 255 and ocean_mask[ni] == 0:
				ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1
		if bz2 > 0:
			var ni: int = bi - w
			if ocean_dist[ni] == 255 and ocean_mask[ni] == 0:
				ocean_dist[ni] = bd + 1; bdist_q[bd_w] = ni; bd_w += 1

func _compute_shore_dist(gs: int, w: int, total: int) -> void:
	# ═══ Pre-calcular shore_dist: BFS desde costa HACIA océano ═══
	shore_dist = PackedFloat32Array()
	shore_dist.resize(total)
	shore_dist.fill(9999.0)
	var sq := PackedInt32Array()
	sq.resize(total)
	var sq_w: int = 0
	var sq_r: int = 0
	# Semillas: celdas de OCÉANO adyacentes a TIERRA
	for idx in range(total):
		if ocean_mask[idx] != 1: continue
		@warning_ignore("integer_division")
		var sz2: int = idx / w
		var sx2: int = idx % w
		var near_land := false
		if sx2 < gs and ocean_mask[idx + 1] == 0: near_land = true
		elif sx2 > 0 and ocean_mask[idx - 1] == 0: near_land = true
		elif sz2 < gs and ocean_mask[idx + w] == 0: near_land = true
		elif sz2 > 0 and ocean_mask[idx - w] == 0: near_land = true
		if near_land:
			shore_dist[idx] = 0.0
			sq[sq_w] = idx; sq_w += 1
	const MAX_SHORE_DIST: int = 120
	while sq_r < sq_w:
		var si: int = sq[sq_r]; sq_r += 1
		var sd: float = shore_dist[si]
		if sd >= float(MAX_SHORE_DIST): continue
		@warning_ignore("integer_division")
		var sz3: int = si / w
		var sx3: int = si % w
		if sx3 < gs:
			var ni: int = si + 1
			if shore_dist[ni] > 9000.0 and ocean_mask[ni] == 1:
				shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sx3 > 0:
			var ni: int = si - 1
			if shore_dist[ni] > 9000.0 and ocean_mask[ni] == 1:
				shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sz3 < gs:
			var ni: int = si + w
			if shore_dist[ni] > 9000.0 and ocean_mask[ni] == 1:
				shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
		if sz3 > 0:
			var ni: int = si - w
			if shore_dist[ni] > 9000.0 and ocean_mask[ni] == 1:
				shore_dist[ni] = sd + 1.0; sq[sq_w] = ni; sq_w += 1
