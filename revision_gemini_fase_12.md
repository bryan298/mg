# Auditoría de Salmar — FASE 12: ¿Las pruebas y las sondas prueban algo?

- **Árbol auditado:** rama `gemini/arreglos-fases-7-10` con los cambios sin commitear del árbol de trabajo actual (101 archivos en `test/unit/`, 0 en `test/integration/`, 93 `tools/sondas/sonda_*.gd` —77 convertidas a `reloj_sonda.gd`—, `tools/pruebas.sh`, `tools/sondas/sondas_fijo.sh` y `tools/sondas/lote.sh`).
- **Baseline de mutación:** ejecutada exclusivamente sobre una copia externa en `/tmp/gemini_copia/repo` con `SALMAR_TMP=/tmp/gemini_copia` (1114 pruebas en 101 archivos en verde antes de mutar; copia eliminada al terminar). El repositorio no fue modificado salvo la creación de este informe.

## Resumen ejecutivo

- **12 hallazgos verificados** (todos **Seguro**, con causa y efecto citados): **7** en pruebas unitarias / estructura de pruebas (Pregunta 1) y **5** en sondas y runners (Pregunta 2).
- **Mutación (Pregunta 4):** de **10 arreglos** tomados de `SALMAR_DEVLOG.md` (uno por fase, Fases 1 a 10), **5 cayeron** en pruebas unitarias (Fases 1 a 5) y **5 sobrevivieron a las 1114 pruebas completas** (Fases 6, 7, 8, 9 y 10). Todos los huecos se deben a una de estas tres causas: (a) ninguna prueba unitaria instancia ni ejercita `src/main/main.gd` (`test/integration/` está vacío), (b) una prueba de unidad verifica funciones auxiliares puras sin llamar al punto donde ocurre la integración (`PeopleSim._run`, `Main.demolish_site`, `SiteCard._fill_unlocks`), o (c) la prueba mira forma/campos internos/contadores en vez de comportamiento (`test_revision_fase10.gd`).

---

## Parte 1 — Pruebas unitarias e integración que pasan con cualquier código

### H12-01. `test_revision_fase10.gd`: pruebas atadas a forma, campos internos y contadores que pasan con la lógica rota

- **Archivo y líneas:**
  - `test/unit/test_revision_fase10.gd:34-39` (`test_f10_01_homes_plan_intercambios_sin_flat_en_bucle_y_simetrico`)
  - `test/unit/test_revision_fase10.gd:106-113` (`test_f10_04_sites_index_jobs_sig_y_felling_huella`)
  - `test/unit/test_revision_fase10.gd:141-147` (`test_f10_05_people_sim_cachea_contexto_de_decide_por_cuadro`)
  - `test/unit/test_revision_fase10.gd:166-169` (`test_f10_06_wildlife_run_near_usa_grilla_espacial`)
  - `test/unit/test_revision_fase10.gd:179-183` (`test_f10_07_roads_index_y_road_routes_grafo_cacheado`)
  - `test/unit/test_revision_fase10.gd:205-208` (`test_f10_08_mourning_houses_indexado_y_exacto`)
  - `test/unit/test_revision_fase10.gd:224-229` (`test_f10_09_health_bars_no_sube_buffer_cuando_esta_vacio`)
- **Código citado:**
  ```gdscript
  # test/unit/test_revision_fase10.gd:34-39
  	Homes.plan(pp.all(), s, Vector3.ZERO, [Vector3.ZERO], Callable(), INF)
  	var hm := Homes.new()
  	assert_true("last_flat_calls" in hm, "Homes debe exponer métrica de llamadas a distancia plana")
  	var flats := int(hm.get("last_flat_calls")) if "last_flat_calls" in hm else 999999999
  	assert_lt(flats, 5000, "Homes.plan debe precalcular distancias persona-casa en O(N·H) sin repetirlas en cada iteración de intercambio")

  # test/unit/test_revision_fase10.gd:106-113
  	assert_true("_by_id" in s, "Sites debe mantener índice _by_id para get_site en O(1)")
  	...
  	assert_true(jb.has_method("site_sig"), "Jobs debe exponer firma relevante site_sig para ignorar ticks operativos")

  # test/unit/test_revision_fase10.gd:141-147
  	assert_true("_taken_frame" in sim and "_water_frame" in sim and "_fallen_frame" in sim, "PeopleSim debe tener cachés por cuadro para _decide")
  	for p in pp.all():
  		if p != victim: sim._decide(p)
  	if "_water_frame" in sim:
  		assert_eq(int(sim.get("_water_frame")), 77)
  		assert_eq(int(sim.get("_fallen_frame")), 77)
  		assert_eq(int(sim.get("_taken_frame")), 77)

  # test/unit/test_revision_fase10.gd:179-183
  	assert_true("_by_id" in r, "Roads debe mantener índice _by_id para get_road en O(1)")
  	...
  	assert_eq(int(rr.get("_graph_ver")) if "_graph_ver" in rr else -999, r.version, "RoadRoutes debe cachear la red por roads.version")

  # test/unit/test_revision_fase10.gd:205-208
  	assert_eq(sim.get_method_argument_count("_shelter_from_bell"), 3, "_shelter_from_bell debe aceptar lista prefiltrada de casas para no re-escanear sites por persona")
  	if sim.get_method_argument_count("_shelter_from_bell") == 3:
  		sim.call("_shelter_from_bell", a, bell, pre_homes)
  		assert_false(a.plan.is_empty())

  # test/unit/test_revision_fase10.gd:224-229
  	assert_true("_uploads" in hb, "HealthBars debe registrar subidas de buffer para evitar subidas redundantes en vacío")
  	var u0 := int(hb.get("_uploads")) if "_uploads" in hb else -1
  	hb._process(0.016)
  	hb._process(0.016)
  	var u1 := int(hb.get("_uploads")) if "_uploads" in hb else -2
  	assert_eq(u0, u1, "sin barras visibles no debe volver a reasignar multimesh.buffer en cada cuadro")
  ```
- **Qué falla (escenario concreto):** Las 7 pruebas comprueban que existan variables privadas (`_by_id`, `_taken_frame`, `_folks_grid`, `_graph_ver`, `_uploads`, `last_flat_calls`) o firmas (`has_method`, `get_method_argument_count`), pero no verifican que el resultado de la simulación siga siendo correcto ni que las optimizaciones estén conectadas:
  1. En la copia externa, al hacer que `Homes.plan` devuelva `[]` sin mudar a nadie (`last_flat_calls = 0`), `test_revision_fase10.gd` pasó **9 de 9**.
  2. Al hacer que `PeopleSim._taken_near` devuelva `[]` siempre tras actualizar `_taken_frame`, `test_revision_fase10.gd` pasó **9 de 9**.
  3. `test_f10_04_sites_index_jobs_sig_y_felling_huella` ni siquiera instancia `FellingView` (comprobado en mutación **M10**: revertir `_footprint_sig` en `src/world/felling_view.gd:63-68` deja las 1114 pruebas en verde).
  4. `test_f10_07` no comprueba que `RoadRoutes.best` invalide su caché cuando un tramo cambia de nivel o se borra; `test_f10_06` solo prueba dos puntos triviales (10 m y 400 m) sin contrastar contra fuerza bruta en bordes de celda.
- **Certeza:** Seguro (probado directamente en `/tmp/gemini_copia/repo`).
- **Gravedad:** Alta (toda la red de regresión de rendimiento de Fase 10 puede pasar con algoritmos rotos o desenchufados).
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:**
  - `Homes.plan`: comparar las mudanzas exactas contra una referencia directa (fuerza bruta sin caché) en decenas de casos deterministas al azar con familias y solteros, además de verificar ahorro neto de distancia.
  - `PeopleSim._taken_near` / `WildlifeRun._near`: comparar la salida de la grilla espacial contra un recorrido lineal sobre los mismos aldeanos (incluyendo bordes de celda de 40 m y cambios dentro del mismo cuadro).
  - `FellingView`: emitir `sites.changed` por un cambio operativo (`store_fuel`) y verificar que `_dirty` sigue `false` (o que no reconstruye), y emitirlo tras cambiar huella/demoler y verificar que sí reconstruye.
  - `RoadRoutes`: pedir ruta, bajar/subir el nivel de un tramo o quitarlo y comprobar que la ruta devuelta cambia acorde al nuevo grafo.
  - `HealthBars`: comprobar que al pasar de 0 barras a 1 barra herida y volver a 0 se actualiza `shown` y el `visible_instance_count` del MultiMesh.

---

### H12-02. `test_f7_03_demoler_comprueba_carga_antes_de_forget_sites` afirma una variable que fijó la propia prueba sin llamar nunca a `demolish_site` ni `forget_sites`

- **Archivo y líneas:** `test/unit/test_revision_fase7.gd:77-95`
- **Código citado:**
  ```gdscript
  	var w := _adult(pp, Vector3(21, 0, 21))
  	w.job = saw
  	w.carry = "tablones"
  	w.carry_n = 1
  	w.plan = [Plan.drop(Vector3(22, 0, 20), "guarda tablones", own_pile)]
  	w.step = 0
  	...
  	assert_true(sim.has_method("carried_by_affected"), "PeopleSim debe calcular las cargas afectadas antes de forget_sites")
  	if not sim.has_method("carried_by_affected"): return
  	var ids := Demolition.ids_of(s, saw)
  	var own := Demolition.own_piles(st, ids)
  	var carried: Array = sim.call("carried_by_affected", ids, own)
  	var why: String = Demolition.new().call("why_not", s, st, saw, carried)
  	assert_ne(why, "", "debe frenar antes de forget_sites cuando el trabajador lleva el único bien sin otra pila")
  	assert_eq(w.job, saw, "el trabajador conserva su puesto si la demolición se frena")
  ```
- **Qué falla (escenario concreto):** La prueba nunca llama a `Main.demolish_site` ni a `sim.forget_sites`: fija `w.job = saw` en la línea 77, llama únicamente a dos consultas de solo lectura (`carried_by_affected` y `Demolition.why_not`) y luego afirma `assert_eq(w.job, saw)` en la línea 95. Si en `src/main/main.gd:1057-1059` se revierte el arreglo (llamando `forget_sites` antes de comprobar `why_not`, despidiendo y desalojando a la gente cuando la demolición se frena), **esta prueba —y las 1114 pruebas completas— siguen pasando** (comprobado en mutación **M7**).
- **Certeza:** Seguro (probado en mutación **M7**: 1114/1114 en verde sin las líneas `main.gd:1057-1059`).
- **Gravedad:** Alta (regresión directa del despido/desalojo al frenarse una demolición).
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Extraer o invocar la secuencia real de demolición (`Main.demolish_site` en una prueba de integración o un helper `Demolition.execute(...)` usado por `Main`), verificar que cuando `why != ""` devuelve el motivo y que `w.job == saw`, `w.home` y `w.plan` siguen intactos después de intentar demoler.

---

### H12-03. `test_la_leña_y_la_despensa_reservan_todo_lo_que_llevan` esconde las aserciones detrás de `if` y las tapa con `assert_true(true)`

- **Archivo y líneas:** `test/unit/test_revision_fase4_6.gd:84-91`
- **Código citado:**
  ```gdscript
  	var d := Decider.choose(a, ctx)
  	if String(d.why[0][0]) == "abastecer":
  		assert_eq(int(d.get("reserve_n", 1)), PeopleBalance.FIREWOOD_CARRY, "los dos atados")
  	s.store_fuel(hut, "leña", 8)
  	d = Decider.choose(a, ctx.merged({"air": 15.0, "hour": 14.0}, true))
  	if String(d.why[0][0]) == "despensa":
  		assert_eq(int(d.get("reserve_n", 1)), PeopleBalance.FOOD_CARRY, "las raciones que lleva")
  	assert_true(true)
  ```
- **Qué falla (escenario concreto):** Hoy ambos `if` entran (verificado en las mutaciones M5a y M5b), pero si un cambio futuro en `Decider` hace que `a` elija `"campamento"` o `"agua"` en vez de `"abastecer"` o `"despensa"`, los bloques `if` se saltean silenciosamente y el `assert_true(true)` de la línea 91 impide que GUT marque la prueba como *Risky* (0 aserciones). La prueba seguiría dando verde sin haber comprobado ninguna reserva.
- **Certeza:** Seguro (código citado: ambos `assert_eq` están condicionados y seguidos por `assert_true(true)`).
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Reemplazar ambos `if` y el `assert_true(true)` por `assert_eq(String(d.why[0][0]), "abastecer")` y `assert_eq(String(d.why[0][0]), "despensa")` incondicionales, seguidos directamente por los `assert_eq` de `reserve_n`.

---

### H12-04. Aserciones tautológicas en `test_mercado_area.gd:85` y `test_puestos.gd:320`

- **Archivo y líneas:**
  - `test/unit/test_mercado_area.gd:79-85`
  - `test/unit/test_puestos.gd:317-320`
- **Código citado:**
  ```gdscript
  # test/unit/test_mercado_area.gd:79-85
  	var r := Marketplace.assign_rubros(12, all)
  	assert_eq(r.size(), 12)
  	assert_eq(r.count("verduras"), 5, "40 % de 12, redondeado")
  	assert_eq(r.count("lena"), 3)
  	assert_gte(r.count("pescado"), 2)
  	assert_gte(r.count("panos"), 1)
  	assert_eq(r, r.duplicate().map(func(x): return x), "")

  # test/unit/test_puestos.gd:317-320
  	var d := Decider.choose(p, ctx)
  	assert_eq(d.why[0][0], "oficio", "a las 15 también: ya no hay hora de acostarse (7-dic)")
  	var said := Plan.describe(d.plan[1]) if d.plan.size() > 1 else ""
  	assert_true(d.why[0][0] != "puesto" or said.contains("es tarde para otro viaje"), "y si espera, dice por qué: %s" % said)
  ```
- **Qué falla (escenario concreto):**
  - `r.duplicate().map(func(x): return x)` devuelve siempre una copia idéntica de `r`, así que `test_mercado_area.gd:85` es verdadera para cualquier `Array`.
  - En `test_puestos.gd:320`, la línea 318 ya exigió `d.why[0][0] == "oficio"`, de modo que `d.why[0][0] != "puesto"` es siempre verdadero; es un resto de cuando antes del 7-dic existía la regla de "es tarde para otro viaje" (ahora esa segunda parte del `or` es código muerto que nunca puede fallar).
- **Certeza:** Seguro.
- **Gravedad:** Baja.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Borrar la línea 85 de `test_mercado_area.gd` (la agrupación por rubro ya se verifica en las líneas 92–95) y borrar las líneas 319–320 de `test_puestos.gd` (o si la cadena `"es tarde para otro viaje"` ya no existe, limpiar el comentario y la línea muerta).

---

### H12-05. `test_con_hambre_fuerte_come_lo_mas_cerca` permite que la prueba pase si `Decider` deja de elegir `"comer"`

- **Archivo y líneas:** `test/unit/test_reglas_vigiladas.gd:111-130`
- **Código citado:**
  ```gdscript
  	var calm: Dictionary = Decider.choose(p, ctx)
  	...
  	assert_true(str(calm.plan.map(func(x): return x.get("que", ""))).contains("bayas") or calm.why[0][0] != "comer", "sin apuro, la variedad sigue mandando")
  	...
  	var calm_cold: Dictionary = Decider.choose(p, cold_ctx)
  	assert_false(str(calm_cold.plan.map(func(x): return x.get("que", ""))).contains("bayas"), "con frío, las bayas lejos no: %s" % str(calm_cold.plan.map(func(x): return x.get("que", ""))))
  	...
  	var calm_near: Dictionary = Decider.choose(p, cold_ctx)
  	assert_true(str(calm_near.plan.map(func(x): return x.get("que", ""))).contains("bayas") or calm_near.why[0][0] != "comer", "con las bayas cerca, la variedad: %s" % str(calm_near.plan.map(func(x): return x.get("que", ""))))
  ```
- **Qué falla (escenario concreto):** Si un ajuste en `eat_score` o `MEAL_HOURS` hace que con `saciedad = 50.0` a las 12 h el aldeano elija `"campamento"` en vez de `"comer"`, las líneas 116 y 130 pasan por la rama `or calm.why[0][0] != "comer"`, y la línea 123 pasa porque el plan de `"campamento"` tampoco contiene `"bayas"`. Las tres comprobaciones sobre variedad vs. frío quedarían mudas.
- **Certeza:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Afirmar explícitamente `assert_eq(String(calm.why[0][0]), "comer")`, `assert_eq(String(calm_cold.why[0][0]), "comer")` y `assert_eq(String(calm_near.why[0][0]), "comer")` (ajustando `saciedad` a 45 si hace falta que coma sin depender de `MEAL_HOURS`) y quitar las cláusulas `or ... != "comer"`.

---

### H12-06. `test_f9_02_professions_window_tiene_scroll_y_entra_en_pantalla` acepta un panel que desborda una pantalla de 720 px

- **Archivo y líneas:** `test/unit/test_revision_fase9.gd:51-53` (contra `src/ui/professions_window.gd:143-148`)
- **Código citado:**
  ```gdscript
  # test/unit/test_revision_fase9.gd:51-53
  	var scrolls := win._panel.find_children("*", "ScrollContainer", true, false)
  	assert_eq(scrolls.size(), 1, "la lista de 31 oficios debe ir dentro de un ScrollContainer")
  	assert_lt(win._panel.get_combined_minimum_size().y, 700.0, "la ventana no debe exigir ~1800 px de alto mínimo")

  # src/ui/professions_window.gd:143-148
  	holder.anchor_top = 0.0
  	holder.anchor_bottom = 1.0
  	holder.offset_left = -366.0
  	holder.offset_right = -20.0
  	holder.offset_top = 90.0
  	holder.offset_bottom = -96.0
  ```
- **Qué falla (escenario concreto):** En un viewport de 1280×720, el espacio vertical entre `offset_top = 90` y `offset_bottom = -96` es **534 px**. Pedir solo `< 700.0` acepta un panel cuyo mínimo sea 699 px (desbordando 165 px por debajo de la barra inferior en 720p). Además la prueba no comprueba `anchor_bottom == 1.0` ni `offset_bottom < 0`: si se quitara el tope inferior (`offset_bottom`), la ventana volvería a crecer sin límite y la prueba seguiría pasando.
- **Certeza:** Seguro.
- **Gravedad:** Baja.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Comprobar `assert_lte(win._panel.get_combined_minimum_size().y, 534.0)` (el alto disponible en 720p), `assert_eq(win._panel.anchor_bottom, 1.0)` y `assert_lt(win._panel.offset_bottom, 0.0)`.

---

### H12-07. `test_formas_distintas_entre_lagos` aprueba con `pass_test` si faltan lagos, y `test/integration/` está completamente vacío

- **Archivo y líneas:** `test/unit/test_lagos.gd:60-68` y directorio `test/integration/`
- **Código citado:**
  ```gdscript
  # test/unit/test_lagos.gd:60-68
  func test_formas_distintas_entre_lagos() -> void:
  	var otra := IslandGenerator.generate(42)
  	var todas: Array = t.lakes + otra.lakes
  	if todas.size() < 2:
  		pass_test("una sola")
  		return
  	var a: Dictionary = todas[0]
  	var b: Dictionary = todas[1]
  	assert_true(absf(a.stretch - b.stretch) > 0.02 or absf(a.bend - b.bend) > 0.02 or a.seed != b.seed, "cada lago con su forma")
  ```
- **Qué falla (escenario concreto):**
  1. Si `IslandGenerator` se rompe y genera 0 lagos, `test_formas_distintas_entre_lagos` devuelve `pass_test("una sola")` y pasa (aunque otro test del mismo archivo detectaría 0 lagos en la semilla 1234, esta prueba en particular oculta el fallo de la semilla 42).
  2. `tools/pruebas.sh:12` busca `test/integration/test_*.gd`, pero `test/integration/` tiene **0 archivos**. Como consecuencia directa, toda la lógica de cableado y reglas en `src/main/main.gd` (`demolish_site`, `_on_site_cancelled`, `_rebalance_markets`, `_check_enclosure`, `_check_waiting`, `_on_site_changed`, `_check_stores`, `_check_zones`) carece de pruebas GUT, que fue exactamente la causa de los huecos **M7** y **M8** en mutación.
- **Certeza:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** En `test_lagos.gd:63`, usar `assert_gte(todas.size(), 2, ...)` en vez de `pass_test` + `return`. Para `main.gd`, crear pruebas en `test/integration/` o extraer sus reglas puras/orquestadores testeables (demolición, rebalanceo de mercados, encierro, avisos).

---

## Parte 2 — Sondas y runners con chequeos que nunca fallan o salidas silenciosas

### H12-08. `sondas_fijo.sh` siempre sale con código 0, ~55 sondas salen con código 0 en `TIMEOUT` o con `fails > 0`, y ni `sondas_fijo.sh` ni `lote.sh` detectan `Parse Error` ni `oks=0`

- **Archivo y líneas:**
  - `tools/sondas/sondas_fijo.sh:18-27`
  - `tools/sondas/lote.sh:23-35`
  - Ejemplo representativo de ~55 sondas: `tools/sondas/sonda_ahumadero.gd:68,198`, `tools/sondas/sonda_almacen.gd:74`, `tools/sondas/sonda_bueyes.gd:78`, `tools/sondas/sonda_campamento.gd:65`, `tools/sondas/sonda_lena.gd:103`
- **Código citado:**
  ```bash
  # tools/sondas/sondas_fijo.sh:21-27
    SALMAR_SONDAS=${SALMAR_AGENTE:-}${MODO}_$s perl -e 'alarm 660; exec @ARGV' "$G" --path . --audio-driver Dummy --resolution 1600x900 "${FIJO[@]}" -s tools/sondas/sonda_$s.gd -- semilla=1234 "${PASO[@]}" > $log 2>&1
    rc=$?
    echo "$s $MODO $(( $(date +%s) - t )) s salida=$rc oks=$(grep -c '^OK' $log) fallas=$(grep -c '^FALLA' $log) errores=$(grep -c 'SCRIPT ERROR' $log) timeout=$(grep -c 'TIMEOUT' $log)"
  }
  export -f run_one; export G OUT MODO SALMAR_AGENTE
  printf '%s\n' "${LISTA[@]}" | xargs -P 4 -I{} bash -c 'run_one {}'
  echo SONDAS_FIJO_LISTAS

  # tools/sondas/lote.sh:28 y 35
    ... echo "$s fallas=$(grep -c '^FALLA' $OUT/$s.log) errores=$(grep -c 'SCRIPT ERROR' $OUT/$s.log) timeout=$(grep -c 'TIMEOUT' $OUT/$s.log) oks=$(grep -c '^OK' $OUT/$s.log) salida=$rc"
  ...
  awk '!(/fallas=0 errores=0 timeout=0/ && /salida=0( |$)/)' $OUT/sondas.txt | grep . || echo "todas sin fallas"
  ```
  ```gdscript
  # Ejemplo en ~55 sondas (p. ej. tools/sondas/sonda_ahumadero.gd:68 y 198):
  	if Reloj.ms() > 300000: print("TIMEOUT"); quit(); return false
  ...
  	print("AHUMADERO: %s" % ("todo bien" if fails == 0 else "%d fallas" % fails))
  	quit()
  ```
- **Qué falla (escenario concreto):**
  1. `tools/sondas/sondas_fijo.sh` termina siempre con `echo SONDAS_FIJO_LISTAS` (código de salida `0`), aunque todas las sondas tengan `FALLA`, `SCRIPT ERROR`, `TIMEOUT` o mueran por `alarm 660` (`salida=142`). Cualquier automatización o comando encadenado con `&&` cree que pasó.
  2. Ni `sondas_fijo.sh:23` ni `lote.sh:28` buscan `Parse Error` (solo `'SCRIPT ERROR'`). Si una sonda tiene un error de sintaxis que no imprime `SCRIPT ERROR` y Godot sale con código `0`, o si una sonda sale temprano antes de sus chequeos con `quit()` sin imprimir `FALLA` (0 OKs), `lote.sh:35` ve `fallas=0 errores=0 timeout=0 salida=0` y reporta **"todas sin fallas"**.
  3. Además, 17 sondas (`sonda_aldea_fotos.gd`, `sonda_aldeano_cerca.gd`, `sonda_carga.gd`, `sonda_cuadros.gd`, `sonda_estaciones.gd`, `sonda_lobos_aldea.gd`, `sonda_mercado_maqueta.gd`, `sonda_multitud.gd`, `sonda_mundo.gd`, `sonda_nav_debug.gd`, `sonda_navegacion.gd`, `sonda_noche.gd`, `sonda_paso.gd`, `sonda_referencias.gd`, `sonda_rendimiento.gd`, `sonda_suelo.gd`, `sonda_vitrina.gd`) no tienen ningún `FALLA` ni `OK` —son de fotos o medición— y al entrar en `lote.sh` con `oks=0`, impiden distinguir fácilmente una sonda funcional rota con `oks=0` de una sonda de fotos.
  4. Al correr una de las ~55 sondas directamente con Godot, un `TIMEOUT` o `fails > 0` devuelve `exit code 0` porque llama `quit()` en vez de `quit(1)` / `quit(1 if fails > 0 else 0)`.
- **Certeza:** Seguro.
- **Gravedad:** Alta (el runner oficial de sondas de paso fijo nunca devuelve error y `lote.sh` puede pasar por alto errores de parseo o salidas con 0 `OK`).
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:**
  - En `sondas_fijo.sh` y `lote.sh`, contar `grep -cE 'SCRIPT ERROR|Parse Error'` en `errores=`, devolver código distinto de 0 si alguna sonda tiene `fallas > 0`, `errores > 0`, `timeout > 0`, `salida != 0`, o `oks == 0` (para las sondas con `_check`).
  - En todas las sondas, usar `quit(1)` en `TIMEOUT` y `quit(1 if fails > 0 else 0)` al finalizar.

---

### H12-09. `sonda_lena.gd`: `_wait` invertido en fase 6, chequeo de luz de ventana que pasa si no hay leña (`not lit or ...`) y precedencia `and`/`or` en línea 294

- **Archivo y líneas:** `tools/sondas/sonda_lena.gd:38,188-193,294,315-316`
- **Código citado:**
  ```gdscript
  # tools/sondas/sonda_lena.gd:38
  func _wait(ms: int) -> bool: return Reloj.ms() - t0 < ms

  # tools/sondas/sonda_lena.gd:188-193
  		6:
  			# Se termina la leña de la choza: el aviso arriba, el copo encima, sin humo
  			if not ran_out: return false
  			if not saw_cold_badge and not _wait(6000): return false
  			_check("con frío aparece el copo sobre la choza sin leña", saw_cold_badge, "aire %.1f°" % m.people_sim.air_c)

  # tools/sondas/sonda_lena.gd:294
  			_check("y su meta", c._goal_row.visible and "Leña:" in c._zone_text.text or "llegó a la meta" in c._zone_text.text, c._zone_text.text)

  # tools/sondas/sonda_lena.gd:315-316
  			var lit: bool = m.sites.firewood_of(m.sites.get_site(hut)) > 0.0
  			_check("de noche la luz del fuego sale por la ventana", not lit or m.sites_view._nodes[hut].light.visible, "noche %.2f" % m.atmosphere.night_amount)
  ```
- **Qué falla (escenario concreto):**
  1. **Línea 191 (`not _wait(6000)`):** `_wait(6000)` devuelve `true` mientras NO pasaron 6 s y `false` cuando ya pasaron. Con `not _wait(6000)` invertido: durante los primeros 6 s `not _wait(6000)` es `false`, así que no espera nada y evalúa `saw_cold_badge` en el primer cuadro; si por cualquier demora `saw_cold_badge` fuera `false` pasados 6 s, `not _wait(6000)` pasa a `true` y la sonda queda trabada para siempre en fase 6 hasta el `TIMEOUT` de 300 s.
  2. **Línea 316 (`not lit or ...`):** si la choza se quedó sin leña antes de la fase 17 (`lit == false`), `not lit` es `true` y la sonda imprime `OK de noche la luz del fuego sale por la ventana` sin que haya luz ni fuego.
  3. **Línea 294 (precedencia):** en GDScript `and` tiene mayor precedencia que `or`, así que la expresión se evalúa como `(c._goal_row.visible and "Leña:" in ...) or "llegó a la meta" in ...`: cuando la leñera llegó a la meta, aunque `c._goal_row` esté oculto por un bug de UI, el chequeo da `OK`.
- **Certeza:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:**
  - Línea 191: `if not saw_cold_badge and _wait(6000): return false`.
  - Línea 316: exigir `lit and m.sites_view._nodes[hut].light.visible` (son dos condiciones: que la choza tenga fuego Y que la luz esté encendida).
  - Línea 294: `c._goal_row.visible and ("Leña:" in c._zone_text.text or "llegó a la meta" in c._zone_text.text)`.

---

### H12-10. `.all(...)` sobre listas potencialmente vacías en `sonda_despensa.gd`, `sonda_jabali.gd` y `sonda_fauna.gd`

- **Archivo y líneas:**
  - `tools/sondas/sonda_despensa.gd:120-143`
  - `tools/sondas/sonda_jabali.gd:114` y `269`
  - `tools/sondas/sonda_fauna.gd:150-152`
- **Código citado:**
  ```gdscript
  # tools/sondas/sonda_despensa.gd:120-143
  			for p in m.people.all():
  				if p.home == hut and c.portraits.get_for(p) == null: all_ready = false
  			if not all_ready and _wait(4000): return false
  			...
  			var faces := []
  			for p in m.people.all():
  				if p.home != hut: continue
  				...
  			_check("en pausa, el panel de la casa muestra las caras de los que viven", faces.all(func(f): return not "sin retrato" in f and not f.ends_with(": 0.00")), str(faces))

  # tools/sondas/sonda_jabali.gd:114 y 269
  			_check("de día hozan por su lugar", _states().all(func(s): return s in ["hoza", "camina", "quieto"]), str(_states()))
  ...
  			_check("de noche, echados en el revolcadero", _states().all(func(s): return s == "echado"), str(_states()))

  # tools/sondas/sonda_fauna.gd:150-152
  			var ids := _herd_ids()
  			var states: Array = ids.map(func(id): return m.wildlife_run.state(id))
  			_check("pasado el susto, vuelve a pastar", states.all(func(s): return s in ["pasta", "camina", "quieto"]), str(states))
  ```
- **Qué falla (escenario concreto):** En GDScript, `[].all(...)` devuelve siempre `true`:
  - En `sonda_despensa.gd:143`, si todos los vecinos se mudaron o murieron y nadie vive en `hut`, `all_ready` queda en `true`, `faces` es `[]` y `faces.all(...)` imprime `OK en pausa, el panel de la casa muestra las caras de los que viven`.
  - En `sonda_jabali.gd:269` (justo después de que el cazador mató jabalíes en las fases 8–10), si la piara quedó en 0 jabalíes vivos, `_states()` es `[]` y `_states().all(...)` imprime `OK de noche, echados en el revolcadero`. Lo mismo en línea 114 si el revolcadero naciera vacío.
  - En `sonda_fauna.gd:152`, si los ciervos de la manada desaparecieron o murieron durante la huida en fase 8, `ids` es `[]` y `states.all(...)` imprime `OK pasado el susto, vuelve a pastar`.
- **Certeza:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Anteponer `not faces.is_empty() and ...`, `not _states().is_empty() and ...` y `not states.is_empty() and ...` en cada chequeo.

---

### H12-11. `sonda_torre.gd:68-81` chequea en el mismo cuadro el estado de sueño al raso que la propia sonda forzó a mano

- **Archivo y líneas:** `tools/sondas/sonda_torre.gd:68-81`
- **Código citado:**
  ```gdscript
  			for p in m.people.all():   # todos a su manta, acostados (como a la noche)
  				var at: Vector3 = sim.tent_of(p)
  				spots[Vector2i(roundi(at.x * 10.0), roundi(at.z * 10.0))] = true
  				p.position = at
  				var nap = load("res://src/people/plan.gd").sleep("duerme al raso, sobre su manta")
  				nap["raso"] = true
  				p.plan = [nap]
  				p.step = 0
  				p.step_t = 0.0
  				p.walking = false
  				p.needs["descanso"] = 8.0   # cansados: no se levantan enseguida
  			_check("cada uno en su lugar: ninguno encima de otro", spots.size() == m.people.count(), "%d lugares para %d" % [spots.size(), m.people.count()])
  			_check("acostados se los ve (no están adentro de nada)", m.people.all().all(func(p): return not p.hidden()))
  			_check("y descansan como dormidos", m.people.all().all(func(p): return p.resting()))
  ```
- **Qué falla (escenario concreto):** Las líneas 72–77 fabrican a mano un paso `Plan.sleep(...)` con `nap["raso"] = true` y `p.walking = false`, y en las líneas 80–81 —sin dejar correr un solo cuadro de simulación— comprueban `not p.hidden()` y `p.resting()`. Si `Decider.choose` olvidara poner `raso = true` al mandar a dormir al raso a un aldeano sin casa, estos dos chequeos de `sonda_torre.gd` seguirían dando `OK` porque prueban el diccionario que la propia sonda armó.
- **Certeza:** Seguro.
- **Gravedad:** Media.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Bajar `p.needs["descanso"] = 8.0`, dejar que `Decider` y `PeopleSim` decidan y ejecuten el plan de dormir al raso, y recién entonces comprobar `not p.hidden()` y `p.resting()`.

---

### H12-12. `sonda_empalizada.gd:67` tiene un `or true` literal que desactiva su condición de búsqueda

- **Archivo y líneas:** `tools/sondas/sonda_empalizada.gd:58-69`
- **Código citado:**
  ```gdscript
  func _find_square() -> bool:
  	for ring in range(30, 140, 6):
  		for j in 16:
  			C = _g(t.spawn + Vector3(cos(j * TAU / 16.0), 0, sin(j * TAU / 16.0)) * float(ring))
  			K = [_g(_rot(-H, -H)), _g(_rot(H, -H)), _g(_rot(H, H)), _g(_rot(-H, H))]
  			if m.wall_tool.check(K + [K[0]]) != "": continue
  			var trees := 0
  			for i in 4: trees += m.wall_tool.trees_on(K[i], K[(i + 1) % 4]).size()
  			if trees > 0: continue
  			if m.wall_tool.check([_g(_rot(-H - 6, H * 0.5)), _g(_rot(-H + 3, H * 0.5))]) == "" or true:   # el cruce (paso 4) va sobre el lado 3
  				return true
  	return false
  ```
- **Qué falla (escenario concreto):** El `or true` vuelve siempre verdadero el `if` de la línea 67, anulando la comprobación de que el tramo transversal del paso 4 quepa sin pisar obstáculos o pendientes. Si en otra semilla o con otro obstáculo el primer cuadrado libre cae con pendiente/agua en `(-H - 6, H * 0.5)`, `_find_square()` lo acepta igual y el paso 4 de la sonda falla por causa del terreno en vez del cruce.
- **Certeza:** Seguro.
- **Gravedad:** Baja.
- **Clase de error:** Prueba que no prueba.
- **Qué debería comprobar en su lugar:** Quitar `or true` (o si la intención era aceptar cualquier cuadrado sin comprobar el cruce, borrar el `if` y dejar el comentario claro).

---

## Parte 3 — Tabla de mutación (10 arreglos de `SALMAR_DEVLOG.md`, Fases 1 a 10)

Metodología: en `/tmp/gemini_copia/repo` (copia exacta del árbol de trabajo actual), se deshizo cada arreglo de a uno, se corrió primero el filtro del área y, si pasaba, el lote completo `SALMAR_TMP=/tmp/gemini_copia /tmp/gemini_copia/repo/tools/pruebas.sh` (101 archivos, 1114 pruebas).

| # | Arreglo (`SALMAR_DEVLOG.md`) | Mutación aplicada en la copia (`archivo:línea`) | ¿Cae alguna prueba? | Qué prueba cae (o hueco) |
|---|---|---|---|---|
| **M1** | **Fase 1** (`L4509`): lejos de la cámara, el tiempo caminado gasta necesidades (`SimStep.Lod.walked` → `think`) | `src/people/people_sim.gd:446`: `p.need_t += dt + walked` → `p.need_t += dt` | **Sí** | `test/unit/test_revision_fase1.gd::test_lejos_de_la_camara_camina_y_gasta_igual` (`99.878 != 93.16 ± 0.3`) |
| **M2** | **Fase 2** (`L4533`): cazador acostado, herido o enfermo no sale a defender de los lobos | `src/people/people_sim.gd:2316`: comentar guardia `if h.hidden() or h.health < Decider.REST_BELOW or h.sick != "": continue` | **Sí** | `test/unit/test_revision_fase2_3.gd::test_al_cazador_acostado_no_lo_llaman_a_pelear` (`"cazar" != "paciente"`) |
| **M3** | **Fase 3** (`L4538`): el paso marcado `lejos` no se ejecuta desde lejos (`_far_step`) | `src/people/people_sim.gd:519`: comentar `if st.get("lejos", false) == true and not String(st.k) in FAR_OK: return _far_step(...)` | **Sí** | `test/unit/test_revision_fase2_3.gd::test_no_se_mete_adentro_desde_lejos` y `test/unit/test_revision_fase4_6.gd::test_la_pila_que_no_alcanza_no_se_elige` |
| **M4** | **Fase 4** (`L4555`): los acarreos en camino a obras se rearman al cargar (`Sites.restore_hauls`) | `src/work/sites.gd:1783-1784`: hacer `return` inmediato en `restore_hauls` | **Sí** | `test/unit/test_revision_fase4_5_6.gd::test_lo_que_venia_a_la_obra_se_rearma` (`6 != 1` y `6 != 3`) |
| **M5** | **Fase 5** (`L4556`): la leña y la despensa reservan todo lo que llevan (`reserve_n`) | `src/people/decider.gd:929` y `:1084`: volver ambos `reserve_n` a `1` (probado también por separado: M5a y M5b) | **Sí** | `test/unit/test_revision_fase4_6.gd::test_la_leña_y_la_despensa_reservan_todo_lo_que_llevan` (M5a: `1 != 2`; M5b: `1 != 4`; *ojo H12-03*) |
| **M6** | **Fase 6** (`L4557`): no se entierra en un cementerio o fosa en demolición (al llegar, sin cavar) | `src/people/people_sim.gd:1383`: quitar `and not Sites.demolishing(s)` en el paso `"enterrar"` | **No (HUECO)** | **Ninguna** (1114/1114 en verde). `test_no_se_entierra_en_lo_que_se_demuele` solo prueba `Sites.open_grave`/`throw_in_pit`, nunca `PeopleSim._run` |
| **M7** | **Fase 7** (`L4569`): `Main.demolish_site` comprueba cargas en mano (`carried_by_affected` → `Demolition.why_not`) antes de `forget_sites` | `src/main/main.gd:1057-1059`: omitir el chequeo previo a `forget_sites` (`var why := ""`) | **No (HUECO)** | **Ninguna** (1114/1114 en verde). Ver H12-02: `test_f7_03` no llama a `Main.demolish_site` |
| **M8** | **Fase 8** (`L4578`): `Main._check_waiting` usa `FamiliesRun.waiting_notice` (excluye casas en demolición/familia) | `src/main/main.gd:1200`: `var text := families_run.waiting_notice()` → `var text := ""` | **No (HUECO)** | **Ninguna** (1114/1114 en verde). Ninguna prueba unitaria ejercita `Main._check_waiting` |
| **M9** | **Fase 9** (`L4585`): `SiteCard._fill_unlocks` cae al medallón si falta una tarjeta de edificio | `src/ui/site_card.gd:1918`: comentar el fallback `if not ResourceLoader.exists(path): path = Toolbar.BUILDING_ICONS % String(tipo)` | **No (HUECO)** | **Ninguna** (1114/1114 en verde). Ninguna prueba ejerce `SiteCard._fill_unlocks` con un tipo sin tarjeta |
| **M10** | **Fase 10** (`L4590`): `FellingView._footprint_sig` ignora `sites.changed` operativos para no reconstruir tocones | `src/world/felling_view.gd:63-68`: volver a `sites.changed.connect(func(_id: int): _dirty = true)` | **No (HUECO)** | **Ninguna** (1114/1114 en verde). `test_f10_04_sites_index_jobs_sig_y_felling_huella` nunca toca `FellingView` |

---

## Parte 4 — Funciones y ramas de `src/` sin prueba (ordenadas por riesgo)

Criterio: funciones de lógica y orquestación (priorizando `people_sim.gd` y los casos del `match` de `_run`, `decider.gd`, `sites.gd`, `stocks.gd` y `main.gd`) que **ninguna prueba unitaria ejercita** (indicando si alguna sonda las toca o si tampoco tienen sonda). Se omiten getters triviales o helpers internos que sí quedan cubiertos indirectamente por las pruebas de su llamador (`Decider.choose`, `PeopleSim.step`, etc.).

| Riesgo | Archivo:línea | Función o rama `match` | Pruebas GUT | Sondas | Riesgo si se rompe |
|---|---|---|---|---|---|
| **Alta** | `src/main/main.gd:1053` | `demolish_site(id)` | 0 *(hueco M7)* | `sonda_demoler`, `sonda_encierro` | Despide/desaloja al frenarse la demolición, pierde materiales en pilas cerradas, deja obstáculos en la malla o duplica `used` en `Ledger`. |
| **Alta** | `src/main/main.gd:788` | `_rebalance_markets()` y `_count_idle_stalls()` (`L822`) | 0 | 0 directas | Cambia rubros con mercader en camino, cierra pilas con ropa adentro o deja puestos congelados sin cambiar nunca de rubro. |
| **Alta** | `src/main/main.gd:892` | `_check_enclosure()` y `_has_exit()` (`L912`) | 0 | `sonda_encierro` | Encierros sin aviso (como el hueco de la choza en el portón descubierto el 8-dic) o falsos avisos continuos de cerco. |
| **Alta** | `src/main/main.gd:1043` | `_on_site_cancelled(back, at)` | 0 | Indirecta en `sonda_obra_bosque` | Al cancelar una obra con materiales de un taller demolido, se pierden materiales si no van a `stocks.deposit_or_loose`. |
| **Alta** | `src/people/people_sim.gd:1455` | `match st.k` → `"piedra_camino"` (en `_run`) | 0 | `sonda_caminos_mejora` | Único de los 50 pasos de `_run` sin prueba unitaria sobre `PeopleSim`: puede perder piedra al sobrar de la carretilla (`p.carry_n - took`), no soltar carga o fallar en bucle si el tramo se parte. |
| **Alta** | `src/people/people_sim.gd:1383` | `match st.k` → `"enterrar"` con `Sites.demolishing(s)` | 0 *(hueco M6)* | 0 | El enterrador cava todo el tiempo en una fosa en demolición antes de fallar, trabando entierros y lutos. |
| **Alta** | `src/people/people_sim.gd:2971` | `restore_burials()` | 0 | `sonda_entierro` | Al cargar una partida con alguien llevando un cuerpo al hombro, el muerto puede quedar sin enterrar para siempre o ser enterrado dos veces. |
| **Alta** | `src/people/people_sim.gd:3728,3737,3744` | `_sync_barrows()`, `_sync_oxen()`, `oxen_synced()` | 0 | Indirecta al cargar | Al cargar una partida con bueyes enganchados o carretillas en mano, las reservas se desincronizan y el boyero o el depósito quedan trabados. |
| **Alta** | `src/people/stocks.gd:219,230` | `keep_loose()` y `take_loose_into()` *(flujo completo al reabrir pila)* | 0 directas *(solo vía `deposit_or_loose`)* | 0 | Bienes sueltos tras demolición o cambio de rubro de paños pueden quedar atrapados para siempre sin entrar al reabrir una pila. |
| **Alta** | `src/people/stocks.gd:433` | `spoil_elsewhere(kind, n)` | 0 | Indirecta (`sonda_pudre`) | Descuadra el balance de conservación de comida y omite avisos cuando se pudre comida en despensas o puestos. |
| **Media** | `src/main/main.gd:942` | `_on_site_changed(id)` (pasto, cercas, `_nav_dirty_areas`, `_job_sigs`) | 0 | Indirecta en sondas | Regresiones de rendimiento (re-escaneo de puestos cada cuadro) o cercas que no se recortan en la malla de navegación. |
| **Media** | `src/main/main.gd:1112,1121` | `_demolish_stuck()`, `_finish_torn_down()` | 0 | Indirecta (`sonda_demoler`) | Avisos repetidos cada cuadro cuando una demolición queda trabada o demoliciones que no cierran al llegar a 0 trabajo. |
| **Media** | `src/main/main.gd:993,1154,1177,1198,1204` | `_deliver_gear()`, `_check_oxen()`, `_check_stores()`, `_check_waiting()` *(hueco M8)*, `_check_zones()` | 0 | Solo `_check_oxen` y `_check_waiting` en 1 sonda c/u | El jugador nunca recibe avisos de bueyes sin guía, almacenes sin gente, gente al raso o zonas agotadas, o recibe falsos avisos. |
| **Media** | `src/people/people_sim.gd:2525,2544` | `_check_houses(quiet)`, `_check_roads(free, quiet)` | 0 | 0 | Deja de avisar cuándo una casa puede crecer (o avisa sin permiso del ayuntamiento) y cuándo un camino lleva 24 h parado sin piedra o sin talar. |
| **Media** | `src/people/people_sim.gd:2672,2682` | `boar_gore()`, `_boar_flee()` | 0 directas *(solo 1 indirecta)* | `sonda_jabali` | Un jabalí puede cornear sin interrumpir o interrumpir a quien lleva un herido/presa al hombro. |
| **Media** | `src/work/sites.gd:497` | `firewood_advice_now(harvest, day, now)` | 0 | Indirecta | El consejo de leña de otoño puede sugerir acciones erróneas cuando hay más de una leñera. |
| **Media** | `src/work/sites.gd:1063` | `tend(hours, season)` | 0 directas | `sonda_corrales` | Muerte de animales de corral por falta de alimento puede dejar de emitir `changed` o no reportar bajas al aviso. |
| **Media** | `src/people/stocks.gd:421,469` | `rot_rate_all(air_c, wet)`, `days_left(people, stored)` | 0 | Indirecta (`TopBar`) | La barra superior y el aviso diario de comida pueden mostrar días erróneos o división/valores raros con `stored > 0`. |
| **Media** | `src/people/decider.gd:1267,1347,1581,1587` | `farm_wait()`, `zone_why()`, `near_pile()`, `far_input_why()` | 0 directas | Indirectas en sondas | Textos de espera erróneos o talleres que cruzan la isla por un insumo si se rompe `near_pile`. |
| **Media** | `src/ui/site_card.gd:1910` | `_fill_unlocks(lvl)` *(hueco M9)* | 0 | `sonda_torre` (parcial) | Íconos vacíos (`null`) en la ficha del ayuntamiento cuando falta la tarjeta de un edificio desbloqueado. |
| **Media** | `src/world/felling_view.gd:49-68` | `_footprint_sig(s)` *(hueco M10)* | 0 | 0 | Reconstruye mallas de tocones y piedritas en cada tick operativo de obra o fuego. |
| **Baja** | `src/work/sites.gd:1280,1285,1638,1644,2159,2188` | `trace_left`, `trace_length`, `town_hall`, `towers_count`, `builders_of`, `incoming` | 0 directas | Indirectas | Contadores de ficha o avisos al terminar un trazo de empalizada pueden quedar desactualizados. |
| **Baja** | `src/people/stocks.gd:376` | `initial_total()` | 0 | 0 | **Código muerto:** 0 referencias en todo `src/`, `test/` y `tools/sondas/`. |
| **Baja** | `src/ui/harvest_tool.gd`, `pause_menu.gd`, `saves_panel.gd`, `title_screen.gd`, `ledger_window.gd` | Flujos de menú/guardado manual/herramienta de cosecha (31 archivos de `src/` sin ninguna referencia en `test/unit/`) | 0 | Parcial (`sonda_inicio`, `sonda_cuentas`, `sonda_interfaz`) | Regresiones de UI al guardar desde pausa, abrir historial del libro o marcar cosecha con el ratón. |

> **Nota sobre los 50 casos `match` de `PeopleSim._run`:** 49 de los 50 tipos de paso de `Plan` tienen al menos 1 prueba unitaria que instancia `PeopleSim` con ese edificio/paso; el único sin cobertura unitaria sobre `PeopleSim` es **`"piedra_camino"`** (`src/people/people_sim.gd:1455-1470`). Otros 6 (`"curtir"`, `"guardar_sal"`, `"huerta"`, `"llenar_tinas"`, `"plantar"`, `"salar"`) dependen de **un solo** archivo de prueba unitaria cada uno.

---

## Lo que revisaste y estaba bien

- **`tools/pruebas.sh`:** el corredor de pruebas unitarias es sólido. Comprueba `[ "$bad" -eq 0 ]`, `[ "$scripts" -eq "$total" ]`, `[ "$ok" -eq "$tests" ]` (lo que atrapa pruebas *Risky* sin aserciones o `pending()`), busca `SCRIPT ERROR|Parse Error`, aísla partidas por proceso (`SALMAR_SONDAS=gut_k`) y corta procesos colgados con `alarm 1500`.
- **Ninguna `func test_*` sin aserciones en los 101 archivos de `test/unit/`:** el escaneo automático confirmó 0 funciones `test_*` vacías o sin `assert_*`/`pass_test`.
- **Pruebas unitarias de las fases 1 a 5 y `test_revision_gemini_arreglos.gd`:** atraparon con precisión las mutaciones **M1, M2, M3, M4 y M5** en 2–3 s verificando resultados concretos de la simulación (necesidades lejos de la cámara, estado del cazador, `_far_step`, `restore_hauls` y `reserve_n`). Las 13 pruebas de `test_revision_gemini_arreglos.gd` prueban comportamiento real y no forma.
- **`tools/sondas/reloj_sonda.gd`:** la conversión entre milisegundos reales y cuadros a paso fijo (`Engine.get_process_frames() * 1000 / FPS`) es limpia, determinista y coherente con `--fixed-fps 30` y `paso=fijo`.
- **Patrón `_check(..., true)` en el resto de las sondas:** revisados uno por uno `sonda_carretilla.gd:202`, `sonda_curandera.gd:153,177`, `sonda_enfermedad.gd:123,194`, `sonda_entierro.gd:135`, `sonda_jabali.gd:134,159`, `sonda_luto.gd:138` y `sonda_mercado.gd:249`: todos están correctamente resguardados dentro de una rama `if condicion:` emparejada con un timeout que llama `_check(..., false)` y `quit(...)` (no pasan por sí solos).
- **Guardias previas a `.all()` y `null` verificadas en sondas:** `sonda_bueyes.gd:428-429` (`texts.size() == 2` justo encima), `sonda_lobos.gd:90,97` (`_wolves().size() == 3` antes) y `sonda_campana.gd:123,151` (`ringer != null` exigido en fase 3 antes de pasar a fase 6) sí están protegidas y no se reportaron como falsos positivos.
