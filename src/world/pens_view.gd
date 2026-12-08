class_name PensView
extends Node3D
## Los animales de los corrales dibujados (7-dic; Livestock; referencias docs/referencias/animales/gallinero_1.jpg y
## cabras_1.jpg): las gallinas de tools/blender/salmar_gallina.py y las cabras de salmar_cabra.py, sueltas en el patio
## de su corral (`animales.patio` del edificio, en metros del edificio), tantas como tenga (Livestock.count: si se
## muere una, falta una). Caminan al paso hasta un punto del patio, se quedan un rato picoteando o pastando y van a
## otro. Cada una con su color (el material "Pluma" o "Pelaje" del modelo, teñido): gallinas coloradas, blancas y
## negras; cabras blancas, marrones y negras. Solo se ven: la simulación es Livestock.

const MODELS := {"gallina": "res://assets/animals/gallina.glb", "cabra": "res://assets/animals/cabra.glb"}
const WALK_V := {"gallina": 0.24, "cabra": 0.6}       ## m/s a los que "caminar" no patina (los encabezados de los scripts)
const COAT := {"gallina": "Pluma", "cabra": "Pelaje"} ## el material que se tiñe
const EAT := {"gallina": "picotear", "cabra": "pastar"}
const COLORS := {
	"gallina": [Color("a8552a"), Color("ece6da"), Color("2c2a2c"), Color("b8642e"), Color("efe9de"), Color("8a4a26")],
	"cabra": [Color("ece6da"), Color("8a5a34"), Color("2e2a28"), Color("d9cfc0")],
}
const IDLE_MIN: float = 3.0     ## s de juego quieto o comiendo, entre una caminata y otra
const IDLE_MAX: float = 12.0

var sites: Sites = null
var terrain: TerrainData = null
var _flocks := {}               ## corral → [{node, anim, especie, at (Vector2, en metros del corral), to, wait, yaw, eating}]
var _rng := RandomNumberGenerator.new()

func setup(p_sites: Sites, p_terrain: TerrainData) -> void:
	sites = p_sites
	terrain = p_terrain
	_rng.seed = 7071

func _process(delta: float) -> void:
	if sites == null: return
	var alive := {}
	for s in sites.sites:
		if String(s.get("estado", "")) != "lista" or not Livestock.is_pen(String(s.tipo)): continue
		var id := int(s.id)
		alive[id] = true
		var flock: Array = _flocks.get(id, [])
		var want := Livestock.count(s)
		while flock.size() < want: flock.append(_make(s, flock.size()))
		while flock.size() > want:   # se murió una (Livestock.tick): la última
			var gone: Dictionary = flock.pop_back()
			(gone.node as Node3D).queue_free()
		_flocks[id] = flock
		for a in flock: _move(a, s, delta)
	for id in _flocks.keys():
		if alive.has(id): continue
		for a in _flocks[id]: (a.node as Node3D).queue_free()
		_flocks.erase(id)

## Un animal nuevo en un punto del patio, con su color.
func _make(s: Dictionary, k: int) -> Dictionary:
	var sp := Livestock.info(String(s.tipo))
	var kind := String(sp.especie)
	var path := String(MODELS.get(kind, ""))
	var n: Node3D = (load(path) as PackedScene).instantiate() if path != "" and ResourceLoader.exists(path) else Node3D.new()
	add_child(n)
	var colors: Array = COLORS.get(kind, [Color.WHITE])
	_tint(n, String(COAT.get(kind, "")), colors[(int(s.id) * 3 + k) % colors.size()])
	var aps: Array = n.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if not aps.is_empty() else null
	if ap:
		for a in ap.get_animation_list(): ap.get_animation(a).loop_mode = Animation.LOOP_NONE if a in ["aletear", "morir", "echarse"] else Animation.LOOP_LINEAR
	var at := _spot(sp)
	return {"node": n, "anim": ap, "especie": kind, "at": at, "to": at, "wait": _rng.randf_range(0.0, IDLE_MAX), "yaw": _rng.randf_range(-PI, PI), "eating": _rng.randf() < 0.5}

## Un punto al azar del patio (en metros del corral: x a lo ancho, y = z hacia adelante).
func _spot(sp: Dictionary) -> Vector2:
	var r: Array = sp.get("patio", [-1.0, -1.0, 1.0, 1.0])
	return Vector2(_rng.randf_range(float(r[0]), float(r[2])), _rng.randf_range(float(r[1]), float(r[3])))

func _move(a: Dictionary, s: Dictionary, delta: float) -> void:
	var kind := String(a.especie)
	var walking := false
	if float(a.wait) > 0.0:
		a.wait = float(a.wait) - delta
		if float(a.wait) <= 0.0: a.to = _spot(Livestock.info(String(s.tipo)))
	else:
		var d: Vector2 = (a.to as Vector2) - (a.at as Vector2)
		var step := float(WALK_V.get(kind, 0.5)) * delta
		if d.length() <= step:
			a.at = a.to
			a.wait = _rng.randf_range(IDLE_MIN, IDLE_MAX)
			a.eating = _rng.randf() < 0.65
		else:
			a.at = (a.at as Vector2) + d.normalized() * step
			a.yaw = atan2(d.x, d.y)
			walking = true
	var b := Basis(Vector3.UP, float(s.yaw))
	var p: Vector3 = s.pos + b * Vector3((a.at as Vector2).x, 0.0, (a.at as Vector2).y)
	p.y = terrain.ground_height(p.x, p.z) if terrain else s.pos.y
	var node: Node3D = a.node
	node.global_transform = Transform3D(Basis(Vector3.UP, float(s.yaw) + float(a.yaw)), p)
	var ap: AnimationPlayer = a.anim
	if ap == null: return
	var want := "caminar" if walking else (String(EAT.get(kind, "quieto")) if bool(a.eating) else "quieto")
	if not ap.has_animation(want): want = "quieto"
	if ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.3)

## Tiñe el material `mat` (por nombre) de todas las mallas del animal: una copia para él solo.
static func _tint(n: Node3D, mat: String, c: Color) -> void:
	if mat == "": return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m == null or m.resource_name != mat or not (m is BaseMaterial3D): continue
			var copy := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			copy.albedo_color = c
			(mi as MeshInstance3D).set_surface_override_material(i, copy)
