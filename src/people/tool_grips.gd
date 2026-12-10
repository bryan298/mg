class_name ToolGrips
extends RefCounted
## Las herramientas de Gemini en la mano (lote 2B, 10-dic; el contrato en docs/CONTRATO_GEMINI.md). Cada una se ubica en
## cada cuadro como la ubicó Gemini en sus GIF (scratch/lotes_pro/aldeanos/render_aldeanos_v6_tools_gifs.py, `place_tool`):
## el origen en el agarre, el mango (+Y del .glb) hacia `axis` y el filo (+Z del .glb) hacia `edge`. Los vectores se arman
## con los del cuerpo, en el mundo:
##   "fwd"   adelante del cuerpo (su +Z)            "right" su derecha (su −X)          "up" arriba del mundo
##   "hands" de la mano izquierda a la derecha       "faR"   el antebrazo derecho (del codo a la mano)
##   "up_h"  [k, c]: arriba, con peso h·k + c, siendo h la altura de las manos sobre los pies en la escala de Gemini
##           menos 0,88 (la azada sube y baja con ellas)
## `at`: ["R"] la mano derecha, ["L"] la izquierda, ["RL", t] entre las dos (0 = derecha); `at_add` lo corre (mismos
## términos, en metros de Gemini). `axis_rot`: [grados, "right"] gira el mango alrededor de la derecha (el martillo).
## `window`: [desde, hasta], la fase de la animación en que se ve (el nabo, entre las manos solo mientras lo arranca).
## `anims`: los gestos de Gemini para los que armó la regla. Con otro gesto (la pala con el quieto de la carbonera, el
## martillo con el golpe del taller) la regla no sirve (quedaba en el aire: el revisor) y va la herramienta de antes.
## Una herramienta nueva de Gemini es una fila de GRIPS: su .glb en DIR y la regla que usó en su render.

const DIR := "res://assets/props/herramientas/"
const GEMINI_BODY: float = 0.88   ## la escala de los aldeanos en sus escenas: las escalas de las herramientas van relativas a esa
const HAND_AT: float = 0.35       ## el agarre: a esta parte de la mano, de la muñeca a la base de los dedos (hand_pts de Gemini)

const GRIPS := {
	# Talar (y picar la piedra): el mango sigue la línea de la mano izquierda a la derecha y el filo va adelante y abajo
	"hacha": {"anims": ["talar"], "glb": "hacha_pro", "scale": 1.08, "at": ["R"], "axis": {"hands": 1.0}, "edge": {"fwd": 1.0, "up": -1.15}},
	"pico": {"anims": ["talar"], "glb": "pico_pro", "scale": 1.08, "at": ["R"], "axis": {"hands": 1.0}, "edge": {"fwd": 1.0, "up": -1.15}},
	# Arar: entre las manos, inclinándose con la altura de las manos
	"azada": {"anims": ["cavar"], "glb": "azada_pro", "scale": 1.02, "at": ["RL", 0.35], "axis": {"fwd": 0.78, "up_h": [1.45, -0.42]}, "edge": {"up": -1.0}},
	# La pala (cavar la tumba, tapar la carbonera, el camino): Gemini no la usó en sus GIF; va como la azada, con el mismo gesto
	"pala": {"anims": ["cavar"], "glb": "pala_pro", "scale": 1.02, "at": ["RL", 0.35], "axis": {"fwd": 0.78, "up_h": [1.45, -0.42]}, "edge": {"up": -1.0}},
	# Construir (Building_6): perpendicular al antebrazo, golpeando hacia adelante y abajo
	"martillo": {"anims": ["Building_6"], "glb": "martillo_pro", "scale": 1.10, "at": ["R"], "axis": {"faR": 1.0}, "axis_rot": [68.0, "right"], "edge": {"fwd": 1.0, "up": -0.45}},
	# Carnear y cortar hierbas (mesa_trabajo): cortando hacia abajo
	"cuchillo": {"anims": ["mesa_trabajo"], "glb": "cuchillo_pro", "scale": 1.05, "at": ["R"], "axis": {"faR": 0.65, "fwd": 0.55, "up": -0.15}, "edge": {"up": -1.0}},
	# Curar (curar): el rollo de venda en la derecha
	"venda": {"anims": ["curar"], "glb": "venda_pro", "scale": 1.05, "at": ["R"], "axis": {"up": 1.0}, "edge": {"fwd": 1.0}},
	# Cosechar (cosechar): la hoz barriendo
	"hoz": {"anims": ["cosechar"], "glb": "hoz_pro", "scale": 1.10, "at": ["R"], "axis": {"faR": 0.55, "fwd": 0.55, "right": -0.45}, "edge": {"fwd": -1.0, "right": -0.5}},
	# Sembrar (sembrar): la bolsa en la izquierda
	"bolsa_semillas": {"anims": ["sembrar"], "glb": "bolsa_semillas_pro", "scale": 1.05, "at": ["L"], "at_add": {"up": 0.03}, "axis": {"up": 1.0}, "edge": {"fwd": 1.0}},
	# Arrancar (arrancar): el nabo entre las manos mientras sube
	"nabo": {"anims": ["arrancar"], "glb": "nabo_pro", "scale": 1.25, "at": ["RL", 0.5], "axis": {"up": 1.0}, "edge": {"fwd": 1.0}, "window": [0.34, 0.82]},
	# Rastrillar (rastrillar): largo, tocando el suelo adelante
	"rastrillo": {"anims": ["rastrillar"], "glb": "rastrillo_pro", "scale": 1.00, "at": ["RL", 0.3], "axis": {"fwd": 0.72, "up": -0.68}, "edge": {"up": -1.0}},
	# Pescar (pescar; al sacar la levanta: `lift`)
	"caña": {"anims": ["pescar", "sacar"], "glb": "cana_pescar_pro", "scale": 0.95, "at": ["R"], "axis": {"fwd": 0.80, "up": 0.56}, "edge": {"up": -1.0}},
	# Comer manzanas (comer)
	"manzana": {"anims": ["comer"], "glb": "manzana_pro", "scale": 1.10, "at": ["R"], "at_add": {"fwd": 0.03, "up": 0.02}, "axis": {"up": 1.0}, "edge": {"fwd": 1.0}},
	# Pelear (tajo, estocada): listas para cuando el juego las use
	"espada": {"anims": ["tajo"], "glb": "espada_pro", "scale": 1.05, "at": ["R"], "axis": {"faR": 0.65, "fwd": 0.35, "up": 0.45}, "edge": {"fwd": 1.0, "up": -0.4}},
	"lanza": {"anims": ["estocada"], "glb": "lanza_pro", "scale": 1.00, "at": ["RL", 0.45], "axis": {"hands": -1.0}, "edge": {"up": 1.0}},
}

## La caña al sacar el pez (render de Gemini): sube con `lift` (0 tendida … 1 arriba).
static func rod_axis(lift: float) -> Dictionary:
	return {"fwd": 0.76 - 0.36 * lift, "up": 0.58 + 0.36 * lift}

## Cuánto levanta la caña (puro; Gemini: sube en el tirón de "sacar" y vuelve): −1 si no está sacando.
static func rod_lift(anim_name: String, phase: float) -> float:
	if anim_name != "sacar": return -1.0
	return sin(minf(1.0, phase * 1.6) * PI)

## El largo de la caña, desde el puño, en metros de Gemini (su sedal sale de ahí: 1,60 × 0,95).
const ROD_TIP_M: float = 1.60 * 0.95

## ¿La regla de `kind` sirve con este gesto? (puro; `anims`)
static func fits(kind: String, anim: String) -> bool:
	return anim in (GRIPS.get(kind, {}).get("anims", []) as Array)

static func has(kind: String) -> bool:
	return GRIPS.has(kind) and ResourceLoader.exists(path_of(kind))

static func path_of(kind: String) -> String:
	return DIR + String(GRIPS.get(kind, {}).get("glb", "")) + ".glb"

## Los puntos de las manos en el mundo (con el esqueleto ya en la pose del cuadro): {R, L, eR, feet, fwd, right, s}. El
## agarre está a HAND_AT de la mano, de la muñeca hacia la base de los dedos (el promedio del índice y el pulgar: como
## arma la punta del hueso el importador de Blender que usó Gemini). `s`: la escala del cuerpo en el juego; `s_height`, la
## del alto (con la contextura: la altura de las manos se mide con esa).
static func hand_points(sk: Skeleton3D, s: float, s_height: float = -1.0) -> Dictionary:
	var g := sk.global_transform
	var out := {"R": _grip(sk, g, "Right"), "L": _grip(sk, g, "Left"), "s": s, "sh": s_height if s_height > 0.0 else s}
	var elbow := sk.find_bone("mixamorigRightForeArm")
	out["eR"] = g * sk.get_bone_global_pose(elbow).origin if elbow >= 0 else out.R
	var body := sk.get_parent() as Node3D
	var xf: Transform3D = body.global_transform if body else g
	out["feet"] = xf.origin
	out["fwd"] = _flat(xf.basis.z)
	out["right"] = _flat(-xf.basis.x)
	return out

static func _grip(sk: Skeleton3D, g: Transform3D, side: String) -> Vector3:
	var hand := sk.find_bone("mixamorig%sHand" % side)
	if hand < 0: return g.origin
	var head: Vector3 = sk.get_bone_global_pose(hand).origin
	var tips: Array = []
	for f in ["Index1", "Thumb1"]:
		var b := sk.find_bone("mixamorig%sHand%s" % [side, f])
		if b >= 0: tips.append(sk.get_bone_global_pose(b).origin)
	var tail: Vector3 = head
	if not tips.is_empty():
		tail = Vector3.ZERO
		for t in tips: tail += t
		tail /= float(tips.size())
	return g * head.lerp(tail, HAND_AT)

static func _flat(v: Vector3) -> Vector3:
	var f := Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length() > 0.0001 else Vector3.BACK

## Un vector de la regla (puro): la suma de sus términos con su peso.
static func vec(terms: Dictionary, pts: Dictionary) -> Vector3:
	var out := Vector3.ZERO
	var hands: Vector3 = pts.R - pts.L
	var fa: Vector3 = pts.R - pts.eR
	for k in terms:
		var w = terms[k]
		match String(k):
			"fwd": out += (pts.fwd as Vector3) * float(w)
			"right": out += (pts.right as Vector3) * float(w)
			"up": out += Vector3.UP * float(w)
			"hands": out += (hands.normalized() if hands.length() > 0.0001 else (pts.fwd as Vector3)) * float(w)
			"faR": out += (fa.normalized() if fa.length() > 0.0001 else (pts.fwd as Vector3)) * float(w)
			"up_h": out += Vector3.UP * (height(pts) * float(w[0]) + float(w[1]))
	return out

## La altura del agarre sobre los pies, en la escala de Gemini, menos 0,88 (la azada: `h_rel` de su render).
static func height(pts: Dictionary) -> float:
	var mid: Vector3 = (pts.R as Vector3).lerp(pts.L, 0.35)
	return (mid.y - (pts.feet as Vector3).y) / maxf(float(pts.get("sh", pts.s)), 0.01) * GEMINI_BODY - GEMINI_BODY

## Dónde va la herramienta (puro): la transformada en el mundo para la regla `rule` con las manos `pts`. `lift`: la caña al
## sacar el pez. Como `place_tool` de Gemini: el mango en +Y, el filo en +Z (ortogonal al mango) y la escala de Gemini
## llevada a la del cuerpo.
static func place(rule: Dictionary, pts: Dictionary, lift: float = -1.0) -> Transform3D:
	var at: Array = rule.get("at", ["R"])
	var origin: Vector3 = pts.R
	match String(at[0]):
		"L": origin = pts.L
		"RL": origin = (pts.R as Vector3).lerp(pts.L, float(at[1]))
	var k := float(pts.s) / GEMINI_BODY   # metros de Gemini → metros del juego
	if rule.has("at_add"): origin += vec(rule.at_add, pts) * k
	var axis := vec(rod_axis(lift) if lift >= 0.0 else rule.get("axis", {"up": 1.0}), pts)
	if rule.has("axis_rot"):
		var r: Array = rule.axis_rot
		axis = axis.rotated(pts.right if String(r[1]) == "right" else Vector3.UP, deg_to_rad(float(r[0])))
	axis = axis.normalized() if axis.length() > 0.0001 else Vector3.UP
	var edge := vec(rule.get("edge", {"fwd": 1.0}), pts)
	edge -= axis * edge.dot(axis)
	if edge.length() < 0.0001:   # el filo sobre el mango: uno cualquiera ortogonal (como Gemini)
		var ref := Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT
		edge = ref - axis * ref.dot(axis)
	edge = edge.normalized()
	var x := axis.cross(edge).normalized()
	return Transform3D(Basis(x, axis, edge).scaled(Vector3.ONE * float(rule.get("scale", 1.0)) * k), origin)

## ¿Se ve en esta fase de la animación? (puro; `window`)
static func shown_at(rule: Dictionary, phase: float) -> bool:
	if not rule.has("window"): return true
	var w: Array = rule.window
	return phase >= float(w[0]) and phase <= float(w[1])
