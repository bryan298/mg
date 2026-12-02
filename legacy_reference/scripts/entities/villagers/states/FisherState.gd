class_name FisherState
extends WorkerState
## Pescador: va a la orilla cerca de su cabaña, pesca con caña y lleva el pescado
## a la cabaña (y de ahí al granero, como los demás oficios de WorkerState).
##
## El lugar de pesca es un punto de tierra seca a 1–2,5 m del agua (mar o lago),
## buscado en círculos alrededor de la cabaña. Cada intento dura FISH_DURATION
## (con la eficiencia del aldeano) y da 0–3 pescados según la estación: el verano
## es la mejor época, el invierno la peor. Antes en una isla no se podía pescar:
## "fish" figuraba como comida pero nadie la producía.

const FISH_DURATION: float = 14.0
const SEASON_YIELD: Array[float] = [1.0, 1.25, 0.9, 0.5]   ## primavera … invierno
const SHORE_SEARCH_RADIUS: float = 26.0

var _fish_timer: float = 0.0
var _water_point: Vector3 = Vector3.ZERO
var _rng := RandomNumberGenerator.new()

func _get_resource_key() -> String: return "fish"
func _get_emoji() -> String: return "🐟"
func _get_skill_id() -> String: return "fisher"
func _get_default_max() -> int: return 30
func _get_walk_timeout() -> float: return 45.0
func _get_work_radius() -> float: return SHORE_SEARCH_RADIUS
func _get_transport_threshold() -> int: return 10

func _get_search_enum() -> int: return villager.State.FISHER_SEARCH
func _get_walk_enum() -> int: return villager.State.FISHER_WALK
func _get_action_enum() -> int: return villager.State.FISHER_FISH
func _get_return_enum() -> int: return villager.State.FISHER_RETURN

func _get_search_name() -> String: return "FISHER_SEARCH"
func _get_walk_name() -> String: return "FISHER_WALK"
func _get_action_name() -> String: return "FISHER_FISH"
func _get_return_name() -> String: return "FISHER_RETURN"

func _get_no_resource_alert() -> String: return "🐟 La cabaña del pescador no tiene orilla cerca — tiene que estar junto al agua"
func _get_hut_full_alert() -> String: return "⚠️ Cabaña del pescador llena — construye un Granero"
func _get_no_storage_alert() -> String: return "⚠️ Construye un Granero para guardar el pescado"
func _get_storage_deposit_msg(deposited: int) -> String:
	return "📦 %s llevó 🐟×%d al granero" % [villager.villager_name, deposited]

func _worker_exit_cleanup() -> void:
	_rod(false)

## ¿Es agua en este punto? (mar o lago)
func _is_water(w: Node, x: float, z: float) -> bool:
	if w.has_method("is_water_at") and w.is_water_at(x, z): return true
	return w.has_method("is_lake_at") and w.is_lake_at(x, z)

## Punto de orilla seca más cercano a `center` (cacheado en la cabaña).
static func find_shore_spot(w: Node, center: Vector3, radius: float, is_water: Callable) -> Dictionary:
	var best := {}
	var best_d := INF
	for ring in range(2, int(radius) + 1, 2):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var p := Vector3(center.x + cos(a) * ring, 0.0, center.z + sin(a) * ring)
			if not is_water.call(p.x, p.z): continue
			# Retroceder hacia la cabaña hasta pisar seco: esa es la orilla
			var dir := Vector3(-cos(a), 0.0, -sin(a))
			for step in range(1, 10):
				var q := p + dir * (0.5 * step)
				if not is_water.call(q.x, q.z):
					var stand := q + dir * 0.5          # medio paso adentro: no se moja
					var d := center.distance_to(stand)
					if d < best_d:
						best_d = d
						best = {"stand": stand, "water": p}
					break
		if not best.is_empty() and ring > 6:
			return best
	return best

func _search_resource() -> bool:
	var hut = villager.workplace_ref
	var w = villager._world
	if hut == null or w == null: return false
	var spot: Dictionary = hut.get_meta("fishing_spot") if hut.has_meta("fishing_spot") else {}
	if spot.is_empty():
		spot = find_shore_spot(w, hut.position, SHORE_SEARCH_RADIUS, func(x, z): return _is_water(w, x, z))
		if spot.is_empty(): return false
		hut.set_meta("fishing_spot", spot)
	# Cada pescador se para en un lugar un poco distinto de la misma orilla
	var stand: Vector3 = spot.stand
	var off := Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5))
	var cand := stand + off
	if _is_water(w, cand.x, cand.z): cand = stand
	cand.y = w.get_height(cand.x, cand.z)
	villager._target_pos = cand
	_water_point = spot.water
	return true

## Pescado de un intento: 0–3 según la suerte y la estación.
static func catch_amount(roll: float, season: int) -> int:
	var f: float = SEASON_YIELD[clampi(season, 0, 3)]
	var base: float = roll * 3.4 * f         # promedio ~1,7 en primavera
	return clampi(int(floor(base)), 0, 3)

func _do_work_action(delta: float) -> Dictionary:
	if _fish_timer == 0.0:
		_rod(true)
		_face_water()
	_fish_timer += delta * get_efficiency()
	if _fish_timer < FISH_DURATION:
		return {}
	_fish_timer = 0.0
	var season: int = int(villager._gm.season) if villager._gm else 0
	var caught := catch_amount(_rng.randf(), season)
	if caught <= 0:
		# Nada esta vez: sigue intentando en el mismo lugar
		return {}
	_rod(false)
	return {"amount": caught}

func _face_water() -> void:
	if _water_point == Vector3.ZERO: return
	var d := _water_point - villager.global_position
	if Vector2(d.x, d.z).length() > 0.1:
		villager.rotation.y = atan2(d.x, d.z)

## La caña: una vara de 2 m que sale del costado hacia adelante y arriba, con la
## línea que cae al agua. Cuelga del cuerpo (no de la mano): el aldeano está quieto.
func _rod(on: bool) -> void:
	var existing := villager.get_node_or_null("CanaPesca")
	if not on:
		if existing: existing.queue_free()
		return
	if existing: return
	var root := Node3D.new()
	root.name = "CanaPesca"
	villager.add_child(root)
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.45, 0.33, 0.20)
	mat_wood.roughness = 0.8
	var grip := Vector3(0.22, 0.95, 0.18)
	var tip := Vector3(0.30, 2.30, 2.40)
	var rod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.022
	cm.height = grip.distance_to(tip)
	cm.radial_segments = 6
	rod.mesh = cm
	rod.material_override = mat_wood
	rod.position = (grip + tip) * 0.5
	rod.basis = Basis(Quaternion(Vector3.UP, (tip - grip).normalized()))
	root.add_child(rod)
	# La línea baja desde la punta hasta el agua (o el fondo, que queda bajo el agua)
	var tip_w: Vector3 = villager.global_transform * tip
	var bottom: float = tip_w.y - 2.4
	var w = villager._world
	if w:
		bottom = maxf(w.get_height(tip_w.x, tip_w.z), float(w.sea_level) - 0.3)
	var drop := clampf(tip_w.y - bottom, 0.4, 3.2)
	var line := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.003
	lm.bottom_radius = 0.003
	lm.height = drop
	lm.radial_segments = 4
	line.mesh = lm
	var mat_line := StandardMaterial3D.new()
	mat_line.albedo_color = Color(0.85, 0.82, 0.72)
	line.material_override = mat_line
	line.position = tip + Vector3(0.0, -drop * 0.5, 0.0)
	root.add_child(line)

func _handle_overflow(leftover: int) -> void:
	var fm = villager.fm
	if fm and fm.has_method("add_food_to_village"):
		var added: int = fm.add_food_to_village("fish", leftover)
		var overflow: int = leftover - added
		if overflow > 0 and villager._work:
			villager._work.spawn_food_pile(villager.global_position, "fish", overflow)
	elif villager._gm:
		villager._gm.add_resource("fish", leftover)
