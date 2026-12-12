class_name ZoneRing
extends Node3D
## La zona de trabajo de un edificio (paso 9.3), como en la referencia del usuario (fase9/puestos_9.3.jpg, panel "Work
## area"): un círculo dorado en el suelo y medallones chicos sobre lo que el oficio va a juntar (una hachita sobre cada
## árbol, una canasta sobre cada mata). La muestran el panel del edificio y el fantasma al ubicarlo.
##
## El círculo lo pinta el suelo mismo (12-dic, shaders/zone_ring.gdshaderinc): el terreno, el agua, el lago, el pasto, lo
## sembrado y el piso de los campos y el mercado leen hasta MAX_RINGS círculos de los globales `global_zoneN`. Antes era
## una malla que se rehacía midiendo el suelo en miles de puntos: 20 ms cada vez que se movía (el fantasma del leñador
## andaba a 26 cuadros por segundo) y la zona quedaba casi 3 m atrás del mouse. Ahora moverla es cambiar cuatro números,
## va pegada al relieve (y al agua, la del pescador) y la línea tiene siempre el mismo ancho. Cada anillo toma un lugar
## libre al mostrarse y lo suelta al esconderse.

const MAX_RINGS: int = 4          ## los lugares en el shader: el granero muestra dos, y su ficha abierta con el fantasma de otro, cuatro
const MARK_LIFT := {"arbol": 3.6, "bayas": 2.0, "roca": 2.2, "pesca": 1.3, "casa": 5.8, "ciervo": 2.4, "jabali": 1.6}
const MARK_KIND := {"arbol": 0.0, "roca": 1.0, "bayas": 2.0, "pesca": 4.0, "casa": 2.0, "ciervo": 5.0, "jabali": 5.0}   ## 5: la presa del cazador (12b); 4: el pez, sobre el agua (11b); "casa": el canasto del mercader sobre cada casa que abastece el puesto (10·4c)
const DEER_ICON := "res://assets/ui/icons/deposit_deer.png"   ## la presa del cazador (12b)

static var _owners: Array = [null, null, null, null]   ## quién tiene cada lugar
var _slot := -1
var _ring := Vector4.ZERO         ## x, z, radio, estado (1 bien, −1 lejos) del que se ve
var _marks_key := ""
var _marks: MultiMeshInstance3D = null

func _init() -> void:
	name = "ZonaDeTrabajo"
	visible = false
	_marks = MultiMeshInstance3D.new()
	_marks.name = "LoQueVaAJuntar"
	var quad := QuadMesh.new()   # el medallón chico con la línea de puntos (harvest_mark.gdshader)
	quad.size = Vector2(0.75, 1.8)
	quad.center_offset = Vector3(0.0, -0.52, 0.0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://src/ui/harvest_mark.gdshader")
	for e in [["tex_tree", "axe"], ["tex_rock", "stone"], ["tex_berry", "basket"], ["tex_fish", "fish"]]:
		var path := Toolbar.ICONS % e[1]
		if ResourceLoader.exists(path): sm.set_shader_parameter(e[0], load(path))
	if ResourceLoader.exists(DEER_ICON): sm.set_shader_parameter("tex_deer", load(DEER_ICON))
	quad.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	_marks.multimesh = mm
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_marks)

## Muestra la zona de `radius` m alrededor de `center` (roja si no `ok`) y un medallón sobre cada cosa de `marks`
## ([[posición, tipo]]). El círculo se mueve cada vez (no cuesta nada); los medallones se rehacen solo si cambiaron.
func show_at(center: Vector3, radius: float, terrain: TerrainData, ok: bool = true, marks: Array = []) -> void:
	visible = true
	_ring = Vector4(center.x, center.z, radius, 1.0 if ok else -1.0)
	_push()
	var key := "%.2f|%.2f|%d" % [center.x, center.z, marks.size()]
	if key == _marks_key: return
	_marks_key = key
	var mm := _marks.multimesh
	mm.instance_count = marks.size()
	for i in marks.size():
		var q: Vector3 = marks[i][0]
		var y: float = (_surface(terrain, q.x, q.z) if terrain else q.y) + float(MARK_LIFT.get(marks[i][1], 2.0))
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(q.x, y, q.z)))
		mm.set_instance_custom_data(i, Color(float(MARK_KIND.get(marks[i][1], 0.0)), 0, 0, 0))
	_marks.custom_aabb = AABB(Vector3(center.x - radius - 2, -60, center.z - radius - 2), Vector3(radius * 2 + 4, 200, radius * 2 + 4))

func hide_ring() -> void:
	visible = false
	_release()

## Dónde está el círculo que se ve (x, 0, z), o INF si no se ve (para las sondas).
func center_now() -> Vector3:
	return Vector3(_ring.x, 0.0, _ring.y) if visible and _slot >= 0 else Vector3.INF

## El círculo al shader: toma un lugar libre si no tenía (sin lugar no se pinta: hay MAX_RINGS a la vez).
func _push() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		_release()
		return
	if _slot < 0:
		for i in MAX_RINGS:
			if _owners[i] == null or not is_instance_valid(_owners[i]):
				_owners[i] = self
				_slot = i
				break
		if _slot < 0: return
	RenderingServer.global_shader_parameter_set("global_zone%d" % _slot, _ring)

func _release() -> void:
	if _slot < 0: return
	RenderingServer.global_shader_parameter_set("global_zone%d" % _slot, Vector4.ZERO)
	_owners[_slot] = null
	_slot = -1

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:   # lo esconde quien lo contiene (la ficha que se cierra): suelta el lugar
		if is_inside_tree() and is_visible_in_tree() and _ring.w != 0.0: _push()
		else: _release()
	elif what == NOTIFICATION_EXIT_TREE:
		_release()

## La altura donde va un medallón: el suelo, o el agua si está encima (la zona del pescador cae sobre el agua).
static func _surface(terrain: TerrainData, x: float, z: float) -> float:
	return maxf(terrain.ground_height(x, z), terrain.water_level_at(x, z))
