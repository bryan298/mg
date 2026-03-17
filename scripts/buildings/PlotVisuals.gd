class_name PlotVisuals
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  PlotVisuals.gd — Genera vallas de madera alrededor de parcelas
##  y posiciona la casa dentro del terreno
## ═══════════════════════════════════════════════════════════

const FENCE_POST_SPACING: float = 2.5 # Separación entre postes
const FENCE_HEIGHT: float = 0.6
const POST_RADIUS: float = 0.05
const BEAM_THICKNESS: float = 0.04

# Materiales cacheados (compartidos entre todas las parcelas)
static var _mat_wood_base: StandardMaterial3D = null
static var _mat_wood_dark: StandardMaterial3D = null

static func _get_mat(color: Color) -> StandardMaterial3D:
	"""Obtener material cacheado por color base, o crear uno nuevo si el color no es estándar."""
	if color == Color(0.40, 0.28, 0.16):
		if not _mat_wood_base:
			_mat_wood_base = StandardMaterial3D.new()
			_mat_wood_base.albedo_color = color
			_mat_wood_base.roughness = 0.9
		return _mat_wood_base
	elif color == Color(0.32, 0.22, 0.12):
		if not _mat_wood_dark:
			_mat_wood_dark = StandardMaterial3D.new()
			_mat_wood_dark.albedo_color = color
			_mat_wood_dark.roughness = 0.9
		return _mat_wood_dark
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		return mat


static func create_plot(plot_data: Dictionary, _world: Node3D = null) -> Node3D:
	"""Crear el nodo completo de la parcela: casa + valla + patio."""
	var root := Node3D.new()
	root.name = "Plot_House"
	
	var corners: Array = plot_data.get("corners", [])
	if corners.size() < 4: return root
	
	var house_pos: Vector3 = plot_data.get("house_pos", Vector3.ZERO)
	var _front_dir: Vector3 = plot_data.get("front_dir", Vector3.FORWARD)
	
	root.position = Vector3.ZERO # Usamos coordenadas globales
	
	# 1. Casa
	var house := Node3D.new()
	house.name = "House"
	house.position = house_pos
	# La casa debe mirar hacia AFUERA de la parcela (perpendicular al frente)
	# front_dir es paralelo al frente (P0→P1), pero la puerta debe apuntar
	# hacia el camino, es decir OPUESTO a la dirección de profundidad (P0→P3)
	var depth_dir: Vector3 = plot_data.get("corners", [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])[3] - plot_data.get("corners", [])[0]
	depth_dir.y = 0
	var face_dir: Vector3 = -depth_dir.normalized()  # Hacia afuera
	house.rotation.y = atan2(face_dir.x, face_dir.z)
	BuildingVisuals._try_load_model(house, BuildingVisuals.MODEL_HOUSE, 0.5)
	if house.get_child_count() == 0:
		BuildingVisuals.make_house(house, Color(0.85, 0.7, 0.4))
	root.add_child(house)
	
	# 2. Valla perimetral
	var fence := _create_fence(corners)
	root.add_child(fence)
	
	# 3. Puerta en el frente (hueco en la valla)
	# La valla ya tiene un hueco en el centro del frente
	
	# 4. Etiqueta
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.text = "🏠 Casa"
	lbl.position = house_pos + Vector3(0, 2.5, 0)
	lbl.font_size = 22
	lbl.pixel_size = 0.004
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.modulate = Color(1, 1, 1, 0.8)
	root.add_child(lbl)
	
	return root


static func _create_fence(corners: Array) -> Node3D:
	"""Crear valla de madera detallada alrededor del perímetro con portón."""
	var fence := Node3D.new()
	fence.name = "Fence"
	
	var wood_base := Color(0.40, 0.28, 0.16)
	var wood_dark := Color(0.32, 0.22, 0.12)
	
	for edge in range(4):
		var start: Vector3 = corners[edge]
		var end: Vector3 = corners[(edge + 1) % 4]
		var edge_length: float = start.distance_to(end)
		var dir: Vector3 = (end - start).normalized()
		
		# En el frente (edge 0): dejar hueco para la puerta
		var is_front: bool = (edge == 0)
		var gate_center: float = edge_length / 2.0
		var gate_half_width: float = 0.85
		
		# Segmentos
		var num_segments: int = maxi(1, ceili(edge_length / FENCE_POST_SPACING))
		var spacing: float = edge_length / float(num_segments)
		
		# Postes
		for i in range(num_segments + 1):
			var t: float = float(i) * spacing
			var pos: Vector3 = start + dir * t
			
			# Saltar postes en el centro del frente
			if is_front and abs(t - gate_center) < gate_half_width - 0.1:
				continue
				
			# Poste irregular
			var p_h = FENCE_HEIGHT * randf_range(0.85, 1.2)
			var p_pos = pos + Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
			_add_post(fence, p_pos, wood_base, POST_RADIUS * randf_range(0.8, 1.2), p_h)
		
		# Travesaños entre postes
		for i in range(num_segments):
			var seg_t: float = float(i) * spacing
			var mid_t: float = seg_t + spacing / 2.0
			
			# Saltar el espacio de la puerta para los travesaños
			if is_front and abs(mid_t - gate_center) < gate_half_width + 0.1:
				continue
			
			var s: Vector3 = start + dir * seg_t
			var e: Vector3 = start + dir * (seg_t + spacing)
			
			# Ajustar inicios/fines para que empalmen con los postes del portón
			if is_front:
				if seg_t < gate_center and (seg_t + spacing) > gate_center - gate_half_width:
					e = start + dir * (gate_center - gate_half_width)
				elif seg_t < gate_center + gate_half_width and (seg_t + spacing) > gate_center + gate_half_width:
					s = start + dir * (gate_center + gate_half_width)
			
			# Dos vigas con ondulación
			for b_y in [0.35, 0.75]:
				var sy = FENCE_HEIGHT * (b_y + randf_range(-0.08, 0.08))
				var ey = FENCE_HEIGHT * (b_y + randf_range(-0.08, 0.08))
				var s_pos = s + Vector3(randf_range(-0.05, 0.05), sy, randf_range(-0.05, 0.05))
				var e_pos = e + Vector3(randf_range(-0.05, 0.05), ey, randf_range(-0.05, 0.05))
				_add_beam(fence, s_pos, e_pos, wood_dark)
		
		# Portón principal
		if is_front:
			var g_l: Vector3 = start + dir * (gate_center - gate_half_width)
			var g_r: Vector3 = start + dir * (gate_center + gate_half_width)
			# Postes mayores para anclar el portón
			_add_post(fence, g_l, wood_dark, 0.08, FENCE_HEIGHT * 1.4)
			_add_post(fence, g_r, wood_dark, 0.08, FENCE_HEIGHT * 1.4)
			# Puertas (Gate doors)
			_add_gate_doors(fence, g_l, g_r, dir, wood_base, wood_dark)
	
	return fence

static func _add_gate_doors(parent: Node3D, p_l: Vector3, p_r: Vector3, dir: Vector3, clr: Color, frame_clr: Color) -> void:
	var gw = p_l.distance_to(p_r) * 0.45
	var angle_open = deg_to_rad(70) # Abierto 70 grados hacia afuera
	
	for side in [-1, 1]: # -1 = izq, 1 = der
		var pivot = Node3D.new()
		pivot.position = p_l if side == -1 else p_r
		parent.add_child(pivot)
		
		# Dirección de cada hojita del portón
		var g_dir = (dir * -side).rotated(Vector3.UP, angle_open * -side)
		var end = g_dir * gw
		
		# Marco horizontal (Z)
		_add_beam(pivot, Vector3(0, FENCE_HEIGHT * 0.3, 0), end + Vector3(0, FENCE_HEIGHT * 0.3, 0), frame_clr)
		_add_beam(pivot, Vector3(0, FENCE_HEIGHT * 0.7, 0), end + Vector3(0, FENCE_HEIGHT * 0.7, 0), frame_clr)
		# Z diagonal
		_add_beam(pivot, Vector3(0, FENCE_HEIGHT * 0.3, 0), end + Vector3(0, FENCE_HEIGHT * 0.7, 0), frame_clr)
		
		# Tablas verticales (planks)
		var num_planks = 4
		for i in range(num_planks):
			var t = float(i) / max(1, num_planks - 1)
			
			var plank = MeshInstance3D.new()
			var bm = BoxMesh.new()
			bm.size = Vector3(gw * 0.25, FENCE_HEIGHT * 0.9, 0.03)
			plank.mesh = bm
			plank.position = (end * t) + Vector3(0, FENCE_HEIGHT * 0.5 + randf_range(-0.02, 0.02), 0)
			
			var rot_y = atan2(g_dir.x, g_dir.z) - PI / 2
			plank.rotation.y = - rot_y
			plank.rotation.z = randf_range(-0.04, 0.04)
			plank.rotation.x = randf_range(-0.04, 0.04)
			
			var mat = StandardMaterial3D.new()
			mat.albedo_color = clr
			mat.roughness = 0.9
			plank.material_override = mat
			pivot.add_child(plank)


static func _add_post(parent: Node3D, pos: Vector3, color: Color, radius: float = POST_RADIUS, height: float = FENCE_HEIGHT) -> void:
	var post := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	# Aspecto rústico: un poco puntiagudos arriba o desiguales
	mesh.top_radius = radius * randf_range(0.6, 0.8)
	mesh.bottom_radius = radius * 1.2
	mesh.height = height
	mesh.radial_segments = 6 # Low poly!
	post.mesh = mesh
	post.position = pos + Vector3(0, height / 2.0, 0)
	
	post.rotation.x = randf_range(-0.05, 0.05)
	post.rotation.z = randf_range(-0.05, 0.05)
	post.rotation.y = randf_range(0, TAU)
	
	post.material_override = _get_mat(color)
	parent.add_child(post)


static func _add_beam(parent: Node3D, from: Vector3, to: Vector3, color: Color) -> void:
	var mid: Vector3 = (from + to) / 2.0
	var length: float = from.distance_to(to)
	if length < 0.01: return
	
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(length * 1.05, BEAM_THICKNESS * randf_range(0.8, 1.2), BEAM_THICKNESS * randf_range(0.8, 1.2))
	beam.mesh = mesh
	beam.position = mid
	
	# Mirar al punto objetivo (look_at) pero como estamos en plano, lo hacemos manual
	var dir = (to - from).normalized()
	beam.rotation.y = atan2(dir.x, dir.z) - PI / 2
	# Ángulo Z para la caída
	var y_diff = to.y - from.y
	beam.rotation.z = atan2(y_diff, length)
	
	beam.material_override = _get_mat(color)
	parent.add_child(beam)


## ═══════════════════════════════════════════════════════════
##  TRANSPARENCIA DE PARCELA
## ═══════════════════════════════════════════════════════════

static func set_plot_transparency(root: Node3D, alpha: float) -> void:
	"""Aplicar transparencia a toda la parcela (casa + valla)."""
	if not root: return
	_recursive_set_alpha(root, alpha)


static func _recursive_set_alpha(node: Node, alpha: float) -> void:
	if node is MeshInstance3D:
		var mat: StandardMaterial3D = node.material_override
		if mat:
			if alpha >= 0.99:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				mat.albedo_color.a = 1.0
			else:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = alpha
	for child in node.get_children():
		_recursive_set_alpha(child, alpha)
