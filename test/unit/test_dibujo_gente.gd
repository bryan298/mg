extends GutTest
## El dibujo de la gente por distancia (paso 7.2): la textura de huesos (BoneBake), el aspecto
## y lo que el shader de lejos recibe de cada persona.

func test_el_papel_de_cada_superficie() -> void:
	assert_eq(BoneBake.role_of("piel"), BoneBake.ROLE_SKIN)
	assert_eq(BoneBake.role_of("pelo"), BoneBake.ROLE_HAIR)
	assert_eq(BoneBake.role_of("barba"), BoneBake.ROLE_HAIR)
	assert_eq(BoneBake.role_of("tunica"), BoneBake.ROLE_CLOTHES)
	assert_eq(BoneBake.role_of("Vestido"), BoneBake.ROLE_CLOTHES)
	assert_eq(BoneBake.role_of("ojos"), BoneBake.ROLE_KEEP, "los ojos, tal cual")
	assert_eq(BoneBake.role_of("Cinturon"), BoneBake.ROLE_KEEP)

func test_las_filas_de_la_animacion() -> void:
	var info := [10, 24, BoneBake.FPS]   # empieza en la fila 10, 24 cuadros (0,8 s)
	assert_eq(BoneBake.frame_rows(info, 0.0), [10, 11, 0.0])
	var r := BoneBake.frame_rows(info, 0.5 / BoneBake.FPS)
	assert_eq([r[0], r[1]], [10, 11])
	assert_almost_eq(r[2], 0.5, 0.001, "a mitad de camino entre dos cuadros")
	var last := BoneBake.frame_rows(info, 23.5 / BoneBake.FPS)
	assert_eq([last[0], last[1]], [33, 10], "el último cuadro sigue con el primero: en bucle")
	assert_eq(BoneBake.frame_rows(info, 24.0 / BoneBake.FPS)[0], 10, "da la vuelta")

func test_hornear_un_modelo() -> void:
	var sc: PackedScene = load("res://assets/characters/aldeano_bloques.glb")
	var host := Node3D.new()
	add_child_autofree(host)
	var b := BoneBake.bake(sc, ["Walking_4", "Idle_3"], host)
	assert_eq(b.bones, 34)
	assert_eq(b.rows.keys(), ["Walking_4", "Idle_3"])
	var w: Array = b.rows.Walking_4
	var i: Array = b.rows.Idle_3
	assert_eq(w[0], 0)
	assert_eq(i[0], w[1], "las animaciones van una debajo de la otra")
	var img: Image = (b.texture as ImageTexture).get_image()
	assert_eq(img.get_width(), 34 * 3, "tres píxeles por hueso")
	assert_eq(img.get_height(), int(w[1]) + int(i[1]))
	# La malla fundida: todos los vértices de las superficies, con su color y su hueso
	var src: Mesh = (sc.instantiate().find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var total := 0
	for s in src.get_surface_count(): total += (src.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var arr: Array = (b.mesh as ArrayMesh).surface_get_arrays(0)
	assert_eq((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), total, "una superficie con todo")
	var custom: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var max_bone := 0.0
	for k in range(0, custom.size(), 4): max_bone = maxf(max_bone, custom[k])
	assert_lt(max_bone, 34.0, "cada vértice con un hueso que existe")

func test_el_aspecto_en_un_numero_y_de_vuelta() -> void:
	var code := PeopleView.look_code([5, 2, 7])
	assert_eq(code, 5 * 64 + 2 * 8 + 7)
	assert_eq([code / 64, (code / 8) % 8, code % 8], [5, 2, 7], "como lo desarma el shader")

func test_el_aspecto_de_una_persona() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var seen := {}
	for i in 200:
		var lk := Person.random_look(rng)
		assert_between(int(lk.pelo), 0, 5, "pelo de los seis comunes")
		assert_between(int(lk.piel), 0, PeopleBalance.SKIN_COUNT - 1)
		assert_between(int(lk.ropa), 0, 7)
		seen[lk.ropa] = true
	assert_gt(seen.size(), 5, "variedad de ropa")
	var p := Person.new()
	p.look = {"pelo": 1, "piel": 2, "ropa": 3}
	p.born = Person.born_for(30.0, 1.0)
	assert_eq(p.look_now(1.0), [1, 2, 3])
	p.born = Person.born_for(70.0, 1.0)
	assert_eq(p.look_now(1.0)[0], PeopleBalance.HAIR_GREY, "de grande, canoso")
	var q := Person.new()
	q.load_state(SaveGame.parse(SaveGame.to_text(SaveGame.build({"p": p.save_state()}, {"semilla": 1}, 1, 8.0, 0.0))).data.secciones.p)
	assert_eq(q.look, p.look, "el aspecto se guarda")

func test_caminar_queda_en_el_lugar() -> void:
	# La animación de Mixamo trae el avance de la cadera (1,5 m por ciclo): el cuerpo se
	# adelantaba y volvía de golpe ("caminan y retroceden"). En el lugar, la cadera empieza y
	# termina el ciclo en el mismo punto, y el avance que tenía es la velocidad sin patinar.
	var a := Animation.new()
	a.length = 1.0
	var tr := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(tr, NodePath("Armature/Skeleton3D:mixamorigHips"))
	for k in 5:
		a.position_track_insert_key(tr, k * 0.25, Vector3(0.0, 0.8 + 0.02 * (k % 2), 1.6 * k * 0.25))
	var speed := BoneBake.in_place(a)
	assert_almost_eq(speed, 1.6, 0.001, "avanzaba 1,6 por segundo")
	var first: Vector3 = a.track_get_key_value(tr, 0)
	var last: Vector3 = a.track_get_key_value(tr, 4)
	assert_almost_eq(Vector2(last.x, last.z).distance_to(Vector2(first.x, first.z)), 0.0, 0.001, "termina donde empezó")
	assert_almost_eq((a.track_get_key_value(tr, 1) as Vector3).y, 0.82, 0.001, "el sube y baja queda")
	assert_eq(BoneBake.in_place(a), speed, "arreglarla otra vez no cambia nada")

func test_el_modelo_camina_en_el_lugar() -> void:
	var sc: PackedScene = load("res://assets/characters/aldeano_bloques.glb")
	var ap: AnimationPlayer = sc.instantiate().find_children("*", "AnimationPlayer", true, false)[0]
	var walk := ap.get_animation("Walking_4")
	var speed := BoneBake.in_place(walk)
	assert_between(speed, 1.5, 2.3, "el modelo camina a ~1,9 unidades por segundo")
	for tr in walk.get_track_count():
		if walk.track_get_type(tr) == Animation.TYPE_POSITION_3D and str(walk.track_get_path(tr)).ends_with("Hips"):
			var n := walk.track_get_key_count(tr)
			var d: Vector3 = (walk.track_get_key_value(tr, n - 1) as Vector3) - (walk.track_get_key_value(tr, 0) as Vector3)
			assert_lt(Vector2(d.x, d.z).length(), 0.01, "la cadera no avanza en el ciclo")
