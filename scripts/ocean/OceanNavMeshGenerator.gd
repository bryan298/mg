extends Node3D

## ═══════════════════════════════════════════════════════════════════
##  OceanNavMeshGenerator — NavMesh plano sobre el océano
##
##  Genera un NavigationRegion3D con capa 2 (bit 1) que cubre toda
##  el área de agua del mapa, más una franja de playa (BEACH_OVERLAP_M)
##  que hace overlap con el NavMesh de tierra (capa 1) para que
##  NavigationServer pueda conectar ambas superficies automáticamente.
##
##  Capas de navegación:
##    Capa 1 (bits=1): tierra / isla  → aldeanos, jugador
##    Capa 2 (bits=2): océano         → barcos, bandidos navegando
##
##  Conexión tierra↔océano:
##    En la zona de playa, el ocean NavMesh incluye polígonos a la
##    altura real del terreno. Como el land NavMesh también llega
##    hasta la orilla, NavigationServer los conecta via
##    edge_connection_margin (8 m por defecto en ambas regiones).
##
##  Uso desde código:
##    # Para un NavigationAgent3D que navega por mar:
##    agent.navigation_layers = 2
##    # Para uno que puede usar ambas superficies (anfibio/dock):
##    agent.navigation_layers = 3
## ═══════════════════════════════════════════════════════════════════

## Tamaño de celda en metros — 10m es suficiente para navegación marítima
## (menos llamadas a is_water_at y get_height → mucho más rápido).
const OCEAN_CELL_SIZE: float      = 10.0

## Metros de terreno terrestre incluidos en el ocean NavMesh
## para que sus bordes queden cerca del land NavMesh → auto-conexión.
const BEACH_OVERLAP_M: float      = 12.0

## Margen desde el borde absoluto del mapa (igual que land NavMesh).
const BORDER_MARGIN:   float      = 8.0

## Bit 1 = capa 2 de Godot Navigation (land NavMesh usa capa 1 = bit 0).
const OCEAN_NAV_LAYER: int        = 2

## Radio del agente (barco es más ancho que una persona).
const AGENT_RADIUS:    float      = 1.5
const AGENT_HEIGHT:    float      = 2.5
const AGENT_MAX_SLOPE: float      = 8.0   ## Océano casi plano; algo de tolerancia por las olas

## Cuántos metros puede haber entre bordes de NavMesh para que
## NavigationServer los considere "conectados" automáticamente.
const EDGE_MARGIN:     float      = 10.0

var _world:      Node3D                = null
var _nav_region: NavigationRegion3D   = null

# ──────────────────────────────────────────────────────────────────

func initialize(world_ref: Node3D = null) -> void:
	"""Punto de entrada. Llamar después de generate_world() y del land NavMesh."""
	if world_ref:
		_world = world_ref

	if not _world:
		var svc := get_node_or_null("/root/Services")
		if svc:
			svc.inject(self, {"_world": "world_generator"})
	if not _world:
		_world = get_tree().get_first_node_in_group("world")

	if not _world:
		push_warning("[OceanNav] ⚠️ Sin referencia al mundo — NavMesh de océano cancelado")
		return

	_generate()

# ──────────────────────────────────────────────────────────────────

func _generate() -> void:
	var t_start := Time.get_ticks_msec()

	# ── Parámetros del mapa ──────────────────────────────────────
	var gs:  int   = int(_world.get("grid_size"))  if "grid_size"  in _world else 500
	var sea: float = float(_world.get("sea_level")) if "sea_level" in _world else 0.0

	var cell:         float = OCEAN_CELL_SIZE
	var margin:       float = BORDER_MARGIN
	var beach_cells:  int   = ceili(BEACH_OVERLAP_M / cell)  # radio de búsqueda en celdas
	var grid_w:       int   = int((float(gs) - margin * 2.0) / cell)
	var grid_h:       int   = int((float(gs) - margin * 2.0) / cell)
	var total_v:      int   = (grid_w + 1) * (grid_h + 1)

	# ── Paso 1: mapa de agua ─────────────────────────────────────
	# is_water_at() cubre océano Y lagos; excluimos después los lagos
	# si el mundo tiene is_lake_at().
	var water_map := PackedByteArray()
	water_map.resize(total_v)

	for gz in range(grid_h + 1):
		for gx in range(grid_w + 1):
			var wx: float = margin + gx * cell
			var wz: float = margin + gz * cell
			var is_w: bool = _world.is_water_at(wx, wz) if _world.has_method("is_water_at") else false
			# Excluir lagos (son interiores, no océano navegable)
			if is_w and _world.has_method("is_lake_at"):
				if _world.is_lake_at(wx, wz):
					is_w = false
			water_map[gz * (grid_w + 1) + gx] = 1 if is_w else 0

	# ── Paso 2: altura y navegabilidad de cada vértice ───────────
	var heights   := PackedFloat32Array(); heights.resize(total_v)
	var navigable := PackedByteArray();    navigable.resize(total_v)

	for gz in range(grid_h + 1):
		for gx in range(grid_w + 1):
			var idx     := gz * (grid_w + 1) + gx
			var wx: float = margin + gx * cell
			var wz: float = margin + gz * cell
			var is_water: bool = water_map[idx] == 1

			if is_water:
				# ── Océano: plano a sea_level ─────────────────────
				heights[idx]   = sea
				navigable[idx] = 1
			else:
				# ── Tierra: incluir solo si está cerca del agua ───
				# → franja de playa que conecta con el land NavMesh
				var near_water: bool = false
				var r: int = beach_cells
				for dz in range(-r, r + 1):
					if near_water: break
					var nz := gz + dz
					if nz < 0 or nz > grid_h: continue
					for dx in range(-r, r + 1):
						var nx := gx + dx
						if nx < 0 or nx > grid_w: continue
						if water_map[nz * (grid_w + 1) + nx] == 1:
							near_water = true
							break

				if near_water:
					# Usar la altura real del terreno (no sea_level)
					# → los bordes quedan a la misma Y que el land NavMesh
					var h: float = _world.get_height(wx, wz) if _world.has_method("get_height") else sea
					heights[idx]   = h
					navigable[idx] = 1
				else:
					heights[idx]   = sea
					navigable[idx] = 0   # interior de la isla: no incluir

	# ── Paso 3: construir vértices y polígonos ───────────────────
	var vertices  := PackedVector3Array()
	var polygons: Array[PackedInt32Array] = []
	vertices.resize(0)

	for gz in range(grid_h):
		for gx in range(grid_w):
			var tl := gz       * (grid_w + 1) + gx
			var tr := gz       * (grid_w + 1) + (gx + 1)
			var bl := (gz + 1) * (grid_w + 1) + gx
			var br := (gz + 1) * (grid_w + 1) + (gx + 1)

			# Solo generar quad si TODOS los 4 vértices son navegables
			if not (navigable[tl] == 1 and navigable[tr] == 1
				and navigable[bl] == 1 and navigable[br] == 1):
				continue

			var wx: float = margin + gx * cell
			var wz: float = margin + gz * cell
			var bi: int   = vertices.size()

			vertices.append(Vector3(wx,        heights[tl], wz))
			vertices.append(Vector3(wx + cell, heights[tr], wz))
			vertices.append(Vector3(wx,        heights[bl], wz + cell))
			vertices.append(Vector3(wx + cell, heights[br], wz + cell))

			polygons.append(PackedInt32Array([bi,   bi+2, bi+1]))
			polygons.append(PackedInt32Array([bi+1, bi+2, bi+3]))

	# ── Paso 4: armar NavigationRegion3D ────────────────────────
	if vertices.size() == 0:
		push_warning("[OceanNav] ⚠️ Sin polígonos navegables — ¿mapa sin océano?")
		return

	var nav_mesh := NavigationMesh.new()
	nav_mesh.cell_size       = 0.5
	nav_mesh.cell_height     = 0.25
	nav_mesh.agent_radius    = AGENT_RADIUS
	nav_mesh.agent_height    = AGENT_HEIGHT
	nav_mesh.agent_max_slope = AGENT_MAX_SLOPE
	nav_mesh.agent_max_climb = 0.4
	# NOTA: edge_connection_margin NO existe en NavigationMesh (Godot 4).
	# Se configura a nivel de mapa vía NavigationServer3D después del add_child.
	nav_mesh.vertices = vertices
	for poly in polygons:
		nav_mesh.add_polygon(poly)

	_nav_region = NavigationRegion3D.new()
	_nav_region.name              = "OceanNavRegion"
	_nav_region.navigation_layers = OCEAN_NAV_LAYER  ## bit 1 = capa 2
	_nav_region.navigation_mesh   = nav_mesh
	add_child(_nav_region)

	# Aplicar edge_connection_margin DIFERIDO — no bloquea el hilo principal
	# (el mapa se registra al final del frame actual)
	call_deferred("_set_ocean_edge_margin")

	var elapsed := Time.get_ticks_msec() - t_start
	print("[OceanNav] 🌊 NavMesh océano: %d vértices, %d polígonos — capa %d — (%d ms)" % [
		vertices.size(), polygons.size(), OCEAN_NAV_LAYER, elapsed])

func _set_ocean_edge_margin() -> void:
	if not is_instance_valid(_nav_region): return
	var nav_map: RID = _nav_region.get_navigation_map()
	if nav_map.is_valid():
		NavigationServer3D.map_set_edge_connection_margin(nav_map, EDGE_MARGIN)

# ──────────────────────────────────────────────────────────────────
#  API pública
# ──────────────────────────────────────────────────────────────────

## Retorna el NavigationRegion3D del océano (para debug o extensiones).
func get_nav_region() -> NavigationRegion3D:
	return _nav_region

## ¿El punto 3D está dentro del NavMesh de océano?
func is_ocean_navigable(world_pos: Vector3) -> bool:
	if not is_instance_valid(_nav_region) or not _nav_region.navigation_mesh:
		return false
	var nav_map := _nav_region.get_navigation_map()
	if nav_map == RID():
		return false
	var closest := NavigationServer3D.map_get_closest_point(nav_map, world_pos)
	return world_pos.distance_to(closest) < 4.0

## Devuelve el punto más cercano en el NavMesh de océano a una posición dada.
## Útil para anclar agentes navales a la superficie de navegación.
func get_closest_ocean_point(world_pos: Vector3) -> Vector3:
	if not is_instance_valid(_nav_region) or not _nav_region.navigation_mesh:
		return world_pos
	var nav_map := _nav_region.get_navigation_map()
	if nav_map == RID():
		return world_pos
	return NavigationServer3D.map_get_closest_point(nav_map, world_pos)
