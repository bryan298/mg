class_name ArrowsView
extends Node3D
## Las flechas del cazador (12b; panel THE HUNT de docs/referencias/fase12/caza_1_cazador.jpg): vuelan
## en un arco bajo del arco a la presa, en el tiempo que dice PeopleSim (la distancia sobre la velocidad
## de la flecha). Si acierta, desaparece al llegar (el ciervo cae: Wildlife.kill); si erra, queda clavada
## en el suelo un rato. Solo dibuja: lo que pasa lo decide el paso "cazar".

const STUCK_S: float = 25.0      ## s de juego que queda clavada la que erró
const ARC_H: float = 0.06        ## cuánto sube en el medio, por cada metro de tiro
const LEN: float = 0.75

var _flying: Array = []          ## [{node, from, to, t, dur, hit}]
var _stuck: Array = []           ## [{node, t}]
var _mesh: Mesh = null
var shot: int = 0                ## cuántas se tiraron (para las sondas)

func setup(sim: PeopleSim) -> void:
	sim.arrow_shot.connect(_on_shot)

func _on_shot(from: Vector3, to: Vector3, hit: bool, flight: float) -> void:
	shot += 1
	var n := MeshInstance3D.new()
	n.mesh = _arrow_mesh()
	add_child(n)
	_flying.append({"node": n, "from": from, "to": to, "t": 0.0, "dur": maxf(flight, 0.08), "hit": hit})
	_put(n, from, to, 0.0, from.distance_to(to))

func _process(delta: float) -> void:
	for f in _flying.duplicate():
		f.t = float(f.t) + delta
		var k := clampf(float(f.t) / float(f.dur), 0.0, 1.0)
		_put(f.node, f.from, f.to, k, (f.from as Vector3).distance_to(f.to))
		if k >= 1.0:
			_flying.erase(f)
			if bool(f.hit): (f.node as Node).queue_free()
			else: _stuck.append({"node": f.node, "t": 0.0})
	for s in _stuck.duplicate():
		s.t = float(s.t) + delta
		if float(s.t) > STUCK_S:
			_stuck.erase(s)
			(s.node as Node).queue_free()

## La flecha en la parte `k` de su vuelo, apuntando para donde va (la parábola baja).
static func _put(n: Node3D, from: Vector3, to: Vector3, k: float, d: float) -> void:
	var h := ARC_H * d
	var p := from.lerp(to, k) + Vector3.UP * h * 4.0 * k * (1.0 - k)
	var tangent := (to - from) + Vector3.UP * h * 4.0 * (1.0 - 2.0 * k)
	if tangent.length() < 0.001: tangent = Vector3.FORWARD
	n.global_transform = Transform3D(Basis.looking_at(tangent.normalized(), Vector3.UP if absf(tangent.normalized().y) < 0.99 else Vector3.RIGHT), p - tangent.normalized() * LEN * 0.35)

func _arrow_mesh() -> Mesh:
	if _mesh: return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft := Color("b89a6a").srgb_to_linear()
	var head := Color("4e4e52").srgb_to_linear()
	var feather := Color("e2dccd").srgb_to_linear()
	# Basis.looking_at mira a −Z: la punta va a −Z
	_box(st, Vector3(0, 0, 0.0), Vector3(0.012, 0.012, LEN), shaft)
	_box(st, Vector3(0, 0, -LEN * 0.5 - 0.04), Vector3(0.03, 0.012, 0.08), head)
	_box(st, Vector3(0, 0, LEN * 0.5 - 0.07), Vector3(0.05, 0.004, 0.12), feather)
	_box(st, Vector3(0, 0, LEN * 0.5 - 0.07), Vector3(0.004, 0.05, 0.12), feather)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	st.set_material(mat)
	_mesh = st.commit()
	return _mesh

static func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)], [Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)], [Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)], [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)]]
	for f in faces:
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.add_vertex(c + (f[k] as Vector3) * h)
