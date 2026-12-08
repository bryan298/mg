extends SceneTree
const Reloj = preload("res://tools/sondas/reloj_sonda.gd")   ## reloj real, o de juego con paso fijo (reloj_sonda.gd)
## MAQUETA, no el juego (7-dic, pedido del usuario: "el mercado como Manor Lords: se coloca como las parcelas, con
## cuatro puntos, se elige el tamaño y adentro caben las tienditas según el tamaño"). Cómo se vería: dos áreas
## trazadas (una grande y una chica), con sus cuatro estacas, el piso de tierra apisonada y los puestos acomodados en
## dos filas que se miran, con el pasillo en el medio; cuántos entran sale del tamaño (`slots`). Usa el único modelo de
## puesto que hay, con mercadería distinta en cada uno; los cuatro modelos nuevos esperan la imagen de referencia
## (docs/referencias/prompt_mercado.md). Unos aldeanos parados en el pasillo, para la escala.
## Uso: Godot --path . --audio-driver Dummy --resolution 1600x900 -s tools/sondas/sonda_mercado_maqueta.gd -- semilla=1234
var OUT: String = _fotos() + "/salmar_sondas/reinicio/mercado/"
var fase := 0
var t0 := 0
var m = null
var t = null
var clock = null
var areas: Array = []      ## [centro, giro, ancho, fondo, puestos]
var shots: Array = []
var shot_i := 0
const STALL_W := 4.0       ## lo que ocupa un puesto a lo largo de la fila (3,2 m y el paso)
const STALL_D := 3.0       ## y de fondo
const AISLE := 3.5         ## el pasillo entre las dos filas

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	change_scene_to_file("res://src/main/main.tscn")
func _shot(n: String) -> void:
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	RenderingServer.force_draw(true, 0.0)
	root.get_viewport().get_texture().get_image().save_png(OUT + n)
	for c in m.get_children(): if c is CanvasLayer: c.visible = true
	print("FOTO ", OUT + n)
func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms
func _ready_world() -> bool:
	return current_scene != null and "nav" in current_scene and current_scene.nav != null and current_scene.nav.pending == 0 and current_scene.nav.tiles > 0
func _g(p: Vector3) -> Vector3: return Vector3(p.x, t.ground_height(p.x, p.z), p.z)

## Los lugares de los puestos en un área de `w` × `d` (puro, en coordenadas del área: X a lo largo, Z de fondo):
## [[posición, giro], …]. Dos filas que se miran (si da el fondo; si no, una que mira al frente), de a STALL_W.
static func slots(w: float, d: float) -> Array:
	var out: Array = []
	var per_row := int(floor((w - 1.0) / STALL_W))
	if per_row <= 0: return out
	var rows: Array = [[-(d * 0.5) + STALL_D * 0.5 + 0.5, 0.0], [d * 0.5 - STALL_D * 0.5 - 0.5, PI]] if d >= STALL_D * 2.0 + AISLE + 1.0 else [[0.0, 0.0]]
	for r in rows:
		for i in per_row:
			var x := -(per_row - 1) * STALL_W * 0.5 + i * STALL_W
			out.append([Vector3(x, 0, float(r[0])), float(r[1])])
	return out

func _place_area(c: Vector3, yaw: float, w: float, d: float, mix: Array) -> int:
	var b := Basis(Vector3.UP, yaw)
	var node := Node3D.new()
	node.name = "MaquetaMercado"
	m.add_child(node)
	# el piso de tierra apisonada: la misma calcomanía de la tierra pisada de los edificios (sigue el terreno)
	var dc := Decal.new()
	dc.size = Vector3(w + 0.6, 8.0, d + 0.6)
	dc.texture_albedo = load("res://src/world/sites_view.gd").dirt_texture()
	dc.albedo_mix = 0.9
	dc.upper_fade = 0.2
	dc.lower_fade = 0.2
	dc.cull_mask = load("res://src/world/terrain_view.gd").GROUND_LAYER
	dc.transform = Transform3D(b, c + Vector3.UP * 1.0)
	node.add_child(dc)
	# hasta dónde llega (Market.RADIUS desde el borde del área), dibujado como el anillo de la zona de trabajo
	var reach := Vector2(w, d).length() * 0.5 + float(load("res://src/work/market.gd").RADIUS)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.82, 0.35)
	for k in 96:
		var a := k * TAU / 96.0
		var q := _g(c + Vector3(cos(a), 0, sin(a)) * reach)
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 0.12, reach * TAU / 96.0 * 0.6)
		seg.mesh = bm
		seg.material_override = ring_mat
		seg.transform = Transform3D(Basis(Vector3.UP, -a), q + Vector3.UP * 0.15)
		node.add_child(seg)
	# las cuatro estacas (los cuatro puntos que puso el jugador)
	var post := CylinderMesh.new()
	post.top_radius = 0.08
	post.bottom_radius = 0.1
	post.height = 1.1
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.45, 0.3, 0.17)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var mi := MeshInstance3D.new()
			mi.mesh = post
			mi.material_override = pmat
			mi.position = _g(c + b * Vector3(sx * w * 0.5, 0, sz * d * 0.5)) + Vector3.UP * 0.55
			node.add_child(mi)
	# los puestos, cada uno con su mercadería
	var scene: PackedScene = load("res://assets/buildings/salmar/puesto.glb")
	var sv = load("res://src/world/sites_view.gd")
	var n := 0
	for s in slots(w, d):
		var st: Node3D = scene.instantiate()
		var at := _g(c + b * (s[0] as Vector3))
		st.transform = Transform3D(b * Basis(Vector3.UP, float(s[1])), at)
		node.add_child(st)
		sv.show_levels(sv.stall_levels(st), mix[n % mix.size()], {"comida": 12, "leña": 12, "agua": 6})
		n += 1
	return n

func _process(_d: float) -> bool:
	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
	match fase:
		0:
			m = current_scene
			if m == null or m.people_sim == null or not m.people_sim.running or not _ready_world(): return false
			t = root.get_node("/root/Game").terrain
			clock = root.get_node("/root/Clock")
			clock.running = false
			clock.hour = 10.5
			m.weather.force_now("despejado")
			m.atmosphere.apply_hour(10.5)
			var camp: Vector3 = m.people_sim.camp
			var mix := [{"comida": 12}, {"leña": 12}, {"comida": 8, "agua": 6}, {"leña": 6, "comida": 4}, {"agua": 6}, {"comida": 12, "leña": 4}]
			# dos áreas, en lo plano junto al campamento: una de 26 × 12 (dos filas de seis) y una de 14 × 10 (dos de tres)
			for spec in [[26.0, 12.0], [14.0, 10.0]]:
				var w: float = spec[0]
				var d: float = spec[1]
				var done := false
				for ring in range(24, 90, 4):
					for j in 16:
						var c := _g(camp + Vector3(cos(j * TAU / 16.0 + 0.4), 0, sin(j * TAU / 16.0 + 0.4)) * float(ring))
						var yaw := j * TAU / 16.0
						var ok := true
						for e in areas:
							if Vector2(c.x - e[0].x, c.z - e[0].z).length() < 26.0: ok = false
						for sx in [-1.0, 0.0, 1.0]:
							for sz in [-1.0, 0.0, 1.0]:
								var q: Vector3 = c + Basis(Vector3.UP, yaw) * Vector3(sx * w * 0.5, 0, sz * d * 0.5)
								if t.is_water(q.x, q.z) or t.slope_deg(q.x, q.z) > 7.0: ok = false
						if not ok: continue
						for i in m.harvest.nodes.size():   # el lugar limpio
							var nd: Dictionary = m.harvest.nodes[i]
							if not m.harvest.gone.has(i) and String(nd.tipo) in ["arbol", "roca", "bayas"] and Vector2(nd.pos.x - c.x, nd.pos.z - c.z).length() < w * 0.5 + 4.0:
								m.harvest.gone[i] = true
								m.harvest.changed.emit(i)
						var n := _place_area(c, yaw, w, d, mix)
						areas.append([c, yaw, w, d, n])
						print("ÁREA %d × %d m: %d puestos" % [int(w), int(d), n])
						done = true
						break
					if done: break
			# unos aldeanos en el pasillo del grande, para la escala
			var big: Array = areas[0]
			var k := 0
			for p in m.people.all():
				if k >= 6: break
				p.position = _g(big[0] + Basis(Vector3.UP, float(big[1])) * Vector3(-9.0 + k * 3.6, 0, (k % 2) * 1.2 - 0.6))
				p.plan = [load("res://src/people/plan.gd").wait(600.0, "mira los puestos", big[0])]
				p.step = 0
				m.people_sim._walks.erase(p.id)
				k += 1
			shots = [["mercado_01_el_grande.png", big[0], 22.0, float(big[1]) + 0.7],
				["mercado_02_por_el_pasillo.png", big[0], 13.0, float(big[1]) + PI * 0.5 + 0.2],
				["mercado_03_el_chico.png", areas[1][0] if areas.size() > 1 else big[0], 16.0, float(areas[1][1] if areas.size() > 1 else big[1]) + 0.6],
				["mercado_04_desde_arriba.png", big[0].lerp(areas[1][0] if areas.size() > 1 else big[0], 0.5), 60.0, float(big[1]) + 0.2]]
			fase = 1
		1:
			if shot_i >= shots.size():
				print("MAQUETA LISTA")
				quit()
				return false
			var e: Array = shots[shot_i]
			m.camera_rig.yaw = float(e[3])
			m.camera_rig.focus(e[1], float(e[2]))
			t0 = Reloj.ms()
			fase = 2
		2:
			if _wait(1500): return false
			_shot(String(shots[shot_i][0]))
			shot_i += 1
			fase = 1
	return false

static func _fotos() -> String:
	return OS.get_environment("TEMP").replace("\\", "/") if OS.get_name() == "Windows" else "/tmp"
