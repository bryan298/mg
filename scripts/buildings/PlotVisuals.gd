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


static func create_plot(plot_data: Dictionary, world: Node3D = null) -> Node3D:
	"""Crear el nodo completo de la parcela: casa + valla + patio."""
	var root := Node3D.new()
	root.name = "Plot_House"
	
	var corners: Array = plot_data.get("corners", [])
	if corners.size() < 4: return root
	
	var house_pos: Vector3 = plot_data.get("house_pos", Vector3.ZERO)
	var front_dir: Vector3 = plot_data.get("front_dir", Vector3.FORWARD)
	
	root.position = Vector3.ZERO # Usamos coordenadas globales
	
	# 1. Casa
	var house := Node3D.new()
	house.name = "House"
	house.position = house_pos
	house.rotation.y = atan2(front_dir.x, front_dir.z)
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
	"""Crear valla de madera alrededor del perímetro."""
	var fence := Node3D.new()
	fence.name = "Fence"
	
	var wood_color := Color(0.45, 0.32, 0.18)
	var dark_wood := Color(0.35, 0.24, 0.12)
	
	for edge in range(4):
		var start: Vector3 = corners[edge]
		var end: Vector3 = corners[(edge + 1) % 4]
		var edge_length: float = start.distance_to(end)
		var dir: Vector3 = (end - start).normalized()
		
		# En el frente (edge 0): dejar hueco para la puerta
		var is_front: bool = (edge == 0)
		var gate_center: float = edge_length / 2.0
		var gate_half_width: float = 0.8
		
		# Calcular posiciones de postes
		var num_segments: int = maxi(1, ceili(edge_length / FENCE_POST_SPACING))
		var actual_spacing: float = edge_length / float(num_segments)
		
		for i in range(num_segments + 1):
			var t: float = float(i) * actual_spacing
			var pos: Vector3 = start + dir * t
			
			# Saltar postes en el hueco de la puerta (solo frente)
			if is_front:
				if abs(t - gate_center) < gate_half_width:
					continue
			
			# Poste
			_add_post(fence, pos, wood_color)
		
		# Travesaños horizontales entre postes
		for i in range(num_segments):
			var seg_start: float = float(i) * actual_spacing
			var seg_end: float = float(i + 1) * actual_spacing
			var seg_mid: float = (seg_start + seg_end) / 2.0
			
			# Saltar segmentos en la puerta
			if is_front:
				if abs(seg_mid - gate_center) < gate_half_width + 0.3:
					continue
			
			var s: Vector3 = start + dir * seg_start
			var e: Vector3 = start + dir * seg_end
			
			# 2 travesaños: uno bajo, uno alto
			for beam_y in [FENCE_HEIGHT * 0.35, FENCE_HEIGHT * 0.75]:
				_add_beam(fence, s, e, beam_y, dark_wood)
		
		# Puerta del frente: postes de puerta más gruesos
		if is_front:
			var gate_left: Vector3 = start + dir * (gate_center - gate_half_width)
			var gate_right: Vector3 = start + dir * (gate_center + gate_half_width)
			_add_post(fence, gate_left, Color(0.55, 0.38, 0.2), 0.08, FENCE_HEIGHT * 1.3)
			_add_post(fence, gate_right, Color(0.55, 0.38, 0.2), 0.08, FENCE_HEIGHT * 1.3)
	
	return fence


static func _add_post(parent: Node3D, pos: Vector3, color: Color,
					   radius: float = POST_RADIUS, height: float = FENCE_HEIGHT) -> void:
	var post := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.2
	mesh.height = height
	post.mesh = mesh
	post.position = pos + Vector3(0, height / 2.0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	post.material_override = mat
	parent.add_child(post)


static func _add_beam(parent: Node3D, from: Vector3, to: Vector3,
					   y_offset: float, color: Color) -> void:
	var mid: Vector3 = (from + to) / 2.0
	mid.y += y_offset
	var length: float = from.distance_to(to)
	if length < 0.01: return
	
	var beam := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(length, BEAM_THICKNESS, BEAM_THICKNESS)
	beam.mesh = mesh
	beam.position = mid
	
	var dir2d: Vector2 = Vector2(to.x - from.x, to.z - from.z)
	beam.rotation.y = - dir2d.angle()
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	beam.material_override = mat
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
