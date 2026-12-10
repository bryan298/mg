extends GutTest
## Los aldeanos y las herramientas de Gemini (lote 2, 10-dic): las reglas de agarre (ToolGrips), el golpe medido
## (AnimProbe), la animación del cuerpo entero (PeopleView.body_anim) y qué herramienta de Gemini va en cada oficio.

func _pts(fwd := Vector3(0, 0, 1)) -> Dictionary:
	# manos a la altura del pecho, la derecha adelante a la derecha del cuerpo (su derecha es −X), el codo atrás
	return {"R": Vector3(-0.2, 1.1, 0.3), "L": Vector3(0.1, 1.0, 0.2), "eR": Vector3(-0.25, 1.15, 0.0), "feet": Vector3.ZERO,
		"fwd": fwd, "right": Vector3(-fwd.z, 0, fwd.x) if fwd != Vector3(0, 0, 1) else Vector3(-1, 0, 0), "s": 0.88}

func test_el_agarre_es_como_el_place_tool_de_gemini() -> void:
	var pts := _pts()
	var xf := ToolGrips.place(ToolGrips.GRIPS.hacha, pts)
	var hands := ((pts.R as Vector3) - (pts.L as Vector3)).normalized()
	assert_almost_eq(xf.origin, pts.R, Vector3.ONE * 0.001, "el hacha sale de la mano derecha")
	assert_almost_eq(xf.basis.y.normalized(), hands, Vector3.ONE * 0.001, "el mango (+Y) sigue la línea de la izquierda a la derecha")
	var edge := xf.basis.z.normalized()
	assert_almost_eq(edge.dot(hands), 0.0, 0.001, "el filo (+Z), ortogonal al mango")
	assert_gt(edge.dot(Vector3(0, 0, 1)), 0.0, "y hacia adelante")
	assert_lt(edge.y, 0.0, "y hacia abajo")
	assert_almost_eq(xf.basis.y.length(), 1.08, 0.001, "su escala de Gemini (con el cuerpo a 0,88, la misma)")
	assert_gt(xf.basis.determinant(), 0.0, "sin espejarla")
	var big := pts.duplicate()
	big.s = 1.76
	assert_almost_eq(ToolGrips.place(ToolGrips.GRIPS.hacha, big).basis.y.length(), 2.16, 0.001, "con el cuerpo al doble, la herramienta al doble")

func test_la_azada_baja_con_las_manos() -> void:
	var pts := _pts()
	var high := ToolGrips.place(ToolGrips.GRIPS.azada, pts).basis.y.normalized()
	var low_pts := pts.duplicate()
	low_pts.R = (pts.R as Vector3) - Vector3(0, 0.5, 0)
	low_pts.L = (pts.L as Vector3) - Vector3(0, 0.5, 0)
	var low := ToolGrips.place(ToolGrips.GRIPS.azada, low_pts).basis.y.normalized()
	assert_lt(low.y, high.y, "con las manos más abajo, el mango apunta más abajo (up_h)")
	assert_almost_eq(ToolGrips.place(ToolGrips.GRIPS.azada, pts).origin, (pts.R as Vector3).lerp(pts.L, 0.35), Vector3.ONE * 0.001, "entre las manos")

func test_el_martillo_gira_sobre_la_derecha_y_la_bolsa_va_en_la_izquierda() -> void:
	var pts := _pts()
	var fa := ((pts.R as Vector3) - (pts.eR as Vector3)).normalized()
	var ham := ToolGrips.place(ToolGrips.GRIPS.martillo, pts).basis.y.normalized()
	assert_almost_eq(ham, fa.rotated(pts.right, deg_to_rad(68.0)).normalized(), Vector3.ONE * 0.001, "el antebrazo girado 68° sobre la derecha (como Gemini)")
	var bag := ToolGrips.place(ToolGrips.GRIPS.bolsa_semillas, pts)
	assert_almost_eq(bag.origin, (pts.L as Vector3) + Vector3.UP * 0.03, Vector3.ONE * 0.001, "en la izquierda, 3 cm arriba")

func test_la_caña_sube_al_sacar_y_el_nabo_solo_entre_las_manos() -> void:
	var pts := _pts()
	var still := ToolGrips.place(ToolGrips.GRIPS["caña"], pts).basis.y.normalized()
	var up := ToolGrips.place(ToolGrips.GRIPS["caña"], pts, ToolGrips.rod_lift("sacar", 0.31)).basis.y.normalized()
	assert_gt(up.y, still.y, "en el tirón, más arriba")
	assert_eq(ToolGrips.rod_lift("pescar", 0.5), -1.0, "pescando, la de siempre")
	assert_almost_eq(ToolGrips.rod_lift("sacar", 0.0), 0.0, 0.001)
	assert_false(ToolGrips.shown_at(ToolGrips.GRIPS.nabo, 0.1), "el nabo, antes de arrancarlo, no")
	assert_true(ToolGrips.shown_at(ToolGrips.GRIPS.nabo, 0.5))
	assert_true(ToolGrips.shown_at(ToolGrips.GRIPS.hacha, 0.1), "las demás, siempre")

func test_las_herramientas_de_gemini_estan_en_el_juego() -> void:
	for k in ToolGrips.GRIPS:
		assert_true(ResourceLoader.exists(ToolGrips.path_of(k)), "%s: %s" % [k, ToolGrips.path_of(k)])
	assert_false(ToolGrips.has("mayal"), "el mayal no lo hizo: sigue el de antes")

func test_el_golpe_se_mide_en_la_animacion() -> void:
	# las alturas de la mano medidas (40 muestras) en el talar viejo, el de Gemini y su martillar
	var old := PackedFloat32Array([0.87, 0.89, 0.93, 0.99, 1.08, 1.19, 1.31, 1.42, 1.53, 1.60, 1.65, 1.68, 1.70, 1.70, 1.69, 1.67, 1.60, 1.46, 1.27, 1.07, 0.91, 0.84, 0.81, 0.80, 0.79, 0.79, 0.79, 0.79, 0.79, 0.80, 0.80, 0.81, 0.81, 0.82, 0.83, 0.84, 0.85, 0.86, 0.87, 0.87])
	var gem := PackedFloat32Array([0.96, 0.98, 1.02, 1.08, 1.15, 1.24, 1.33, 1.40, 1.47, 1.52, 1.55, 1.58, 1.60, 1.61, 1.64, 1.77, 1.64, 1.26, 1.02, 0.92, 0.89, 0.90, 0.91, 0.91, 0.92, 0.91, 0.90, 0.90, 0.90, 0.90, 0.92, 0.93, 0.95, 0.96, 0.96, 0.96, 0.96, 0.96, 0.96, 0.96])
	assert_almost_eq(AnimProbe.hit_phase(old, 0.0), 0.525, 0.001, "el talar viejo: el 0,52 que se midió a mano")
	assert_almost_eq(AnimProbe.hit_phase(gem, 0.0), 0.475, 0.001, "el de Gemini pega antes")
	assert_eq(AnimProbe.hit_phase(PackedFloat32Array([1.0, 1.0, 1.0, 1.0]), 0.52), 0.52, "sin recorrido, el de antes")
	var mdl = load("res://assets/characters/aldeano_bloques.glb").instantiate()
	var sk: Skeleton3D = mdl.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = mdl.find_children("*", "AnimationPlayer", true, false)[0]
	assert_almost_eq(AnimProbe.hit_phase(AnimProbe.heights(sk, ap.get_animation("Building_6"), "mixamorigRightHand"), 0.52), 0.425, 0.03, "su martillar, en el modelo")
	mdl.free()

func test_la_animacion_del_cuerpo_entero() -> void:
	assert_eq(PeopleView.body_anim("Idle_3", false, true, false, false, false, false), PeopleView.ANIM_FALLEN, "caído")
	assert_eq(PeopleView.body_anim("Idle_3", false, true, true, false, false, false), PeopleView.ANIM_CARRIED, "al hombro de otro")
	assert_eq(PeopleView.body_anim("Idle_3", false, false, false, true, false, false), PeopleView.ANIM_SLEEP, "duerme en el suelo")
	assert_eq(PeopleView.body_anim("Walking_4", true, false, false, false, true, true), PeopleView.ANIM_PUSH, "con la carretilla (lo que lleva va en la caja)")
	assert_eq(PeopleView.body_anim("Walking_4", true, false, false, false, false, true), PeopleView.ANIM_CARRY_WALK, "con algo al hombro")
	assert_eq(PeopleView.body_anim("talar", false, false, false, false, false, true), "talar", "parado, la del paso")
	assert_eq(PeopleView.anim_for(false, {"k": "construir"}, 0.0), PeopleView.ANIM_BUILD, "construir martilla")
	assert_eq(PeopleView.anim_for(false, {"k": "curar"}, 0.0), PeopleView.ANIM_HEAL)
	assert_eq(PeopleView.anim_for(false, {"k": "carnear"}, 0.0), PeopleView.ANIM_TABLE)
	assert_eq(PeopleView.anim_for(false, {"k": "abrigarse"}, 0.0), PeopleView.ANIM_WARM)
	for a in PeopleView.FALLBACK: assert_true(PeopleView.ANIMS.has(PeopleView.FALLBACK[a]), "el respaldo de %s es de las de siempre" % a)

func test_que_herramienta_de_gemini_va_en_cada_oficio() -> void:
	assert_eq(PeopleView.pro_tool("hacha", {"k": "trabajar"}), "hacha")
	assert_eq(PeopleView.pro_tool("", {"k": "campo", "tarea": "sembrar"}), "bolsa_semillas", "sembrar: la bolsa en la mano")
	assert_eq(PeopleView.pro_tool("", {"k": "campo", "tarea": "cosechar", "cultivo": "nabo"}), "nabo", "arrancar: el nabo")
	assert_eq(PeopleView.pro_tool("hoz", {"k": "campo", "tarea": "cosechar", "cultivo": "trigo"}), "hoz")
	assert_eq(PeopleView.pro_tool("", {"k": "curar"}), "venda")
	assert_eq(PeopleView.pro_tool("mayal", {"k": "trillar"}), "", "el mayal: el de antes")
	assert_eq(PeopleView.pro_tool("", {"k": "esperar"}), "")

## El revisor (10-dic): cada regla, solo con el gesto para el que Gemini la armó; las habas no sacan un nabo; el respaldo
## nunca encadena (el while da una vuelta como mucho).
func test_lo_del_revisor_del_lote_2() -> void:
	assert_true(ToolGrips.fits("pala", "cavar"))
	assert_false(ToolGrips.fits("pala", "Idle_3"), "la pala con el quieto de la carbonera: la de antes")
	assert_false(ToolGrips.fits("martillo", "talar"), "el martillo del taller (golpe de talar): el de antes")
	assert_true(ToolGrips.fits("caña", "sacar"))
	for k in ToolGrips.GRIPS: assert_false((ToolGrips.GRIPS[k].get("anims", []) as Array).is_empty(), "%s dice sus gestos" % k)
	assert_eq(PeopleView.pro_tool("", {"k": "campo", "tarea": "cosechar", "cultivo": "habas"}), "", "las habas no sacan un nabo")
	for a in PeopleView.FALLBACK: assert_false(PeopleView.FALLBACK.has(PeopleView.FALLBACK[a]), "%s: su respaldo no tiene respaldo" % a)
	var pts := _pts()
	var tall := pts.duplicate()
	tall.sh = 0.88 * 1.06
	assert_ne(ToolGrips.height(tall), ToolGrips.height(pts), "la altura de las manos se mide con la del alto (la contextura)")
