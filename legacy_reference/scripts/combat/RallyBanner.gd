class_name RallyBanner
extends Node3D
## ═══════════════════════════════════════════════════════════════════════════
##  Estandarte de reunión (biblia de diseño, pilar 6)
## ═══════════════════════════════════════════════════════════════════════════
##  «Un estandarte de reunión que se clava donde la milicia tiene que formar.»
##  Tecla G (o el botón del panel de Defensa): aparece el estandarte siguiendo al
##  mouse; clic izquierdo lo clava, clic derecho o Esc cancela. La milicia que se
##  arma forma ahí y patrulla alrededor; si se mueve, la que ya estaba armada se
##  reagrupa. Antes formaba siempre en el cuartel (o en el campamento).
## ═══════════════════════════════════════════════════════════════════════════

static var current: RallyBanner = null

const MAX_RAY: float = 1500.0
const POLE_HEIGHT: float = 3.4
const AREA_RADIUS: float = 12.0          ## lo que patrulla la milicia (MilitiaState.PATROL_RADIUS)

var placed: bool = false
var banner_pos: Vector3 = Vector3.ZERO
var placing: bool = false
var _world: Node = null
var _gm: Node = null
var _visual: Node3D = null
var _ring: MeshInstance3D = null
var _cloth: MeshInstance3D = null
var _t: float = 0.0

func _ready() -> void:
	current = self
	add_to_group("rally_banner")
	_gm = get_node_or_null("/root/GameManager3D")
	_world = get_tree().get_first_node_in_group("world")
	_build_visual()
	_visual.visible = false

func _exit_tree() -> void:
	if current == self:
		current = null

# ── Reglas puras (GUT) ──────────────────────────────────────────────────────

## Dónde toca el suelo un rayo: avanza de a 1 m hasta quedar bajo el terreno y
## afina por bisección. height(x, z) es la altura del terreno. Vector3.INF si no toca.
static func ray_ground(from: Vector3, dir: Vector3, height: Callable, max_dist: float = MAX_RAY) -> Vector3:
	if dir.y >= 0.0: return Vector3.INF
	var prev := 0.0
	var t := 1.0
	while t <= max_dist:
		var p := from + dir * t
		if p.y <= float(height.call(p.x, p.z)):
			var lo := prev
			var hi := t
			for _i in 12:
				var mid := (lo + hi) * 0.5
				var q := from + dir * mid
				if q.y <= float(height.call(q.x, q.z)): hi = mid
				else: lo = mid
			var hit := from + dir * hi
			hit.y = float(height.call(hit.x, hit.z))
			return hit
		prev = t
		t += 1.0
	return Vector3.INF

## Dónde forma la milicia: el estandarte si está clavado, si no lo de siempre.
static func rally_point_or(fallback: Vector3) -> Vector3:
	if current and current.placed: return current.banner_pos
	return fallback

# ── Clavar ──────────────────────────────────────────────────────────────────

func start_placing() -> void:
	placing = true
	_visual.visible = true
	_ring.visible = true
	if _gm:
		_gm.game_notification.emit("🚩 Clavá el estandarte donde tiene que formar la milicia (clic derecho cancela).", "info")

func cancel_placing() -> void:
	placing = false
	_ring.visible = false
	if placed:
		_visual.global_position = banner_pos
	else:
		_visual.visible = false

func plant(pos: Vector3) -> void:
	placing = false
	placed = true
	banner_pos = pos
	_visual.visible = true
	_visual.global_position = pos
	_ring.visible = false
	_regroup_militia()
	if _gm:
		_gm.game_notification.emit("🚩 Estandarte clavado: la milicia formará acá.", "success")

func remove_banner() -> void:
	placed = false
	_visual.visible = false

## La milicia ya armada vuelve a formar en el estandarte.
func _regroup_militia() -> void:
	var svc = get_node_or_null("/root/Services")
	var vm = svc.villager_manager if svc else null
	if vm == null: return
	for v in vm.villagers:
		if not is_instance_valid(v) or not v.is_alive or not v.is_militia: continue
		# Los de una compañía siguen a su propio estandarte (Army).
		if Army.current and not Army.current.company_of(v.villager_name).is_empty(): continue
		var st = v.current_state
		if st is MilitiaState:
			st.regroup(banner_pos)

func _mouse_ground() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _world == null: return Vector3.INF
	var mouse := get_viewport().get_mouse_position()
	var w = _world
	return ray_ground(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse),
		func(x, z): return w.get_height(x, z))

func _process(delta: float) -> void:
	_t += delta
	if _cloth:
		_cloth.rotation.y = sin(_t * 2.1) * 0.18
		_cloth.rotation.z = sin(_t * 3.3) * 0.04
	if not placing: return
	if _world == null: _world = get_tree().get_first_node_in_group("world")
	var hit := _mouse_ground()
	if hit != Vector3.INF:
		_visual.global_position = hit

func _unhandled_input(event: InputEvent) -> void:
	if not placing: return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit := _mouse_ground()
			if hit != Vector3.INF and not (_world.has_method("is_water_at") and _world.is_water_at(hit.x, hit.z)):
				plant(hit)
			elif _gm:
				_gm.game_notification.emit("🚩 El estandarte va en tierra firme.", "warning")
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placing()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel_placing()
		get_viewport().set_input_as_handled()

# ── Aspecto ─────────────────────────────────────────────────────────────────

func _mat(c: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Estandarte"
	add_child(_visual)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.035; pm.bottom_radius = 0.05; pm.height = POLE_HEIGHT; pm.radial_segments = 8
	pole.mesh = pm
	pole.material_override = _mat(Color(0.36, 0.25, 0.15))
	pole.position.y = POLE_HEIGHT * 0.5
	_visual.add_child(pole)
	var tip := MeshInstance3D.new()
	var tm := SphereMesh.new()
	tm.radius = 0.07; tm.height = 0.14
	tip.mesh = tm
	tip.material_override = _mat(Color(0.95, 0.66, 0.23), 0.4)
	tip.position.y = POLE_HEIGHT + 0.05
	_visual.add_child(tip)
	# Travesaño y paño: azul de Salmar con una franja ámbar (el color de los faros)
	var bar := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.02; bm.bottom_radius = 0.02; bm.height = 1.0; bm.radial_segments = 6
	bar.mesh = bm
	bar.material_override = pole.material_override
	bar.rotation.z = PI * 0.5
	bar.position = Vector3(0.48, POLE_HEIGHT - 0.12, 0.0)
	_visual.add_child(bar)
	_cloth = MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.95, 1.35, 0.025)
	_cloth.mesh = cm
	var cloth_mat := _mat(Color(0.12, 0.22, 0.38))
	cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cloth.material_override = cloth_mat
	_cloth.position = Vector3(0.48, POLE_HEIGHT - 0.82, 0.0)
	_visual.add_child(_cloth)
	var band := MeshInstance3D.new()
	var bandm := BoxMesh.new()
	bandm.size = Vector3(0.97, 0.16, 0.03)
	band.mesh = bandm
	band.material_override = _mat(Color(0.95, 0.66, 0.23), 0.6)
	band.position = Vector3(0.0, -0.38, 0.0)
	_cloth.add_child(band)
	# Círculo de la zona que patrulla la milicia (solo mientras se elige el lugar)
	_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = AREA_RADIUS - 0.12
	rm.outer_radius = AREA_RADIUS + 0.12
	rm.rings = 64
	_ring.mesh = rm
	var ring_mat := _mat(Color(0.95, 0.66, 0.23, 0.55), 1.0)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = ring_mat
	_ring.position.y = 0.3
	_ring.visible = false
	_visual.add_child(_ring)

# ── Guardado ────────────────────────────────────────────────────────────────

func serialize() -> Dictionary:
	return {"placed": placed, "pos": [banner_pos.x, banner_pos.y, banner_pos.z]}

func deserialize(d: Dictionary) -> void:
	placed = bool(d.get("placed", false))
	var p: Array = d.get("pos", [0, 0, 0])
	banner_pos = Vector3(float(p[0]), float(p[1]), float(p[2])) if p.size() >= 3 else Vector3.ZERO
	placing = false
	if _visual:
		_visual.visible = placed
		if placed: _visual.global_position = banner_pos
