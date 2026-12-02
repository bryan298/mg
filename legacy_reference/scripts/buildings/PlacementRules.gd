class_name PlacementRules
extends RefCounted
## Reglas de colocación compartidas por parcelas, empalizadas y edificios.
## Antes las parcelas no validaban nada (se podían marcar en el mar, encima de
## casas o con área cero) y las empalizadas ignoraban lo ya construido.

const WALL_TYPES: Array[String] = ["palisade", "palisade_post", "palisade_gate"]

## Tierra firme y por encima de la pleamar (si hay TideSystem).
static func is_dry_land(tree: SceneTree, world: Node, pos: Vector3) -> bool:
	if world == null: return true
	if world.has_method("is_water_at") and world.is_water_at(pos.x, pos.z):
		return false
	var tide = tree.get_first_node_in_group("tide_system") if tree else null
	if tide and not tide.is_buildable_height(pos.x, pos.z):
		return false
	return true

## ¿Hay un edificio u obra a menos de `radius` (sin contar caminos ni los tipos ignorados)?
static func near_building(bm: Node, pos: Vector3, radius: float, ignore_types: Array = []) -> bool:
	if bm == null: return false
	var p2 := Vector2(pos.x, pos.z)
	for b in bm.placed_buildings:
		if not b.active or b.type == "road" or b.type in ignore_types: continue
		if p2.distance_to(Vector2(b.position.x, b.position.z)) < radius:
			return true
	if "construction_sites" in bm:
		for s in bm.construction_sites:
			if s.type in ignore_types: continue
			if p2.distance_to(Vector2(s.position.x, s.position.z)) < radius:
				return true
	return false

static func polygon_area(pts: Array) -> float:
	var a := 0.0
	for i in pts.size():
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[(i + 1) % pts.size()]
		a += p.x * q.z - q.x * p.z
	return absf(a) * 0.5

static func _segments_cross(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> bool:
	var A := Vector2(a.x, a.z); var B := Vector2(b.x, b.z)
	var C := Vector2(c.x, c.z); var D := Vector2(d.x, d.z)
	return Geometry2D.segment_intersects_segment(A, B, C, D) != null

## Cuadrilátero con lados que se cruzan (forma de moño).
static func is_self_intersecting(pts: Array) -> bool:
	if pts.size() != 4: return false
	return _segments_cross(pts[0], pts[1], pts[2], pts[3]) or _segments_cross(pts[1], pts[2], pts[3], pts[0])

static func point_in_polygon(pos: Vector3, pts: Array) -> bool:
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(p.x, p.z))
	return Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), poly)

## Devuelve "" si la parcela es válida, o el motivo para mostrarle al jugador.
static func validate_plot(tree: SceneTree, world: Node, bm: Node, corners: Array, house_pos: Vector3, min_area: float = 20.0) -> String:
	if corners.size() != 4: return "La parcela necesita cuatro esquinas."
	if is_self_intersecting(corners): return "Los lados de la parcela se cruzan."
	if polygon_area(corners) < min_area: return "La parcela es demasiado chica (mínimo %d m²)." % int(min_area)
	for c in corners + [house_pos]:
		if not is_dry_land(tree, world, c):
			return "Una parte de la parcela cae en el agua o donde llega la pleamar."
	if bm:
		for b in bm.placed_buildings:
			if not b.active or b.type == "road": continue
			if point_in_polygon(b.position, corners):
				return "La parcela se superpone con %s." % b.data.get("name", b.type)
		if near_building(bm, house_pos, 3.5):
			return "La casa de la parcela queda pegada a otro edificio."
	return ""
