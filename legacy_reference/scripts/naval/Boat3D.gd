class_name Boat3D
extends Node3D
## Entidad visual e interactiva de un barco en el mundo.
## Seleccionable con clic izquierdo desde la cámara RTS.
## La física de flotación la maneja BoatPhysics.
## Los datos y estado están en BoatInstance (referenciado via `boat`).

# ── Referencias ───────────────────────────────────────────────────────────────
var boat: BoatInstance = null
var _physics: BoatPhysics = null

# ── Nodos internos ────────────────────────────────────────────────────────────
var _hull: MeshInstance3D = null
var _mast: MeshInstance3D = null
var _sail: MeshInstance3D = null
var _selection_circle: MeshInstance3D = null
## Partículas de estela (solo activas cuando se mueve)
var _wake_particles: GPUParticles3D = null

# ── Estado de selección ───────────────────────────────────────────────────────
var is_selected: bool = false :
	set(v):
		is_selected = v
		_update_selection_visual()

# ── Estado de hundimiento ─────────────────────────────────────────────────────
var _is_sinking: bool = false
var _sink_timer: float = 0.0
const SINK_DURATION: float = 3.0

# ── Señales ───────────────────────────────────────────────────────────────────
signal clicked(boat_node: Boat3D)

# ── Ciclo de vida ─────────────────────────────────────────────────────────────

func _ready() -> void:
	_physics = BoatPhysics.new(self)
	_build_mesh()
	if is_instance_valid(boat) and boat.enemy:
		_paint_enemy(self)
	_build_selection_circle()
	_build_wake_particles()
	add_to_group("boats")

	# Área de clic para selección RTS
	_setup_click_area()

func _process(delta: float) -> void:
	if not is_instance_valid(boat):
		return

	if _is_sinking:
		_tick_sinking(delta)
		return

	# Flotación y movimiento
	var arrived: bool = _physics.update(delta, boat)
	if arrived:
		_on_arrived_at_target()

	# Estela: activa solo al moverse
	if _wake_particles:
		_wake_particles.emitting = boat.move_target != Vector3.ZERO

# ── Construcción del mesh ─────────────────────────────────────────────────────

func _build_mesh() -> void:
	# Intentar cargar modelo GLB
	var model_path: String = _get_model_path()
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		if packed:
			var model: Node3D = packed.instantiate()
			add_child(model)
			return

	# Fallback: mesh procedural según tipo de barco
	_build_procedural_mesh()

func _get_model_path() -> String:
	if not is_instance_valid(boat):
		return ""
	match boat.boat_type:
		"merchant_boat": return "res://assets/boats/merchant_boat.glb"
		"warship":       return "res://assets/boats/warship.glb"
	return ""

func _build_procedural_mesh() -> void:
	if not is_instance_valid(boat):
		return

	# Casco (cuerpo principal)
	_hull = MeshInstance3D.new()
	var hull_mesh := BoxMesh.new()
	var is_warship: bool = boat.boat_type == "warship"
	hull_mesh.size = Vector3(2.4, 0.7, 5.0) if not is_warship else Vector3(3.0, 0.9, 6.5)
	_hull.mesh = hull_mesh
	_hull.position.y = 0.35

	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.35, 0.22, 0.12) if not is_warship else Color(0.2, 0.15, 0.1)
	_hull.material_override = hull_mat
	add_child(_hull)

	# Mástil
	_mast = MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.05
	mast_mesh.bottom_radius = 0.07
	mast_mesh.height = 4.5
	_mast.mesh = mast_mesh
	_mast.position = Vector3(0, 0.7 + 2.25, 0)

	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = Color(0.45, 0.3, 0.15)
	_mast.material_override = mast_mat
	add_child(_mast)

	# Vela
	_sail = MeshInstance3D.new()
	var sail_mesh := QuadMesh.new()
	sail_mesh.size = Vector2(2.0, 3.0)
	_sail.mesh = sail_mesh
	_sail.position = Vector3(0, 0.7 + 3.0, 0.05)

	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color(0.92, 0.88, 0.78) if not is_warship else Color(0.55, 0.15, 0.1)
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sail.material_override = sail_mat
	add_child(_sail)

func _build_selection_circle() -> void:
	_selection_circle = MeshInstance3D.new()
	var torus := TorusMesh.new()
	# Del tamaño del barco (tools/blender/salmar_barcos.py: coca de 11 m y de guerra de 15 m)
	var rad: float = 8.5 if is_instance_valid(boat) and boat.boat_type == "warship" else 6.5
	torus.inner_radius = rad - 0.25
	torus.outer_radius = rad
	torus.ring_segments = 24   # en Godot 4 es ring_segments: con ring_sections fallaba al crear cada barco
	torus.rings = 8
	_selection_circle.mesh = torus

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.9, 0.2, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	_selection_circle.material_override = mat
	_selection_circle.position.y = -0.3
	_selection_circle.visible = false
	add_child(_selection_circle)

func _build_wake_particles() -> void:
	_wake_particles = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.3, -1)
	pm.spread = 25.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0, -0.5, 0)
	pm.scale_min = 0.15
	pm.scale_max = 0.4
	pm.color = Color(1, 1, 1, 0.5)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var draw_pass_mat := StandardMaterial3D.new()
	draw_pass_mat.albedo_color = Color(1, 1, 1, 0.5)
	draw_pass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.surface_set_material(0, draw_pass_mat)

	_wake_particles.process_material = pm
	_wake_particles.draw_pass_1 = quad
	_wake_particles.amount = 20
	_wake_particles.lifetime = 1.5
	_wake_particles.position = Vector3(0, 0.1, 2.5)
	_wake_particles.emitting = false
	add_child(_wake_particles)

func _setup_click_area() -> void:
	var area := Area3D.new()
	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(3.5, 2.0, 7.0)
	col.shape = box_shape
	col.position.y = 0.5
	area.add_child(col)
	area.input_event.connect(_on_area_input_event)
	add_child(area)

# ── Callbacks ─────────────────────────────────────────────────────────────────

func _on_area_input_event(_camera: Camera3D, event: InputEvent,
		_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			clicked.emit(self)
			get_viewport().set_input_as_handled()

func _on_arrived_at_target() -> void:
	# BoatManager escucha esta señal para procesar la lógica de misión
	pass  # Se conecta desde BoatManager

# ── Hundimiento ───────────────────────────────────────────────────────────────

func begin_sinking() -> void:
	_is_sinking = true
	_sink_timer = 0.0
	if is_instance_valid(boat):
		boat.state = BoatInstance.State.SUNK

func _tick_sinking(delta: float) -> void:
	_sink_timer += delta
	if _physics:
		_physics.apply_sinking_tilt(delta)
	if _sink_timer >= SINK_DURATION:
		queue_free()

# ── Visual de selección ───────────────────────────────────────────────────────

func _update_selection_visual() -> void:
	if is_instance_valid(_selection_circle):
		_selection_circle.visible = is_selected

## Velas negras: un barco de incursión se reconoce de lejos. Oscurece todo lo claro
## (velas, cuerdas) y deja el casco algo más negro.
func _paint_enemy(n: Node) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		if mi.material_override is StandardMaterial3D:
			# Barco provisorio (sin modelo): todo es material_override
			var om := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			om.albedo_color = Color(0.08, 0.07, 0.07) if om.albedo_color.v > 0.55 else om.albedo_color.darkened(0.45)
			mi.material_override = om
		elif mi.mesh:
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i) as StandardMaterial3D
				if m == null: continue
				var dm := m.duplicate() as StandardMaterial3D
				var nm := m.resource_name
				if nm.begins_with("Vela"):
					dm.albedo_color = Color(0.07, 0.06, 0.06)          # velas negras
				elif nm.begins_with("Estandarte"):
					dm.albedo_color = Color(0.45, 0.06, 0.05)          # estandarte rojo sangre
				else:
					dm.albedo_color = dm.albedo_color.darkened(0.35)
				mi.set_surface_override_material(i, dm)
	for ch in n.get_children():
		_paint_enemy(ch)
