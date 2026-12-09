class_name MourningView
extends Node3D
## La casa de luto (paso 11.5·4d; docs/referencias/fase11/vida_7_cementerio.jpg, panel 5): mientras
## alguien que vive ahí está de luto, la cinta negra en la puerta y, arriba, la burbuja con la gota
## (que se mece apenas). Las piezas salen de tools/blender (cinta_luto.glb) y de assets/ui
## (luto_burbuja.png); si todavía no están, se arman acá, simples.

const RIBBON := "res://assets/buildings/salmar/cinta_luto.glb"
const BUBBLE := "res://assets/ui/luto_burbuja.png"
const DOOR := Vector3(0.0, 1.75, 2.24)      ## la cinta, en la puerta de la choza (el frente, +Z; salmar_obras.py hut × la escala del juego)
const BUBBLE_AT := Vector3(-1.9, 3.7, 2.8)  ## la burbuja, al lado del alero y delante del frente, del lado de la puerta (más arriba quedaba sobre la cumbrera, tapada por la barra de arriba)
const RIBBON_SCALE: float = 1.6             ## la cinta, del tamaño que se lee al lado de una puerta de 2 m
const BUBBLE_M: float = 0.95                ## lo que mide la burbuja (m)
const EVERY: float = 0.5                    ## cada cuánto se mira quién está de luto

var sites: Sites = null
var people: People = null
var _houses := {}                 ## casa → {root, burbuja}
var _t := 0.0
var _bubble_tex: Texture2D = null
var _ribbon_mesh: Mesh = null

func setup(p_sites: Sites, p_people: People) -> void:
	sites = p_sites
	people = p_people
	sites.removed.connect(func(id: int): _clear(id))

## Las casas con alguien de luto (puro con los datos): ids de las chozas terminadas donde vive alguien
## con `grief`, en O(N + S) indexando las casas válidas una vez (fase 10 de Gemini).
static func mourning_houses(list: Array, ppl: Array) -> Array:
	var valid_homes := {}
	for s in list:
		if String(s.estado) == "lista" and Sites.BUILDINGS[s.tipo].has("camas"):
			valid_homes[int(s.id)] = true
	var out: Array = []
	var seen := {}
	for p in ppl:
		if p.grief.is_empty() or p.home < 0 or seen.has(p.home): continue
		if valid_homes.has(p.home):
			seen[p.home] = true
			out.append(p.home)
	return out

func _process(delta: float) -> void:
	_t += delta
	for id in _houses:   # la burbuja se mece
		var b: Node3D = _houses[id].burbuja
		b.position = BUBBLE_AT + Vector3(0.0, sin(Time.get_ticks_msec() / 600.0 + float(id)) * 0.06, 0.0)
	if _t < EVERY or sites == null or people == null: return
	_t = 0.0
	refresh()

func refresh() -> void:
	var want := mourning_houses(sites.sites, people.all())
	for id in _houses.keys():
		if not id in want: _clear(id)
	for id in want:
		if _houses.has(id): continue
		var s := sites.get_site(id)
		var root := Node3D.new()
		root.name = "Luto_%d" % id
		add_child(root)
		root.transform = Transform3D(Basis(Vector3.UP, float(s.yaw)), s.pos)
		var ribbon: Node3D = (load(RIBBON) as PackedScene).instantiate() if ResourceLoader.exists(RIBBON) else _ribbon_node()
		ribbon.name = "Cinta"
		ribbon.position = DOOR
		ribbon.scale = Vector3.ONE * RIBBON_SCALE
		root.add_child(ribbon)
		var bubble := Sprite3D.new()
		bubble.name = "Burbuja"
		bubble.texture = _bubble()
		bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bubble.pixel_size = BUBBLE_M / float(maxi(bubble.texture.get_width(), 1))
		bubble.shaded = false
		bubble.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		bubble.position = BUBBLE_AT
		root.add_child(bubble)
		_houses[id] = {"root": root, "burbuja": bubble}

func _clear(id: int) -> void:
	if not _houses.has(id): return
	(_houses[id].root as Node).queue_free()
	_houses.erase(id)

## La casa de luto (para la sonda): el nodo, o null.
func house_of(id: int) -> Node3D:
	return _houses[id].root if _houses.has(id) else null

# ── Si todavía no hay arte: la cinta y la burbuja, simples ────────────────────

func _ribbon_node() -> Node3D:
	if _ribbon_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var black := Color(0.06, 0.05, 0.05)
		st.set_color(black)
		for side in [-1.0, 1.0]:   # las dos orejas del lazo y las dos colas que cuelgan
			for tri in [[Vector3(0, 0, 0.02), Vector3(side * 0.16, 0.08, 0.02), Vector3(side * 0.16, -0.06, 0.02)],
					[Vector3(side * 0.02, -0.02, 0.02), Vector3(side * 0.09, -0.28, 0.02), Vector3(side * 0.03, -0.3, 0.02)]]:
				for v in tri: st.add_vertex(v)
				for v in [tri[0], tri[2], tri[1]]: st.add_vertex(v - Vector3(0, 0, 0.015))   # de atrás también
		st.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.9
		st.set_material(mat)
		_ribbon_mesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _ribbon_mesh
	return mi

func _bubble() -> Texture2D:
	if _bubble_tex: return _bubble_tex
	if ResourceLoader.exists(BUBBLE):
		_bubble_tex = load(BUBBLE)
		return _bubble_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.2, 0.14, 0.09)
	var paper := Color(0.98, 0.95, 0.88)
	var water := Color(0.36, 0.62, 0.86)
	var c := Vector2(64, 56)
	for y in n:
		for x in n:
			var q := Vector2(x, y)
			var d := q.distance_to(c)
			var tail: bool = y > 86 and y < 118 and x > 30 and x < 58 and float(x - 30) > float(y - 86) * 0.9   # el piquito, abajo a la izquierda
			if d < 50.0 or tail: img.set_pixel(x, y, ink)
			if d < 45.0 or (tail and x > 33 and float(x - 33) > float(y - 86) * 0.9 + 3.0 and y < 113): img.set_pixel(x, y, paper)
			# La gota: un círculo abajo y la punta arriba
			var dc := q.distance_to(Vector2(64, 66))
			var tip: bool = y >= 30 and y < 66 and absf(float(x) - 64.0) < (float(y) - 30.0) * 0.42
			if dc < 15.0 or tip: img.set_pixel(x, y, water)
	_bubble_tex = ImageTexture.create_from_image(img)
	return _bubble_tex
