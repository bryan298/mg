class_name ToolHold
extends SkeletonModifier3D
## La herramienta de Gemini en la mano (ToolGrips), de cerca. Va como el último modificador del esqueleto: corre después de
## la animación y de los gestos que se suman (Stoop, Archer), así la herramienta sigue a las manos en ESE cuadro (leída
## desde PeopleView iba un cuadro atrasada, y en el hachazo se notaba). PeopleView le dice qué llevar (`kind`, "" nada) y,
## a la caña al sacar el pez, cuánto la levanta (`lift`).

var kind := ""                 ## la herramienta (una fila de ToolGrips.GRIPS), o "" sin nada
var lift := -1.0               ## la caña al sacar el pez (ToolGrips.rod_lift): 0 tendida … 1 arriba; −1, la regla de siempre
var body_scale := 1.0          ## la escala del cuerpo en el juego (Pose.s)
var height_scale := -1.0       ## la del alto, con la contextura (Pose.s × build.x); −1, la misma
## Lo que va al hombro (el tronco, el saco, el muerto): sigue el punto del hombro pero con el giro del cuerpo, como lo puso
## Gemini en su render (colgado del hueso, en caminar_cargado giraba 56° con la clavícula: el revisor). [malla, hueso, corrimiento]
var shoulder: Array = []
var anim: AnimationPlayer = null   ## para la fase de la animación (las reglas con `window`)
var tip := Vector3.INF         ## la punta de la caña en el mundo, después del cuadro (el sedal sale de ahí)
var _nodes := {}               ## kind → la herramienta instanciada (una por clase, se reusa)
var _shown := ""
static var _scenes := {}       ## kind → PackedScene (compartidas)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk and shoulder.size() == 3:
		var sm: Node3D = shoulder[0]
		if sm.visible: sm.global_transform = sk.global_transform * Transform3D(Basis(), sk.get_bone_global_pose(int(shoulder[1])).origin + (shoulder[2] as Vector3))
	if sk == null or kind == "" or not ToolGrips.has(kind):
		_show("")
		tip = Vector3.INF
		return
	var rule: Dictionary = ToolGrips.GRIPS[kind]
	if not ToolGrips.shown_at(rule, phase()):
		_show("")
		return
	var n := _show(kind)
	var pts := ToolGrips.hand_points(sk, body_scale, height_scale)
	lift = ToolGrips.rod_lift(anim.current_animation if anim else "", phase()) if kind == "caña" else -1.0
	var xf := ToolGrips.place(rule, pts, lift)
	n.global_transform = xf
	tip = xf.origin + xf.basis.y.normalized() * ToolGrips.ROD_TIP_M * body_scale / ToolGrips.GEMINI_BODY if kind == "caña" else Vector3.INF

## La herramienta que se ve ahora (para las sondas), o null.
func current() -> Node3D:
	return _nodes.get(_shown) if _shown != "" else null

## La fase de la animación que suena (0 … 1).
func phase() -> float:
	if anim == null or anim.current_animation == "": return 0.0
	var l := anim.current_animation_length
	return anim.current_animation_position / l if l > 0.0 else 0.0

## Muestra la de `k` (la instancia la primera vez) y esconde las demás.
func _show(k: String) -> Node3D:
	if k == _shown: return _nodes.get(k)
	for key in _nodes: (_nodes[key] as Node3D).visible = key == k
	_shown = k
	if k == "": return null
	if not _nodes.has(k):
		if not _scenes.has(k): _scenes[k] = load(ToolGrips.path_of(k))
		var n: Node3D = (_scenes[k] as PackedScene).instantiate()
		n.name = "Herramienta_" + k
		var holder: Node = get_skeleton().get_parent() if get_skeleton() else self
		holder.add_child(n)
		n.top_level = true   # la ubica en el mundo; no hereda la escala del cuerpo (la regla ya la trae)
		for mi in n.find_children("*", "MeshInstance3D", true, false): (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_nodes[k] = n
	(_nodes[k] as Node3D).visible = true
	return _nodes[k]
