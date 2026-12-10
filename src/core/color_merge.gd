@tool
class_name ColorMerge
## Junta las superficies de color liso de una malla en una sola, con el color en los vértices
## (10-dic, los modelos de Gemini). Gemini pinta cada edificio con muchos tonos (7 de paja, 3 de
## corteza…) y cada tono era un material, una superficie y un dibujo más por edificio y por capa de
## sombra: la granja pasó de 15 a 36 y la aldea grande bajó 7 % (docs/CONTRATO_GEMINI.md, Rendimiento).
## Se ve igual: el color final de cada vértice (el del material por el del vértice, si lo usaba) queda
## guardado en el vértice, en sRGB (8 bits por canal: así los tonos oscuros pierden menos).
##
## Lo usa la importación (addons/salmar_import): corre ANTES de que Godot genere los niveles de detalle
## y las mallas de sombra, así las superficies juntadas también los tienen. Puro, sobre diccionarios
## (test/unit/test_color_merge.gd): cada superficie es {primitive, arrays, material, name}.
##
## Se juntan solo las que son de color liso: StandardMaterial3D opaco, sin textura, sin brillo propio,
## sin mapas ni efectos, y con el mismo resto (rugosidad, metal, caras, sombreado). Lo demás (vidrio,
## agua, faroles, lo que brilla, lo transparente) queda como está.

## Materiales que nunca se juntan aunque sean lisos: los que el código o la luz buscan por nombre.
const KEEP_PREFIXES := ["Luz", "Vidrio", "Agua", "Hielo", "Farol", "Fuego", "Brasa"]

## ¿Se puede juntar esta superficie? (solo triángulos, con normales, sin huesos, y un material liso)
static func mergeable(s: Dictionary) -> bool:
	if int(s.get("primitive", Mesh.PRIMITIVE_TRIANGLES)) != Mesh.PRIMITIVE_TRIANGLES: return false
	var a: Array = s.arrays
	if a.size() < Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_NORMAL] == null: return false
	if a[Mesh.ARRAY_BONES] != null or a[Mesh.ARRAY_WEIGHTS] != null: return false
	var m = s.get("material")
	if not (m is StandardMaterial3D): return false
	var b := m as StandardMaterial3D
	for p in KEEP_PREFIXES:
		if String(b.resource_name).begins_with(p) or String(s.get("name", "")).begins_with(p): return false
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX: return false
	if b.emission_enabled or b.normal_enabled or b.rim_enabled or b.clearcoat_enabled or b.anisotropy_enabled: return false
	if b.ao_enabled or b.heightmap_enabled or b.subsurf_scatter_enabled or b.refraction_enabled or b.detail_enabled or b.backlight_enabled: return false
	if b.albedo_texture != null or b.roughness_texture != null or b.metallic_texture != null: return false
	if b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or b.grow or b.use_point_size or b.fixed_size or b.no_depth_test: return false
	if b.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY: return false
	if b.next_pass != null or b.shadow_to_opacity or b.proximity_fade_enabled or b.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: return false   # el revisor
	if b.albedo_color.a < 0.999 or (b.metallic > 0.0 and b.metallic < 0.05): return false
	return true

## Lo que tienen que compartir dos superficies para ir juntas (todo menos el color). Con `matte_from` (los
## caminos: 0,55), todo lo mate y sin metal va junto aunque la rugosidad difiera (Gemini les puso de 0,62 a
## 0,96 y no se juntaba nada); la superficie juntada lleva la rugosidad promedio. Los edificios: exacta.
static func key_of(b: StandardMaterial3D, matte_from := 2.0) -> String:
	var rough := "mate" if b.roughness >= matte_from and b.metallic < 0.05 else "%.3f|%.3f" % [b.roughness, b.metallic]
	return "%s|%.3f|%d|%d|%d|%d|%d|%d|%d" % [rough, b.metallic_specular, b.cull_mode,
		b.shading_mode, b.diffuse_mode, b.specular_mode, int(b.disable_receive_shadows), int(b.disable_ambient_light), b.render_priority]

## El color de un vértice tal como lo mostraba su material (lineal): el del material, por el del
## vértice si el material lo usaba.
static func final_color(b: StandardMaterial3D, vcol: Variant) -> Color:
	var c := b.albedo_color.srgb_to_linear()
	if b.vertex_color_use_as_albedo and vcol != null:
		var v: Color = vcol
		if b.vertex_color_is_srgb: v = v.srgb_to_linear()
		c = Color(c.r * v.r, c.g * v.g, c.b * v.b, 1.0)
	c.a = 1.0
	return c

## Junta las superficies (puro): devuelve la lista nueva, primero las juntadas (una por grupo) y después
## las que quedaron como estaban, en su orden. Un grupo de una sola superficie no se toca.
static func merge(surfaces: Array, matte_from := 2.0) -> Array:
	var groups := {}    # clave → [índices]
	var order: Array = []
	for i in surfaces.size():
		if not mergeable(surfaces[i]): continue
		var k := key_of(surfaces[i].material, matte_from)
		if not groups.has(k):
			groups[k] = []
			order.append(k)
		groups[k].append(i)
	var used := {}
	var out: Array = []
	for k in order:
		var idx: Array = groups[k]
		if idx.size() < 2: continue
		out.append(_join(surfaces, idx, k))
		for i in idx: used[i] = true
	for i in surfaces.size():
		if not used.has(i): out.append(surfaces[i])
	return out

static func _join(surfaces: Array, idx: Array, k: String) -> Dictionary:
	# los atributos opcionales van si TODAS los tienen (si no, se dejan: sin textura nadie los usa)
	var keep_uv := true
	var keep_uv2 := true
	var keep_tan := true
	for i in idx:
		var a: Array = surfaces[i].arrays
		keep_uv = keep_uv and a[Mesh.ARRAY_TEX_UV] != null
		keep_uv2 = keep_uv2 and a[Mesh.ARRAY_TEX_UV2] != null
		keep_tan = keep_tan and a[Mesh.ARRAY_TANGENT] != null
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var tans := PackedFloat32Array()
	var index := PackedInt32Array()
	var rough_sum := 0.0
	for i in idx:
		var s: Dictionary = surfaces[i]
		var a: Array = s.arrays
		var b := s.material as StandardMaterial3D
		var base := verts.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var vc = a[Mesh.ARRAY_COLOR]
		verts.append_array(vs)
		rough_sum += b.roughness * float(vs.size())
		normals.append_array(a[Mesh.ARRAY_NORMAL])
		var flat := final_color(b, null)
		for j in vs.size():
			colors.append((final_color(b, (vc as PackedColorArray)[j]) if vc != null and b.vertex_color_use_as_albedo else flat).linear_to_srgb())
		if keep_uv: uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		if keep_uv2: uv2s.append_array(a[Mesh.ARRAY_TEX_UV2])
		if keep_tan: tans.append_array(a[Mesh.ARRAY_TANGENT])
		if a[Mesh.ARRAY_INDEX] != null:
			for t in (a[Mesh.ARRAY_INDEX] as PackedInt32Array): index.append(base + t)
		else:
			for j in vs.size(): index.append(base + j)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	if keep_uv: arrays[Mesh.ARRAY_TEX_UV] = uvs
	if keep_uv2: arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	if keep_tan: arrays[Mesh.ARRAY_TANGENT] = tans
	arrays[Mesh.ARRAY_INDEX] = index
	var mat := (surfaces[idx[0]].material as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = rough_sum / maxf(1.0, float(verts.size()))   # la misma si eran iguales; el promedio si eran mates distintas
	mat.resource_name = "Colores_%d" % idx.size()
	return {"primitive": Mesh.PRIMITIVE_TRIANGLES, "arrays": arrays, "material": mat, "name": mat.resource_name, "juntadas": idx.size(), "clave": k}
