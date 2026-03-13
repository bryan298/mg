class_name WorldRiver
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  WorldRiver.gd — Lógica del río y tributarios (spline paramétrico)
##  Extraído de WorldGenerator3D.gd para mantener archivos < 1000 líneas
## ═══════════════════════════════════════════════════════════

var w: Variant # Referencia a WorldGenerator3D

func _init(world) -> void:
	w = world


## ═══════════════════════════════════════════════════════════
##  RÍO — Planificación de spline Catmull-Rom
## ═══════════════════════════════════════════════════════════

func plan_river() -> void:
	"""Genera la spline del río con curvas naturales Catmull-Rom."""
	var ws: float = w.world_size * 2.0
	var angle: float = randf_range(-PI / 3.0, PI / 3.0)
	var flow_dir := Vector2(sin(angle), cos(angle)).normalized()
	var perp_dir := Vector2(-flow_dir.y, flow_dir.x)
	var center_2d := Vector2(ws * 0.5, ws * 0.5)
	var lateral_offset: float = randf_range(-ws * 0.12, ws * 0.12)
	var river_center := center_2d + perp_dir * lateral_offset
	var half_diag: float = ws * 0.75
	var start_pt := river_center - flow_dir * half_diag
	var end_pt := river_center + flow_dir * half_diag
	
	# ── Paso 1: Pocos puntos de CONTROL con noise (curvas gruesas) ──
	var ctrl: PackedVector2Array = []
	for i in range(21):
		var t: float = float(i) / 20.0
		var base_pt: Vector2 = start_pt.lerp(end_pt, t)
		var param: float = t * 100.0
		var big: float = w._river_noise.get_noise_1d(param * 0.03) * ws * 0.20
		var med: float = w._river_noise.get_noise_1d(param * 0.07 + 500.0) * ws * 0.09
		var sml: float = w._river_noise.get_noise_1d(param * 0.15 + 1200.0) * ws * 0.035
		var off: float = big + med + sml
		var ef: float = 1.0
		if t < 0.12: ef = t / 0.12
		elif t > 0.88: ef = (1.0 - t) / 0.12
		off *= ef
		var pt: Vector2 = base_pt + perp_dir * off
		pt.x = clampf(pt.x, 8.0, ws - 8.0)
		pt.y = clampf(pt.y, 8.0, ws - 8.0)
		ctrl.append(pt)
	
	# ── Paso 2: Catmull-Rom → curva suave (200+ puntos) ──
	w._river_points.clear()
	for i in range(ctrl.size() - 1):
		var cp0: Vector2 = ctrl[maxi(i - 1, 0)]
		var cp1: Vector2 = ctrl[i]
		var cp2: Vector2 = ctrl[mini(i + 1, ctrl.size() - 1)]
		var cp3: Vector2 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var steps: int = 10 if i < ctrl.size() - 2 else 11
		for j in range(steps):
			var st: float = float(j) / 10.0
			var t2: float = st * st
			var t3: float = t2 * st
			var smooth: Vector2 = 0.5 * ((2.0 * cp1) + (-cp0 + cp2) * st + (2.0 * cp0 - 5.0 * cp1 + 4.0 * cp2 - cp3) * t2 + (-cp0 + 3.0 * cp1 - 3.0 * cp2 + cp3) * t3)
			smooth.x = clampf(smooth.x, 8.0, ws - 8.0)
			smooth.y = clampf(smooth.y, 8.0, ws - 8.0)
			w._river_points.append(smooth)
	
	# ── Paso 3: Longitudes acumuladas ──
	w._river_seg_lengths.clear()
	w._river_length = 0.0
	w._river_seg_lengths.append(0.0)
	for i in range(1, w._river_points.size()):
		w._river_length += w._river_points[i].distance_to(w._river_points[i - 1])
		w._river_seg_lengths.append(w._river_length)
	
	if OS.is_debug_build():
		print("[World] 🏞️ Río: ángulo=%.1f° longitud=%.0f pts=%d" % [
		rad_to_deg(angle), w._river_length, w._river_points.size()])


## ═══════════════════════════════════════════════════════════
##  TRIBUTARIOS — ramificaciones del río
## ═══════════════════════════════════════════════════════════

func plan_tributaries() -> void:
	if not w.river_enabled: return
	if w._river_points.is_empty(): return
	var ws: float = w.world_size * 2.0
	var trib_count: int = randi_range(3, 7)
	
	for _t in range(trib_count):
		# Elegir un punto aleatorio en el río para conectar
		var join_t: float = randf_range(0.15, 0.85) * w._river_length
		var join_pt: Vector2 = w._get_river_center_at(join_t)
		
		# Dirección del río en ese punto (tangente)
		var tangent_pt: Vector2 = w._get_river_center_at(join_t + 2.0) - w._get_river_center_at(join_t - 2.0)
		if tangent_pt.length_squared() < 0.01: continue
		tangent_pt = tangent_pt.normalized()
		
		# Perpendicular: el tributario sale hacia un lado
		var perp := Vector2(-tangent_pt.y, tangent_pt.x)
		var side: float = [-1.0, 1.0][randi() % 2]
		perp *= side
		
		# Ángulo de salida: el tributario se ramifica con curva
		var branch_dir: Vector2 = perp.rotated(randf_range(-0.4, 0.4))
		
		# Longitud del tributario
		var trib_length: float = randf_range(ws * 0.06, ws * 0.18)
		var origin_pt: Vector2 = join_pt + branch_dir * trib_length
		origin_pt.x = clampf(origin_pt.x, 10.0, ws - 10.0)
		origin_pt.y = clampf(origin_pt.y, 10.0, ws - 10.0)
		
		# Verificar que no se superponga con otros tributarios
		var too_close: bool = false
		for other in w._tributaries:
			var other_pts: PackedVector2Array = other.get("points", PackedVector2Array())
			if not other_pts.is_empty():
				if join_pt.distance_to(other_pts[other_pts.size() - 1]) < ws * 0.06:
					too_close = true; break
		if too_close: continue
		
		# Generar puntos del tributario (desde el origen hasta el río)
		var trib_pts: PackedVector2Array = []
		var trib_segs: int = 25
		var trib_seed: int = randi()
		for i in range(trib_segs + 1):
			var lt: float = float(i) / float(trib_segs)
			var base: Vector2 = origin_pt.lerp(join_pt, lt * lt) # Curva cuadrática
			# Meandro perpendicular a la dirección del tributario
			var trib_perp := Vector2(-branch_dir.y, branch_dir.x)
			var wiggle: float = w._tributary_noise.get_noise_1d(lt * 50.0 + trib_seed * 100.0) * ws * 0.03 * (1.0 - lt)
			var pt: Vector2 = base + trib_perp * wiggle
			pt.x = clampf(pt.x, 5.0, ws - 5.0)
			pt.y = clampf(pt.y, 5.0, ws - 5.0)
			trib_pts.append(pt)
		
		w._tributaries.append({
			"points": trib_pts,
			"seed": trib_seed,
			"width_start": randf_range(0.5, 0.9),
			"width_end": randf_range(2.0, 3.0),
			# Legacy compatibility fields
			"start_z": trib_pts[0].y,
			"end_z": trib_pts[trib_pts.size() - 1].y,
			"origin_x": trib_pts[0].x,
			"side": side,
		})
	if OS.is_debug_build():
		print("[World] 🌊 Tributarios: %d" % w._tributaries.size())
