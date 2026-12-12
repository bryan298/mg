extends GutTest
## El área de trabajo (12-dic, ZoneRing): la pinta el suelo con hasta MAX_RINGS círculos de los globales `global_zoneN`.
## Antes era una malla que se rehacía midiendo el suelo (20 ms cada vez que se movía y la zona 3 m atrás del mouse).
## Lo que importa: moverla no rehace nada, cada círculo toma un lugar y lo suelta, y lo escondido no se pinta.

var _rings: Array = []

func _ring() -> ZoneRing:
	var z := ZoneRing.new()
	add_child_autofree(z)
	_rings.append(z)
	return z

func after_each() -> void:
	for z in _rings:
		if is_instance_valid(z): (z as ZoneRing).hide_ring()
	_rings.clear()

func test_se_muestra_y_se_mueve_sin_rehacer_nada() -> void:
	var z := _ring()
	assert_eq(z.center_now(), Vector3.INF, "escondida no se ve")
	z.show_at(Vector3(10, 0, 20), 24.0, null, true)
	assert_true(z.visible)
	assert_eq(z.center_now(), Vector3(10, 0, 20))
	z.show_at(Vector3(12.5, 0, 21), 24.0, null, true)
	assert_eq(z.center_now(), Vector3(12.5, 0, 21), "moverla es poner el centro nuevo")
	assert_eq(z.get_child_count(), 1, "sin malla nueva: solo los medallones")
	z.hide_ring()
	assert_false(z.visible)
	assert_eq(z.center_now(), Vector3.INF)

func test_cada_circulo_toma_su_lugar_y_lo_suelta() -> void:
	var a := _ring()
	var b := _ring()
	var c := _ring()
	var x := _ring()
	var d := _ring()
	for z in [a, b, c, x]: (z as ZoneRing).show_at(Vector3.ZERO, 10.0, null)
	var slots := [a._slot, b._slot, c._slot, x._slot]
	slots.sort()
	assert_eq(slots, [0, 1, 2, 3], "cuatro a la vez, cada uno en el suyo (la ficha del granero y el fantasma de otro)")
	d.show_at(Vector3.ZERO, 10.0, null)
	assert_eq(d._slot, -1, "un quinto no tiene lugar: no se pinta")
	b.hide_ring()
	assert_eq(b._slot, -1, "escondido suelta el lugar")
	d.show_at(Vector3(5, 0, 5), 10.0, null)
	assert_true(d._slot >= 0, "y lo toma el siguiente")
	assert_eq(d.center_now(), Vector3(5, 0, 5))

func test_escondido_por_quien_lo_contiene_suelta_el_lugar() -> void:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var z := ZoneRing.new()
	holder.add_child(z)
	_rings.append(z)
	z.show_at(Vector3(1, 0, 1), 10.0, null)
	assert_true(z._slot >= 0)
	holder.visible = false
	assert_eq(z._slot, -1, "la ficha que se cierra esconde el círculo")
	holder.visible = true
	assert_true(z._slot >= 0, "y vuelve con ella")
	z.hide_ring()

func test_los_medallones_se_rehacen_solo_si_cambiaron() -> void:
	var z := _ring()
	var marks := [[Vector3(3, 0, 3), "arbol"], [Vector3(4, 0, 2), "bayas"]]
	z.show_at(Vector3.ZERO, 10.0, null, true, marks)
	assert_eq(z._marks.multimesh.instance_count, 2)
	z.show_at(Vector3.ZERO, 10.0, null, false, marks)
	assert_eq(z._marks.multimesh.instance_count, 2, "rojo (lejos), los mismos medallones")
	z.show_at(Vector3(1, 0, 0), 10.0, null, true, [])
	assert_eq(z._marks.multimesh.instance_count, 0, "movida y sin nada adentro, sin medallones")
