class_name BuildingAge
extends RefCounted
## El paso del tiempo en lo construido (12-dic, el usuario: "las casas se van ensuciando con el tiempo"). Solo se ve:
## no cambia nada de la simulación. Un edificio terminado cambia el material de cada superficie por uno que se ve igual
## recién hecho y se destiñe, se raya, junta musgo y barro con los años (shaders/building_age.gdshaderinc). Lo que no
## envejece se queda con el suyo: lo que brilla (la ventana encendida, el farol), el metal, el agua y la fruta (lisos).
## Los materiales nuevos se hacen una vez por material y los comparten todos los edificios: la edad va por instancia.
## Números PROPUESTOS (un año son 28 días: Clock.DAYS_PER_SEASON × 4).
const SHADER := preload("res://src/world/shaders/building_age.gdshader")
const SHADER_BACK := preload("res://src/world/shaders/building_age_back.gdshader")
const WEAR_DAYS: float = 28.0     ## en un año queda gastado en un 63 %; a los tres, casi del todo
const GRIME_DAYS: float = 7.0     ## el barro al pie sale en una estación
const SMOOTH_BELOW: float = 0.5   ## lo más liso que esto (agua, fruta, vidrio) no envejece

static var _cache := {}           ## material de origen → el que envejece (o null: ese no envejece)
static var _tracked := {}         ## clave → [mallas, el día en que se terminó (NAN: sin día, recién hecho)]
static var _now: float = NAN      ## el último día de juego que llegó (tick)

## Cuánto se gastó con `age_days` días (puro): 0 recién hecho, se acerca a 1 con los años.
static func wear(age_days: float) -> float:
	return 1.0 - exp(-maxf(age_days, 0.0) / WEAR_DAYS)

## Cuánto barro tiene al pie con `age_days` días (puro): sale antes que el desgaste.
static func grime(age_days: float) -> float:
	return 1.0 - exp(-maxf(age_days, 0.0) / GRIME_DAYS)

## ¿Envejece este material? (puro) Lo que brilla, el metal, lo transparente y lo liso, no.
static func ages(src: Material) -> bool:
	if not (src is BaseMaterial3D): return false
	var b := src as BaseMaterial3D
	return not b.emission_enabled and b.metallic < 0.5 and b.roughness >= SMOOTH_BELOW \
		and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and b.albedo_texture == null \
		and b.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL
## El material que envejece en lugar de `src` (el mismo para todos los que usan `src`), o null si no envejece.
static func aged_material(src: Material) -> ShaderMaterial:
	if src == null: return null
	if _cache.has(src): return _cache[src]
	var out: ShaderMaterial = null
	if ages(src):
		var b := src as BaseMaterial3D
		out = ShaderMaterial.new()
		out.shader = SHADER if b.cull_mode == BaseMaterial3D.CULL_DISABLED else SHADER_BACK
		out.set_shader_parameter("albedo", b.albedo_color)
		out.set_shader_parameter("roughness", b.roughness)
		out.set_shader_parameter("metallic", b.metallic)
		out.set_shader_parameter("specular", b.metallic_specular)
		out.set_shader_parameter("vertex_color", b.vertex_color_use_as_albedo)
		out.set_shader_parameter("vertex_srgb", b.vertex_color_is_srgb)
	_cache[src] = out
	return out

## Le pone a `node` los materiales que envejecen (en las superficies que envejecen; las otras, con el suyo). Devuelve
## las mallas que tienen alguno (a esas se les pone la edad con `set_age`). Se puede llamar de nuevo: deja lo mismo.
static func dress(node: Node3D) -> Array:
	var out: Array = []
	if node == null: return out
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var any := false
		for i in m.mesh.get_surface_count():
			var am := aged_material(m.mesh.surface_get_material(i))
			m.set_surface_override_material(i, am)
			if am: any = true
		if any: out.append(m)
	return out

## La edad de esas mallas: `age_days` días desde que se terminó.
static func set_age(meshes: Array, age_days: float) -> void:
	var w := wear(age_days)
	var g := grime(age_days)
	for mi in meshes:
		if is_instance_valid(mi):
			(mi as GeometryInstance3D).set_instance_shader_parameter("wear", w)
			(mi as GeometryInstance3D).set_instance_shader_parameter("grime", g)

## Cuántos días tiene algo terminado el día `born` cuando es `now` (puro). Sin día (NAN) o sin reloj (NAN), recién hecho.
static func age_at(born: float, now: float) -> float:
	if is_nan(born) or is_nan(now): return 0.0
	return maxf(now - born, 0.0)

## El día en que se terminó la obra `s` (NAN si no lo tiene: la obra a medio hacer, o las pruebas sin reloj).
static func born_of(s: Dictionary) -> float:
	return float(s.lista_dia) if s.has("lista_dia") else NAN

## Que estas mallas lleven la edad de algo terminado el día `born` (NAN: recién hecho), ahora y a medida que pasa el
## tiempo (`tick`). Cada vista (las obras, el mercado, la empalizada, el cementerio, el pozo viejo, los muelles) anota lo
## suyo con su clave; la misma clave reemplaza (el modelo nuevo de la casa mejorada).
static func track(key: String, meshes: Array, born: float) -> void:
	_tracked[key] = [meshes, born]
	set_age(meshes, age_at(born, _now))

static func untrack(key: String) -> void:
	_tracked.erase(key)

## Pasó el tiempo (lo llama SitesView cada hora de juego): la edad de todo lo anotado. Lo que ya no existe se olvida.
static func tick(now: float) -> void:
	_now = now
	for key in _tracked.keys():
		var e: Array = _tracked[key]
		var alive: Array = (e[0] as Array).filter(func(mi): return is_instance_valid(mi))
		if alive.is_empty() and not (e[0] as Array).is_empty():
			_tracked.erase(key)
			continue
		set_age(alive, age_at(float(e[1]), now))
