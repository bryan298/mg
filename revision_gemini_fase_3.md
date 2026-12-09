# Auditoría de código — FASE 3: Llegar y no llegar

**Estado auditado:** rama `reinicio`, código actual en el árbol de trabajo (con los 10 arreglos de `revision_gemini.md` aplicados; no se repite ninguno).  
**Archivos revisados:** `src/nav/nav_builder.gd`, `src/nav/path_queue.gd`, `src/nav/path_walk.gd`, `src/nav/safe_route.gd`, `src/people/people_sim.gd` (`_ask_path`, `_request`, `_road_route`, `_deliver`, `_on_path`, `_unreachable_work`, `_fail`, `_hits_wall`, `_run`), `src/people/plan.gd`, `src/work/sites.gd` (`mark_unreachable`, `blocked`, `fence_obstacles`), `src/world/harvest.gd`, `src/work/fields.gd`, `src/work/roads.gd`, `src/people/burials.gd`, `src/work/oxen.gd`, `src/work/walls.gd`, `src/work/cemetery.gd`, `src/main/main.gd`.  
**Modo:** solo lectura (ningún archivo del proyecto fue editado).

---

## Hallazgos de la Fase 3

### 1. Obras de oficio ausentes en `_unreachable_work` (curtiduría, almacén, granero, cabaña del cazador, huerta, carretilla, buey): avisos muertos en `Decider` y trabajo a distancia desde la otra orilla

- **Archivo y líneas:** `src/people/people_sim.gd:3200-3219`, `src/people/people_sim.gd:3224-3296`, `src/people/decider.gd:276, 282, 323`, `src/people/people_sim.gd:927-939, 987-1027, 1120-1137, 1180-1230, 1282-1316`.
- **Código citado:**

`src/people/people_sim.gd:3200-3219`
```gdscript
	var tg := Plan.target(st)
	var end: Vector3 = path[path.size() - 1] if path.size() > 0 else p.position
	var reached := Vector2(end.x, end.z).distance_to(tg) <= ARRIVE_SLACK
	if not reached and _unreachable_work(p):   # una obra o algo marcado al que no se llega: de lado un rato
		_fail(p)
		return
	if not reached and _fails.get(p.id, 0) < PeopleBalance.TARGET_TRIES:
		_fails[p.id] = _fails.get(p.id, 0) + 1
		stats.retargets = stats.get("retargets", 0) + 1
		_drop(p)
		p.plan = []
		p.step = 0
		p.step_t = 0.0
		return
	_fails.erase(p.id)
```

`src/people/people_sim.gd:3257`
```gdscript
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "corral", "vigilar":
```

`src/people/decider.gd:276, 282, 323`
```gdscript
			if idle_why == "" and ctx_sites and ctx_sites.blocked(int(job_site.id), now): idle_why = "no llegan a la curtiduría"
...
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # almacén / granero
...
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)   # cabaña del cazador
```

- **Qué falla (escenario concreto):**
  El jugador encierra con una empalizada sin portón (o queda aislada del otro lado de un brazo de agua) una **curtiduría**, un **almacén**, un **granero**, una **cabaña del cazador**, una **choza de curandera** o un **corral de bueyes** ya terminados.
  1. Ninguno de los pasos `"llenar_tinas"`, `"curtir"`, `"dejar"`, `"cargar_presa"`, `"carnear"`, `"huerta"`, `"carretilla"` ni `"buey"` figura en `_unreachable_work`.
  2. Por eso `sites.mark_unreachable(id, until)` **nunca se llama** para ninguno de esos edificios terminados: los mensajes `"no llegan a la curtiduría"`, `"no llegan al almacén / al granero"` y `"no llegan a la cabaña"` en `Decider` son **código muerto** para edificios terminados.
  3. Al cuarto intento (`_fails == TARGET_TRIES = 3`), `_on_path` acepta el camino truncado hasta la orilla/muro (a 20–40 m del destino) y avanza al paso siguiente, que **tampoco valida distancia**:
     - el curtidor vuelca agua en las tinas y curte pieles a 40 m de distancia;
     - el cazador levanta la presa (`cargar_presa`) y la teletransporta a la mesa (`c.pos = Sites.table_of(s)`, línea 1208) y la carnea desde la otra orilla;
     - el almacenero/despensero/peón toma y devuelve carretillas (`carretilla`), engancha bueyes (`buey`) y deposita carga en las pilas (`dejar`) desde la otra orilla;
     - la curandera junta hierbas de su huerta (`huerta`) desde 40 m.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (múltiples edificios enteros operan por teletransporte a través de agua y empalizadas; avisos de `Decider` muertos).
- **Clase:** No se llega (omisión en `_unreachable_work` + pasos sin validación de distancia).
- **Cómo se comprobaría:** Prueba GUT: `sync_paths = true`, `query` devuelve `[from, from]` (camino que no llega) para una curtiduría, un granero o una cabaña del cazador a 30 m. Correr 5 ciclos de `step(1.0)` y comprobar que `sites.blocked(id, now)` sigue siendo `false` y el aldeano ejecuta `"curtir"` / `"dejar"` / `"carnear"` a 30 m de la obra.

---

### 2. Pilas, pozos y casas inalcanzables: tras 3 intentos se comen, toman, beben, llenan, guardan y se "entran" (`hidden() == true`) a 40 m en medio del campo

- **Archivo y líneas:** `src/people/people_sim.gd:441-506`, `src/people/people_sim.gd:825-901`, `src/people/people_sim.gd:1066-1090`, `src/people/people_sim.gd:1353-1369`, `src/people/people_sim.gd:3200-3219`, `src/people/people_sim.gd:3287-3293`.
- **Código citado:**

`src/people/people_sim.gd:3287-3293`
```gdscript
			"guardar", "despensa":   # el puesto de mercado al que no se llega: el mercader con el canasto (iba y volvía para siempre) o quien va a comer ahí (lo vaciaba desde la otra orilla); el pulido del mercado. La casa, no
				var id := SaveGame.whole(st, "casa", -1)
				if sites == null or not Market.is_stall(sites.get_site(id)): return false
				if sites.mark_unreachable(id, until):
					stats.unreachable_work = stats.get("unreachable_work", 0) + 1
					Events.say("No llegan al puesto de mercado: está encerrado o del otro lado del agua.", "warning")
				return true
```

`src/people/people_sim.gd:441-463` (`"tomar"`, sin chequeo de distancia a la pila) y `1363-1369` (`"dormir"`, sin chequeo de distancia a la puerta)
```gdscript
		"tomar":   # agarra la ración (la suya si la reservó; si no, una libre)
			var need: float = SaveGame.num(st, "s") - p.step_t
			if t < need:
				p.step_t += t
				return 0.0
			var pile := SaveGame.whole(st, "pila", -1)
			...
			var got := stocks.take_n(pile, p.id, want) if kind != "" else 0
```
```gdscript
		"dormir":   # en su cama, o en el suelo donde está, hasta que esté descansado (o la sed o el hambre lo despierten)
			if p.step_t == 0.0: _lie_around_camp(p, st)
			p.step_t += t
```

- **Qué falla (escenario concreto):**
  El jugador cierra una empalizada sin portón dejando una casa, un pozo o una pila de comida/leña/troncos del otro lado (o en una isla/península cortada).
  1. `"tomar"`, `"beber"`, `"llenar"`, `"guardar"` (en casa), `"despensa"` (en casa), `"dormir"`, `"abrigarse"`, `"reposar"`, `"paciente"` y `"acostar"` **no quedan bloqueados** en `_unreachable_work` y **ninguno comprueba la distancia al destino al ejecutarse**.
  2. Tras 3 reintentos (`TARGET_TRIES = 3`), el aldeano camina hasta el muro o la orilla, queda parado a 20–40 m y:
     - toma comida, leña, troncos, arcos o abrigos de la pila del otro lado del muro (`"tomar"`);
     - bebe o llena el balde del pozo del otro lado (`"beber"`, `"llenar"`);
     - saca o guarda comida/leña/agua en la despensa de una casa inalcanzable (`"despensa"`, `"guardar"`);
     - entra en `"dormir"`, `"abrigarse"`, `"reposar"` o `"paciente"` **en medio del campo a 40 m de su casa**, volviéndose invisible (`Person.hidden() == true`), inalcanzable para lobos/jabalíes (`out_of_reach() == true`) y calentándose como si estuviera junto al fuego de su casa (`shelter_of` solo revisa `p.hidden()`, aunque `_eat_drink_inside` y `_by_own_fire` sí revisan `INSIDE_M = 4.0`).
  3. Además, en `"acostar"` (rescate hacia una casa o cama de curandera inalcanzable), durante los 3 reintentos previos (`_fails = 1, 2, 3`), `_on_path:3209` llama a `_drop(p)`, que **tira al herido al suelo** tres veces seguidas (obligando al rescatador a volver a elegir `"rescatar"` y cargarlo de nuevo) antes de que al cuarto intento lo acueste en `"paciente"` a 40 m en medio del campo.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (desaparece gente en campo abierto como si estuviera bajo techo; se roban/entregan recursos y se bebe a través de muros o lagos; el rescate tira 3 veces al herido).
- **Clase:** No se llega (pasos sin validación de distancia ni bloqueo).
- **Cómo se comprobaría:** Prueba GUT: `sync_paths = true`, `query` que no llega (se detiene a 25 m de la casa/pila); aldeano con plan `[Plan.go_to(door, "..."), Plan.sleep("duerme en su choza")]` (o `Plan.take`). Al cuarto intento `p.hidden()` pasa a `true` a 25 m de `door` (o `p.carry` recibe la ración a 25 m de la pila).

---

### 3. Bucle infinito sin bloqueo en `"rescatar"`, `"curar"` y `"tocar_campana"` cuando el destino es inalcanzable

- **Archivo y líneas:** `src/people/people_sim.gd:1048-1063` (`"tocar_campana"`), `src/people/people_sim.gd:1091-1100` (`"curar"`), `src/people/people_sim.gd:1138-1153` (`"rescatar"`), `src/people/people_sim.gd:2183-2195` (`_bell_tick`), `src/people/people_sim.gd:3203-3214` (`_on_path`), `src/people/people_sim.gd:3224-3296` (`_unreachable_work`).
- **Código citado:**

`src/people/people_sim.gd:1143-1146` (`"rescatar"`)
```gdscript
			var who := people.get_person(SaveGame.whole(st, "herido", -1))
			if who == null or who.fallen < 0.0 or who.carried_by >= 0 or p.carry != "" or Vector2(who.position.x - p.position.x, who.position.z - p.position.z).length() > 3.0:   # desde lejos no (el camino no llegó: el revisor)
				_fail(p)
				return t - need
```

`src/people/people_sim.gd:1098-1100` (`"curar"`)
```gdscript
			if p.step_t == 0.0 and Vector2(who.position.x - p.position.x, who.position.z - p.position.z).length() > 4.5:
				_fail(p)   # su camino no llegó: desde lejos no se cura (el revisor)
				return t
```

`src/people/people_sim.gd:1051-1054` (`"tocar_campana"`)
```gdscript
			if s.is_empty() or not sites.ringing(bell) or (p.step_t == 0.0 and Vector2(p.position.x - Sites.ring_spot(s).x, p.position.z - Sites.ring_spot(s).z).length() > 2.5):
				if not s.is_empty(): s["tocando"] = false
				_next(p)   # ya pasó, o no llegó a la soga
				return t
```

- **Qué falla (escenario concreto):**
  Estos tres pasos SÍ tienen chequeo de distancia al ejecutarse, pero **ninguno está en `_unreachable_work`** ni marca como bloqueado el destino:
  1. **Caído inalcanzable (`"rescatar"`):** un aldeano cae detrás de una empalizada cerrada sin portón. El rescatador más cercano elige `"rescatar"` (`RESCUE_SCORE = 0.97`). En los intentos 1–3 `_on_path` borra su plan (`retargets`); en el intento 4 camina hasta el muro (> 3 m del caído), hace la animación de levantar 3 s, falla en la línea 1144 (`_fail(p)`), y en el cuadro siguiente `Decider` vuelve a elegir `"rescatar"` sobre el mismo caído en bucle infinito hasta que el caído se desangra (dejando al rescatador paralizado horas).
  2. **Paciente o choza de curandera inalcanzable (`"curar"`):** si la curandera no llega al paciente (`> 4.5 m`), tras 3 reintentos llega al muro/orilla, `"curar"` hace `_fail(p)` en 0 s (línea 1099), y `Decider` vuelve a elegir `"curar"` sobre el mismo paciente (`_patients_of` sigue devolviéndolo) en bucle infinito mientras el paciente espera (`WAIT_S = 90 s` o `REST_S = 160 s`).
  3. **Campana inalcanzable (`"tocar_campana"`):** si la campana quedó encerrada sin portón, `_bell_tick` (cada 0,25 s) manda al adulto más cercano a la soga. Cuando `_on_path` descarta el plan (intento 1), `_bell_tick` ve que ya no tiene `"tocar_campana"` y se lo vuelve a asignar; si llega al cuarto intento, `"tocar_campana"` sale en línea 1053 sin marcar `s["tocada"] = true` ni bloquear la campana, y 0,25 s después `_bell_tick` lo vuelve a mandar en bucle durante las `4` horas de `BELL_MAX_H`.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (bucles infinitos de decisión/camino que paralizan al rescatador, la curandera o el tocador de campana).
- **Clase:** Bucle de decisión + No se llega (validación de distancia sin marcar inalcanzable).
- **Cómo se comprobaría:** Prueba GUT: `sync_paths = true`, `query` que termina a 10 m del destino: (a) caído a 15 m y rescatador -> correr 20 s y ver `stats.decisions` y `stats.retargets` crecer sin freno sin que el rescatador salga nunca del bucle; (b) paciente sentado en mesa inalcanzable y curandera -> igual bucle infinito.

---

### 4. Obstáculos grandes (empalizada de 12 m, cementerio ancho) cerca del borde de una tesela de 128 m no se recortan en la tesela vecina

- **Archivo y líneas:** `src/nav/nav_builder.gd:31, 82-85, 374-379, 396-399`, `src/work/walls.gd:18, 24`, `src/work/cemetery.gd:18, 24-25`.
- **Código citado:**

`src/nav/nav_builder.gd:82-85` (y idéntico en `_rebake:396-399`)
```gdscript
			for ob in obstacles:
				var c: Vector3 = ob[0]
				if rect.grow(BORDER + 4.0).has_point(Vector2(c.x, c.z)):
					src.add_projected_obstruction(shape_of(ob), c.y - 1.0, 6.0, true)
```

`src/nav/nav_builder.gd:374-379`
```gdscript
func _mark_dirty(pos: Vector3) -> void:
	# La tesela del lugar y, si queda cerca del borde, la vecina (las teselas se hornean con borde)
	for dx in [-BORDER - 4.0, 0.0, BORDER + 4.0]:
		for dz in [-BORDER - 4.0, 0.0, BORDER + 4.0]:
			var k := Vector2i(int((pos.x + dx) / TILE), int((pos.z + dz) / TILE))
			if _regions.has(k): _dirty[k] = REBAKE_DELAY
```

- **Qué falla (escenario concreto):**
  `NavBuilder.BORDER` vale `3.0 m`, por lo que `BORDER + 4.0` es un margen fijo de **`7.0 m`** desde el borde de la tesela (`x = 128, 256, 384…`). Pero el juego crea obstáculos más largos que `4.0 m` de semilargo:
  - un tramo de empalizada de `MAX_SITE_M = 12.0 m` con `NAV_END = 0.85 m` tiene semilargo **`6.85 m`** (entra hasta `9.85 m` en el área de horneado `rect.grow(BORDER)` de la tesela vecina);
  - un muro de cementerio de `11` columnas (`ancho = 15.24 m`, `Cemetery.size_of(11, 5)`) tiene semilargo **`~8.12 m`** (`7.62 + FENCE_T * 0.5`).
  Si el jugador construye ese cementerio o esa empalizada con su centro a `7.5 m` de la costura `x = 128` (por ejemplo en `x = 120.5`), el obstáculo penetra en la zona de borde `[125, 128]` —y en el cementerio cruza físicamente hasta `x = 128.6` **dentro de la tesela vecina**—, pero `rect.grow(7.0)` de la tesela `[1, tz]` empieza en `121.0` y no contiene `120.5`. Ni `_mark_dirty` marca la tesela vecina ni `_rebake`/`build` incluyen el obstáculo en ella, dejando un hueco sin recortar en el navmesh sobre el muro o la tapia del cementerio.
- **Estado:** **seguro**.
- **Gravedad:** **media** (agujeros en el navmesh de empalizadas largas o cementerios grandes cerca de las costuras de 128 m).
- **Clase:** No se llega / error geométrico de frontera de tesela (`BORDER + 4.0` fijo en vez de `BORDER + ob[1]`).
- **Cómo se comprobaría:** Prueba GUT sobre `NavBuilder`: agregar un obstáculo caja de cementerio (`hx = 8.1`, `r = 8.2`) centrado en `(120.5, 0, 64)` y comprobar que `_dirty` solo marca `(0, 0)` y no `(1, 0)`, y que al hornear `(1, 0)` el obstáculo no entra en `rect.grow(BORDER + 4.0)`.

---

### 5. Ventana entre muro terminado y rehorneado (`REBAKE_DELAY = 1.5 s` vs `WALL_HITS_MAX = 3`) y caminos activos que atraviesan edificios recién terminados

- **Archivo y líneas:** `src/main/main.gd:916-919`, `src/nav/nav_builder.gd:58, 363-388`, `src/people/people_sim.gd:84, 311-335`, `src/people/people_sim.gd:3131, 3140-3186`.
- **Código citado:**

`src/main/main.gd:916-919`
```gdscript
	if nav and nav.tiles > 0:
		for ob in Sites.fence_obstacles(s): nav.add_obstacle_entry(ob)
	if Walls.is_wall(String(s.tipo)):   # la empalizada y el portón (7-dic): los animales ya no pasan; un aviso por trazo
		_walls_changed()
```

`src/people/people_sim.gd:84, 320-334`
```gdscript
const WALL_HITS_MAX: int = 3       ## a la tercera, deja ese destino y decide otra cosa
...
	var key := _key(p)   # el mismo paso choca una y otra vez (la malla le da el mismo camino): deja ese destino (el revisor: quedaba trabado para siempre)
	var n := int(_wall_hits.get(p.id, [key, 0])[1]) + 1 if String(_wall_hits.get(p.id, ["", 0])[0]) == key else 1
	_wall_hits[p.id] = [key, n]
	if n >= WALL_HITS_MAX:
		_wall_hits.erase(p.id)
		stats["muro_deja"] = int(stats.get("muro_deja", 0)) + 1
		_fail(p)
		return true
```

- **Qué falla (escenario concreto):**
  1. **Empalizada recién terminada:** `_walls_changed()` actualiza `people_sim.wall_lines` **en el instante mismo** en que termina la obra, pero `NavBuilder` recién rehornea la tesela `REBAKE_DELAY = 1.5 s` después (más el tiempo del hilo de horneado). Cualquier aldeano que cruce esa línea en esos 1,5 s choca en `_hits_wall`, borra su camino y pide otro; como el navmesh sigue viejo, recibe exactamente el mismo camino, vuelve a chocar 2 veces más en apenas 3 cuadros (~0,05 s) y dispara `_fail(p)` (suelta carga y aborta el plan) aunque haya un portón abierto al lado.
  2. **Obra nueva (casa, taller, almacén, cementerio) terminada sobre un camino ya en marcha:** al terminar una obra que no es empalizada, `nav.add_obstacle_entry(ob)` programa el rehorneado pero **nada invalida los `PathWalk` ya activos** en `PeopleSim._walks` (ni en `OxenRun` / `WildlifeRun`), y `_hits_wall` solo vigila `wall_lines`. Todo aldeano que ya había pedido su camino antes de terminarse la obra (o durante `REBAKE_DELAY`) camina atravesando las paredes sólidas del edificio recién construido.
  3. **Viaje en 2 etapas por caminos (`_routes`):** `_deliver:3166-3186` une `rt.primero + ruta.puntos + path` sin volver a comprobar `Walls.path_crosses(ruta.puntos, wall_lines)` por si se terminó una empalizada mientras esperaba en la fila.
- **Estado:** **seguro**.
- **Gravedad:** **media** (abortos espurios de planes durante 1,5 s tras terminar un muro; aldeanos atravesando edificios recién terminados).
- **Clase:** Ventana entre cambio de mundo y rehorneado de malla.
- **Cómo se comprobaría:** Prueba GUT: `PeopleSim` con `query` devolviendo una recta a través de `x = 10` (malla todavía sin rehornear) y `set_wall_lines` con un muro en `x = 10`; avanzar 5 pasos de `0.05 s` -> en 3 pasos el aldeano quema `WALL_HITS_MAX` y llama a `_fail(p)`.

---

### 6. Al abrir un portón o demoler un obstáculo, lo marcado como "de lado" sigue bloqueado hasta 6 horas de juego (y el aviso se repite cada 6 h contra lo que dice el comentario)

- **Archivo y líneas:** `src/work/sites.gd:298, 1479-1489`, `src/world/harvest.gd:178-188`, `src/work/fields.gd:134-144`, `src/work/roads.gd:765-777`, `src/people/burials.gd:54-57, 128-130`, `src/people/people_sim.gd:3221-3225`, `src/main/main.gd:840-843, 1044-1046`.
- **Código citado:**

`src/work/sites.gd:298, 1479-1489`
```gdscript
const UNREACHABLE_HOURS: float = 6.0   ## una obra a la que no se llega se deja de lado este rato
...
func mark_unreachable(id: int, until: float) -> bool:
	var first: bool = not _blocked.has(id)
	_blocked[id] = until
	return first

func blocked(id: int, now: float) -> bool:
	if not _blocked.has(id): return false
	if now >= float(_blocked[id]):
		_blocked.erase(id)
		return false
	return true
```

- **Qué falla (escenario concreto):**
  1. **El jugador corrige el encierro y nada desbloquea:** si una obra, un taller, un campo, un árbol marcado, un camino o un cuerpo quedaron bloqueados por una empalizada sin portón y el jugador construye el portón (o demuele el obstáculo), ni `_walls_changed()` ni la demolición limpian `_blocked` en `Sites`, `Harvest`, `Fields`, `Roads` ni `Burials`. Todo lo que estaba adentro queda parado hasta `6` horas de juego (~2 min reales a ×1) pese a que el aviso ya dijo *"Con el portón, ya se puede salir del cerco."* (`main.gd:869`).
  2. **¿Vuelve alguna vez o puede quedar para siempre?** Todos los `_blocked` (`Sites`, `Harvest`, `Fields`, `Roads`, `Burials`) comparan `now >= float(_blocked[...])` con `now_hours()` monótono creciente y se borran solos a las `6` horas: **ninguno queda bloqueado para siempre** (y al guardar/cargar tampoco se guardan, así que se limpian). Sin embargo, porque `blocked()` borra la entrada al vencer y `mark_unreachable()` revisa `not _blocked.has(id)`, si la obra sigue inaccesible el aviso vuelve a salir cada 6 horas, contradiciendo el comentario de `people_sim.gd:3222` (*"y se avisa una sola vez"*).
- **Estado:** **seguro**.
- **Gravedad:** **baja** (demora de hasta 6 h de juego tras arreglar un encierro; comentario impreciso).
- **Clase:** Estado en caché no invalidado al cambiar obstáculos + Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT: marcar una obra con `sites.mark_unreachable(id, 10.0)`, abrir un portón (`_walls_changed`) en `now = 5.0` -> `sites.blocked(id, 5.0)` sigue devolviendo `true` hasta `now = 10.0`.

---

## Lista completa de los 50 pasos de `Plan.KINDS`: qué pasa si el camino no llega

*(Para cada paso de `src/people/plan.gd:41`. "No llega" = el `PathWalk` del `"ir"` inmediatamente anterior termina a más de `ARRIVE_SLACK = 3.0 m` del objetivo.)*

| Paso (`Plan.KINDS`) | ¿Precede `"ir"` hacia un lugar? | ¿En `_unreachable_work`? | ¿Valida distancia en `_run`? | Qué pasa si el camino no llega |
|---|---|---|---|---|
| `ir` | *(es el paso de caminar)* | delega al siguiente paso | registra `stats.unreachable` | Si el paso siguiente está en `_unreachable_work`: `_fail` y marca 6 h. Si no: reintenta `TARGET_TRIES` (3) veces con `_drop`+`plan=[]`; al 4.º intento camina hasta donde dé y pasa al siguiente paso. |
| `trabajar` | Sí (árbol/roca/bayas/pesca) | **Sí** (`harvest.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `plantar` | Sí (lugar talado) | **Sí** (`harvest.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `apisonar` | Sí (tramo de camino) | **Sí** (`roads.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `piedra_camino` | Sí (tramo de camino) | **Sí** (`roads.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa (la piedra vuelve a la pila en `_drop`). No se hace de lejos. |
| `campo` | Sí (franja de campo) | **Sí** (`fields.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `entregar` | Sí (obra) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa (material vuelve a la pila). *(Ojo: si falló el `"ir"` anterior a la **pila**, ver `tomar`.)* |
| `construir` | Sí (obra/mejora/demolición) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `rastrillar` | Sí (estanques salina) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `salar` | Sí (mesa saladero) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `guardar_sal` | Sí (saladero) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `trillar` | Sí (era de granja) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `taller` | Sí (mesa de taller) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `cargar_horno` | Sí (horno/fogón de taller) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `carbonera` | Sí (montículo carbonera) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `corral` | Sí (gallinero/corral cabras) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No se hace de lejos. |
| `vigilar` | Sí (pie de escalera torre) | **Sí** (`sites.mark_unreachable`, 6 h) | **Sí** (`> 4.0 m`, línea 634) | **Queda de lado 6 h** y avisa. No sube de lejos. |
| `levantar` | Sí (cuerpo de muerto) | **Sí** (`burials.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa. No levanta de lejos. |
| `enterrar` | Sí (cementerio / fosa) | **Sí** (`sites.mark_unreachable`, 6 h) | No | **Queda de lado 6 h** y avisa (suelta el cuerpo donde está el peón). No entierra de lejos. |
| `guardar` (puesto de mercado) | Sí (mostrador del puesto) | **Sí** (solo si `Market.is_stall`, 6 h) | No | **Queda de lado 6 h** y avisa. No guarda de lejos. |
| `guardar` (casa propia o entrega de mercader) | Sí (puerta de casa) | **No** (línea 3289 devuelve `false`) | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos (en los 3 primeros `_drop` devuelve la carga; al 4.º guarda leña/comida/agua en la casa a 40 m). **(Hallazgo 2)** |
| `despensa` (puesto de mercado) | Sí (mostrador/frente puesto) | **Sí** (solo si `Market.is_stall`, 6 h) | No | **Queda de lado 6 h** y avisa. No saca de lejos. |
| `despensa` (casa propia) | Sí (puerta de casa) | **No** (línea 3289 devuelve `false`) | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: saca comida de la despensa de su casa a 40 m. **(Hallazgo 2)** |
| `tomar` | Sí (cualquier pila) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: agarra comida, leña, troncos, insumos, arcos, flechas o ropa desde la otra orilla/muro. **(Hallazgo 2)** |
| `dejar` | Sí (pila de depósito/granero/puesto) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos (`"no llegan al almacén/granero"` es código muerto; además los 3 primeros `_drop` ya habían teletransportado la carga por `put_back`). **(Hallazgo 1)** |
| `beber` | Sí (pozo, lago o casa) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: bebe del pozo/lago/casa a 40 m. **(Hallazgo 2)** |
| `llenar` | Sí (pozo o lago) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: llena el balde a 40 m. **(Hallazgo 2)** |
| `llenar_tinas` | Sí (tinas curtiduría) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos (`"no llegan a la curtiduría"` es código muerto). **(Hallazgo 1)** |
| `curtir` | Sí (caballete curtiduría) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos (`"no llegan a la curtiduría"` es código muerto). **(Hallazgo 1)** |
| `cargar_presa` | Sí (cuerpo de presa) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: levanta la presa a través de agua/muro. **(Hallazgo 1)** |
| `carnear` | Sí (mesa de cabaña) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: teletransporta la presa a la mesa y la carnea (`"no llegan a la cabaña"` es código muerto). **(Hallazgo 1)** |
| `huerta` | Sí (huerta de curandera) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: cosecha hierbas desde 40 m. **(Hallazgo 1)** |
| `carretilla` | Sí (estacionamiento carretilla) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: saca o devuelve la carretilla a 40 m. **(Hallazgo 1)** |
| `buey` | Sí (tranquera del corral) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: pone o saca el yugo a 40 m. **(Hallazgo 1)** |
| `acostar` | Sí (casa o cama de curandera) | **No** | **No** | En intentos 1–3 `_drop` **tira al herido al suelo**; al 4.º **SE HACE DESDE LEJOS**, metiendo al herido en `"paciente"`/`"reposar"` invisible en medio del campo. **(Hallazgo 2)** |
| `dormir` | Sí (casa o manta; no si `suelo`) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: se vuelve invisible (`hidden()`) en campo abierto y cuenta como bajo techo. **(Hallazgo 2)** |
| `abrigarse` | Sí (casa o manta) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: se vuelve invisible (`hidden()`) en campo abierto y `shelter_of` lo calienta como adentro de casa. **(Hallazgo 2)** |
| `reposar` | Sí (casa o manta) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: se vuelve invisible (`hidden()`) en campo abierto. **(Hallazgo 2)** |
| `paciente` | Sí (choza de curandera) | **No** | **No** | **SE HACE DESDE LEJOS** tras 3 reintentos: se vuelve invisible (`hidden()`) en campo abierto y `shelter_of` le da fuego de curandera. **(Hallazgo 2)** |
| `curarse` | Sí (mesa de curandera) | **No** | Indirecto (`_patients_of:1821 > 4.5 m`) | Tras 3 reintentos espera sentado 90 s desde lejos sin que la curandera lo vea ni lo atienda. |
| `curar` | Sí (mesa/puerta curandera) | **No** | **Sí** (`> 4.5 m`, línea 1098) | No cura de lejos, pero **entra en bucle infinito** porque ni la choza ni el paciente se marcan inalcanzables. **(Hallazgo 3)** |
| `rescatar` | Sí (posición del caído) | **No** | **Sí** (`> 3.0 m`, línea 1144) | No levanta de lejos, pero tras 3 reintentos camina al muro/orilla, espera 3 s, falla y **entra en bucle infinito**. **(Hallazgo 3)** |
| `tocar_campana` | Sí (soga de la campana) | **No** | **Sí** (`> 2.5 m`, línea 1051) | No toca de lejos, pero **entra en bucle con `_bell_tick`** cada 0,25 s durante 4 h. **(Hallazgo 3)** |
| `refugiarse` | Sí (puerta de casa o manta) | **No** | **Sí** (`> 4.0 m`, línea 961) | No se esconde de lejos: `_fail(p)`; con campana espera `BELL_OUT_H (1 h)` (`_bell_failed`), con lobos puede reintentar en el siguiente ataque. |
| `esperar` | Sí (campamento/plaza/puesto/tumba) | **No** | No | Tras 3 reintentos espera el tiempo indicado donde llegó (en `tumba`, llora desde lejos). |
| `cazar` | Inserta `Plan.stalk` (`ir` con `presa`) | **No** | **Sí** (`d <= shoot_m`, línea 1991) | No dispara fuera de rango; reintenta acercarse hasta `MAX_APPROACH (10)` tramos y desiste con `_fail(p)`. |
| `comer` | Opcional (`se sienta a comer`) | **No** | No | Ya tiene la comida en la mano: si el asiento no llega, tras 3 reintentos se la come donde quedó (y los 3 primeros `_drop` devuelven la ración a la pila). |
| `partir` | No (parte donde taló) | No aplica | No aplica | No tiene `"ir"` previo. |
| `ponerse` | No (se viste donde agarró) | No aplica | No aplica | No tiene `"ir"` previo. |
| `equipar` | No (se equipa donde agarró) | No aplica | No aplica | No tiene `"ir"` previo. |
| `pelear` | No (pelea en el lugar) | No aplica | **Sí** (`<= Fight.REACH + 0.6`, línea 2666) | No golpea fuera de alcance; termina por timeout de 60 s o al dejar de ser atacado. |
| `caido` | No (tendido donde cayó) | No aplica | No aplica | No camina. |

---

## Lo que se revisó en la Fase 3 y estaba bien

- **`PathWalk` (`src/nav/path_walk.gd`):** el avance por distancia en 64 bits (`_along` desde la esquina del tramo) es independiente del tamaño de cuadro, maneja tramos de largo 0 sin división por cero y aplica `factors` por tramo correctamente.
- **`PathQueue` (`src/nav/path_queue.gd`):** reemplaza pedidos repetidos del mismo `id` conservando su lugar en la fila, atiende al menos uno por cuadro para evitar inanición, y con `SimStep.FIXED` corta por cantidad (`max_count`) sin depender del reloj real.
- **`NavBuilder.drop_overlaps` y `find_path` (`src/nav/nav_builder.gd`):** la limpieza de aristas con más de dos polígonos encimados y el respaldo a malla completa cuando `regions_between` queda a `> 0.5 m` están bien resueltos; además `SimStep.FIXED` apaga las iteraciones asíncronas de regiones y mapa.
- **`SafeRoute` (`src/nav/safe_route.gd`):** las intersecciones segmento-círculo, los rodeos por izquierda/derecha con tope `MAX_ZONES` / `MAX_STRETCH`, y el respaldo si un rodeo de borde mete el camino en otra zona nueva son consistentes y puros.
- **Vencimiento de bloqueos (`_blocked`):** en los cinco sistemas (`Sites`, `Harvest`, `Fields`, `Roads`, `Burials`), toda marca vence a las `Sites.UNREACHABLE_HOURS (6.0 h)` de juego y se elimina sola; nada queda bloqueado para siempre.
- **Rehorneado al talar y replantar:** `harvest.changed` y `harvest.regrown` (`main.gd:658-664`) quitan y reponen bien los troncos en `NavBuilder`.
- **Viajes en dos etapas por caminos (`_deliver` / `_route_off`):** si falla la entrada o la salida de `RoadRoutes`, cae limpiamente a un pedido directo a `rt.hasta` sin dejar `_waiting` ni `_routes` colgados.
