# Revisión de código — FASE 6: Los peligros

- **Proyecto:** Salmar (Godot 4.7.2 / GDScript 2.0), rama `reinicio` (árbol de trabajo actual).
- **Alcance:** Auditoría de solo lectura según `docs/AUDITORIA_GEMINI.md` (sección 0 y FASE 6). No se repiten los 10 hallazgos ya corregidos de `revision_gemini.md` ni los ya informados en Fases 1–5.
- **Archivos revisados:** `src/work/wildlife.gd`, `src/work/wildlife_run.gd`, `src/work/fight.gd`, `src/work/hunting.gd`, `src/work/archery.gd`, `src/work/watchtower.gd`, `src/work/walls.gd`, `src/work/healing.gd`, `src/work/sickness.gd`, `src/work/cemetery.gd`, `src/work/oxen_run.gd`, `src/people/deaths.gd`, `src/people/burials.gd`, `src/people/mourning.gd`, `src/people/decider.gd`, `src/people/people_sim.gd`, `src/ui/wall_tool.gd`, `src/core/clock.gd` y `src/core/sim_step.gd`.

---

## Resumen de hallazgos

| # | Severidad | Certeza | Clase de error | Archivo principal | Título |
|---|---|---|---|---|---|
| 1 | **Alta** | Seguro | Ventana de estado / combate | `src/work/wildlife_run.gd:433-468` | `_pack` recluta lobos heridos (`vida <= WOLF_FLEE`) y `_bite_step` muerde mientras se levanta (`despierta > 0`) |
| 2 | **Media** | Seguro | Cruce de muro (persona) | `src/people/people_sim.gd:1975-1979` | El cazador que retrocede ante un jabalí (`_hunt`) atraviesa empalizadas terminadas y edificios |
| 3 | **Media** | Seguro | Cruce de muro / falso choque | `src/work/oxen_run.gd:129-136` y `src/people/people_sim.gd:304-315` | `OxenRun.walk` atraviesa empalizadas sin portón y `_walk_only` evalúa `_hits_wall` sobre la cuerda sin partir `delta` |
| 4 | **Media** | Seguro | Ventana de demolición | `src/people/people_sim.gd:1278-1297` y `src/work/sites.gd:1297-1323` | `open_grave`, `throw_in_pit` y `"enterrar"` no comprueban `Sites.demolishing(s)`: entierran en una obra en demolición y la traban |
| 5 | **Media** | Seguro | Bloqueo / bucle de rescate | `src/people/people_sim.gd:2592-2621, 3273-3345` y `src/work/wildlife_run.gd:51, 519-528` | Rescate sin `_blocked`, brecha 140–180 m, `boar_guarding` activo de noche y ventana 19:00–20:00 de lobos |
| 6 | **Media** | Seguro | Entierro permanentemente bloqueado | `src/people/decider.gd:552`, `src/people/burials.gd:131`, `src/work/hunting.gd:14` | Un muerto dentro de un revolcadero de jabalíes (o guarida) queda sin enterrar para siempre |
| 7 | **Media** | Seguro | Teletransporte / paso faltante | `src/people/people_sim.gd:1981-2017` | Al matar un jabalí en `_hunt` falta `Plan.go_to(c.pos)` y se carga el cadáver desde hasta 22 m |
| 8 | **Baja** | Seguro | Ventana `tick` / `THINK_S` | `src/work/wildlife_run.gd:103-110, 456-468, 661-669, 722-733` | `folks` no filtra muertos del mismo cuadro en `_think_boar`/`_think` y `_bite_step`/`_tusk_step` ignoran la correa entre pensamientos |

---

## Hallazgos detallados

### Hallazgo 1 — `WildlifeRun._pack` recluta lobos heridos que descansan (`vida <= WOLF_FLEE`) y `_bite_step` muerde mientras el lobo sigue levantándose (`despierta > 0`)

- **Archivo y líneas:** `src/work/wildlife_run.gd:370-375, 388-392, 433-450, 456-468`
- **Código citado:**
```gdscript
# src/work/wildlife_run.gd:370-375 (_think_wolf)
	if float(a.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE and est in ["acecha", "ataca", "ronda"]:
		_walk_to(a, b, _lair_spot(den, b.rng), "huye")   # herido: a la guarida (y ahí se echa a reponerse: el revisor, se levantaba cada 0,4 s)
		return
	if float(a.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE and est in ["echado", "quieto"]:
		if float(b.t) >= float(b.wait) and est == "quieto": _enter(b, "echado")
		return   # herido, descansa junto a la guarida: ni ronda ni ataca hasta reponerse
```
```gdscript
# src/work/wildlife_run.gd:433-449 (_pack)
func _pack(a: Dictionary, p: Person, est: String) -> void:
	var first := true
	for id in wildlife.animals:
		var o: Dictionary = wildlife.animals[id]
		if int(o.lugar) != int(a.lugar) or String(o.especie) != "lobo": continue
		var ob := _body(id)
		if String(ob.estado) == "huye" or String(ob.estado) == est: continue
		if id != a.id and _flat(o.pos, a.pos) > PACK_M: continue
		if String(ob.estado) == "acecha" and est == "acecha": continue
		if String(ob.estado) == "echado": ob.despierta = WAKE_S   # primero se levanta
		_enter(ob, est)
		ob.mira = p.id
		ob.aleja = false
		ob.bite_t = ob.rng.randf_range(0.0, Fight.BITE_S)   # no muerden todos a la vez
```
```gdscript
# src/work/wildlife_run.gd:456-468 (_bite_step)
	if String(b.estado) != "ataca": return
	var p: Person = people_sim.people.get_person(int(b.mira))
	if p == null or p.fallen >= 0.0 or p.out_of_reach(): return
	var running: bool = p.current_step().get("huye", false) == true
	if _flat(p.position, a.pos) > (Fight.LUNGE if running else Fight.REACH): return
	if not barriers.is_empty() and Walls.blocks_step(a.pos, p.position, barriers): return
	b.bite_t = float(b.get("bite_t", 0.0)) - dt
	if float(b.bite_t) > 0.0: return
	b.bite_t = float(b.bite_t) + Fight.BITE_S
	var dmg := Fight.bite(b.rng, running)
	stats.mordidas += 1
	bit.emit(int(a.id), p.id, dmg)
	if people_sim: people_sim.wolf_bite(p, int(a.id), dmg)
```
- **Qué falla y escenario concreto:**
  Dos fallas en la ventana entre el cambio de estado (`_pack`) y los sub-pasos (`_bite_step` cada cuadro vs `_think_wolf` cada `THINK_S = 0.4 s`):
  1. **Lobo herido reclutado por `_pack`:** A diferencia de `_grunt` en jabalíes (`wildlife_run.gd:698`, que filtra `vida < BOAR_HP * 0.6`), `_pack` **no comprueba `float(o.get("vida", Fight.WOLF_HP)) <= Fight.WOLF_FLEE`**. Si el Lobo 1 está herido (`vida = 15 <= 18`) echado reponiéndose en su guarida y el Lobo 2 pasa a `"ataca"` (o recibe daño en `damage:498`), `_pack` pasa al Lobo 1 a `"ataca"` (con `ob.mira = p.id`). Durante hasta `0.4 s` (antes del siguiente `_think_wolf` del Lobo 1):
     - `attackers(p.id)` (`wildlife_run.gd:532-538`) **cuenta al lobo herido como atacante**, subiendo la probabilidad de `Fight.FINISH` (p. ej. de 10 % a 25 % o de 25 % a 50 %) si el aldeano cae en esa ventana.
     - Al siguiente `_think_wolf`, la línea `370` lo manda de nuevo a `"huye"`, generando un rebote `echado → ataca → huye → echado` en cada alerta de la manada.
  2. **Lobo echado muerde mientras se levanta (`despierta > 0`):** `_pack` pone `ob.despierta = WAKE_S (1.6 s)` y `ob.estado = "ataca"` a la vez (`442-443`). `_think_wolf` (`388-392`) mantiene al lobo quieto sin camino durante `1.6 s` ("se está levantando"), pero **`_bite_step` nunca comprueba `float(b.get("despierta", 0.0)) > 0.0`**. Si un aldeano pasa a `<= 1.8 m` de un lobo echado recién despertado en `"ataca"`, el lobo lo muerde inmediatamente desde el suelo antes de haberse levantado.
- **Certeza:** **Seguro.**
- **Severidad:** **Alta.**
- **Clase de error:** Ventana entre cambio de estado (`_pack`), pensamiento periódico (`THINK_S`) y daño por sub-paso (`_bite_step`).
- **Cómo se comprobaría:** Prueba GUT sobre `WildlifeRun`:
  1. Dos lobos en la misma guarida: Lobo 1 con `vida = 12.0` en estado `"echado"` y Lobo 2 sano; llamar `_pack(lobo2, p, "ataca")` → verificar que `_body(lobo1.id).estado` cambia a `"ataca"` y `attackers(p.id)` sube a `2`.
  2. Lobo echado con `despierta = 1.6`, `estado = "ataca"`, `bite_t = 0.0` y persona a `1.0 m`; llamar `_bite_step(a, b, 0.1)` → verificar que emite `bit` y suma `stats.mordidas` pese a `despierta > 0`.

---

### Hallazgo 2 — El cazador que retrocede ante un jabalí en `PeopleSim._hunt` atraviesa empalizadas terminadas (y edificios)

- **Archivo y líneas:** `src/people/people_sim.gd:1973-1980`
- **Código citado:**
```gdscript
# src/people/people_sim.gd:1973-1980 (_hunt, fase "apuntar")
			var need: float = (Hunting.CLOSE_DRAW_S if close else Hunting.DRAW_S) - p.step_t
			if t < need:
				if close:   # retrocede de a poco mientras tensa (sin salir corriendo: le daría la espalda)
					var back := Vector3(p.position.x - a.pos.x, 0.0, p.position.z - a.pos.z).normalized() * 0.6 * t
					var np := p.position + back
					if terrain == null or WildlifePlanner.ground_ok(terrain, np.x, np.z): p.position = Vector3(np.x, terrain.ground_height(np.x, np.z) if terrain else p.position.y, np.z)
				p.step_t += t
				return 0.0
```
- **Qué falla y escenario concreto:**
  En todo el movimiento normal (`_run` línea `439` y `_walk_only` línea `313`), `PeopleSim` pasa el paso por `_hits_wall(p, before, to)` (y la malla de navegación recorta las casas y muros). Sin embargo, el retroceso cuerpo a cuerpo contra un jabalí que carga (`close == true`, `d < 3.0 m`) mueve `p.position` directamente por terreno (`WildlifePlanner.ground_ok`), **sin comprobar `_hits_wall` / `Walls.person_blocked` ni obstáculos de edificios**.
  **Escenario:** El jugador trazó una empalizada junto al bosque donde hay jabalíes. Un cazador sale a cazar un jabalí cerca del muro; el jabalí herido carga y se le echa encima con el cazador de espaldas a la empalizada. Durante los `2.4 s` de `CLOSE_DRAW_S` (a `0.6 m/s`, hasta `1.44 m` por tiro), el cazador retrocede **atravesando la empalizada terminada** (y quedando del otro lado del cerco, o incluso metiéndose dentro de una obra/casa).
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Movimiento directo que omite la barrera de muros y obstáculos.
- **Cómo se comprobaría:** Prueba GUT sobre `PeopleSim`: colocar una empalizada terminada en `z = 0` (`wall_lines = [[(-10,0,0), (10,0,0)]]`), cazador en `(0,0,0.4)` en paso `"cazar"` fase `"apuntar"` y jabalí cargando en `(0,0,1.8)` (`d = 1.4 < CLOSE_M`). Avanzar `_hunt` `1.5 s`: `p.position.z` cruza a `-0.5`, atravesando la empalizada.

---

### Hallazgo 3 — `OxenRun.walk` atraviesa empalizadas cerradas si la malla no llega, y `PeopleSim._walk_only` evalúa `_hits_wall` sobre la cuerda sin partir `delta`

- **Archivo y líneas:** `src/work/oxen_run.gd:128-136, 223-224` y `src/people/people_sim.gd:281, 304-317`
- **Código citado:**
```gdscript
# src/work/oxen_run.gd:128-136 (walk)
		var goal: Vector3 = to if pen.is_empty() else Oxen.gate_points(pen)[0]
		var leg: PackedVector3Array = people_sim.query.call(start, goal) if people_sim and people_sim.query.is_valid() else PackedVector3Array()
		if leg.is_empty(): leg = PackedVector3Array([start, goal])
		elif Vector2(leg[leg.size() - 1].x - goal.x, leg[leg.size() - 1].z - goal.z).length() > 0.5: leg.append(goal)   # la malla no llega justo: el último tramo, derecho
		pts.append_array(leg)
```
```gdscript
# src/people/people_sim.gd:304-317 (_walk_only)
func _walk_only(p: Person, delta: float) -> float:
	if not p.walking or delta <= 0.0: return 0.0
	var w := _walk_of(p)
	if w == null or w.done(): return 0.0
	var before := p.position
	var st := p.current_step()
	if st.has("presa"): return 0.0
	var pace: float = p.speed * float(st.get("lento", 1.0)) * float(st.get("corre", 1.0))
	var rest_t := w.advance_time(delta, pace)
	if _hits_wall(p, before, w.position): return delta
	p.position = w.position
	p.walking = not w.done()
	if p.walking: p.heading = w.heading()
	return delta - rest_t
```
- **Qué falla y escenario concreto:**
  1. **Bueyes atravesando empalizadas (`OxenRun.walk`):** Cuando un corral o la estaca queda separado por una empalizada sin portón, `people_sim.query.call(start, goal)` devuelve un camino que termina en la cara exterior del muro (`> 0.5 m` de `goal`) o vacío. Las líneas `130-131` añaden un tramo recto hasta `goal`, y `OxenRun._move` (`223-224`) no consulta `Walls.blocks_step`, por lo que el buey **camina en línea recta atravesando la empalizada cerrada** (y también el agua o cualquier edificio si la malla no llegó).
  2. **Falso choque en portones/esquinas lejos de cámara (`PeopleSim._walk_only`):** A diferencia de `_run` (donde `dt` se parte con `SimStep.split` en sub-pasos de `<= 0.25 s`), `_walk_only` avanza un `delta` entero (a `×5` de noche con `NIGHT_PACE = 2.22`, `Engine.time_scale ≈ 11.1`, un cuadro de 60 ms son `0.67 s` de juego ≈ `1.5–2.2 m` corriendo/por camino) a lo largo de la polilínea `w`, y luego comprueba `_hits_wall(p, before, w.position)` sobre la **cuerda recta** entre `before` y `w.position`. Si la polilínea dobla en ángulo por un **portón** abierto o rodea la punta de una empalizada, la cuerda corta la pared adyacente al poste y dispara un falso `_hits_wall`, rebotando al aldeano y pudiendo hacerle abandonar un viaje perfectamente válido tras `WALL_HITS_MAX = 3` choques.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Fallback en línea recta sin colisión con muros (bueyes) y chequeo de cuerda sobre paso largo sin subdividir (personas).
- **Cómo se comprobaría:**
  1. Prueba GUT sobre `OxenRun.walk`: simular `people_sim.query` devolviendo un camino que frena antes de un muro en `z = 0` (`start = (0,0,-5)`, `goal = (0,0,5)`, `leg = [(0,0,-5), (0,0,-1)]`): `leg.append(goal)` produce el segmento `(-1) → (+5)` que cruza el muro en `z = 0`.
  2. Prueba GUT sobre `PeopleSim._walk_only`: muro de `(-10,0,0)` a `(0,0,0)` con portón a la derecha (`x > 0`), polilínea `PathWalk` que pasa legalmente por `(0.5, 0, -0.5) → (1.0, 0, 0.0) → (-0.5, 0, 0.5)` y llamar `_walk_only(p, 1.5)`: la cuerda `before (-0.5? / 0.5,-0.5) → (-0.5,0.5)` cruza `(-10,0,0)–(0,0,0)` y dispara `_hits_wall == true` pese a pasar por el portón.

---

### Hallazgo 4 — `Sites.open_grave`, `Sites.throw_in_pit` y `"enterrar"` no comprueban `Sites.demolishing(s)`: un peón en camino entierra en un cementerio o fosa en demolición y la traba al 100 % para siempre

- **Archivo y líneas:** `src/people/burials.gd:82`, `src/people/people_sim.gd:1278-1297`, `src/work/sites.gd:1297-1305, 1318-1323, 1371-1372, 1427`
- **Código citado:**
```gdscript
# src/people/burials.gd:82
		if String(s.estado) != "lista" or Sites.demolishing(s): continue   # la que se desarma no recibe más (el revisor del 8-dic: quedaba trabada con una tumba)
```
```gdscript
# src/people/people_sim.gd:1278-1289 ("enterrar")
			if p.step_t == 0.0:   # recién llega: que se pueda todavía; deja el cuerpo atravesado a los pies y abre la fosa
				var ok: bool = p.carry == "cuerpo" and not rec.is_empty() and int(rec.tumba) == -1 and not s.is_empty() and String(s.estado) == "lista" and burials.carrier_of(dead_id) == p.id
				if ok and plot >= 0:
					ok = sites.open_grave(site_id, plot, dead_id)
...
				elif ok:
					ok = int(s.get("cuerpos", 0)) < Sites.FOSA_CAP
```
```gdscript
# src/work/sites.gd:1297-1305 y 1318-1323
func open_grave(id: int, plot: int, dead: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("cementerio", false) or String(s.estado) != "lista": return false
...
func throw_in_pit(id: int) -> bool:
	var s := get_site(id)
	if s.is_empty() or not BUILDINGS[s.tipo].get("fosa", false) or String(s.estado) != "lista" or int(s.get("cuerpos", 0)) >= FOSA_CAP: return false
```
- **Qué falla y escenario concreto:**
  `Burials.destination` (`burials.gd:82`) evita asignar **nuevos** entierros a un cementerio o fosa marcados para demoler, pero **no** protege el caso en que un peón ya había salido con el cuerpo antes de marcar la demolición.
  **Escenario:**
  1. Hay un cementerio vacío (o una fosa común vacía) y un muerto en el suelo. Un peón toma el trabajo `"enterrar"`, levanta el cuerpo (`p.carry = "cuerpo"`) y camina hacia el cementerio.
  2. Mientras el peón camina, el jugador marca el cementerio vacío para demoler (`Sites.mark_demolish`): como `s.tumbas` todavía está vacío, `demolish_why_not` devuelve `""` y `s["demoler"] = 0.0`.
  3. El peón llega al cementerio y ejecuta `"enterrar"`: ni la línea `1279`, ni `open_grave` (`1299`), ni `throw_in_pit` (`1320`) comprueban `Sites.demolishing(s)`. Abre la tumba, la cava y entierra al muerto en el cementerio que los demás peones están desarmando.
  4. Al terminar el trabajo de demolición (`demolish_ready` → `Main.demolish_site` → `Demolition.why_not`), `Sites.demolish_why_not` (`1371`) devuelve `"tiene tumbas"` (o `"tiene cuerpos adentro"`). La obra queda marcada al 100 % en `demoler_trabado` para siempre, hasta que el jugador la desmarque a mano.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Chequeo de precondición presente al decidir pero ausente al ejecutar.
- **Cómo se comprobaría:** Prueba GUT sobre `Sites`: crear cementerio terminado vacío, llamar `sites.mark_demolish(id, true)` y luego `sites.open_grave(id, 0, 10)` → devuelve `true` (y `sites.throw_in_pit(pit_id)` devuelve `true` en una fosa marcada con `demoler`), dejando `Sites.demolish_why_not(s) != ""`.

---

### Hallazgo 5 — Cuatro huecos en el rescate de caídos: sin `_blocked` (bucle infinito), brecha 140–180 m, `boar_guarding` activo de noche y ventana 19:00–20:00 con lobos patrullando

- **Archivo y líneas:** `src/people/people_sim.gd:1168, 2069, 2592-2621, 3273-3345`, `src/people/decider.gd:45, 556-570`, `src/work/wildlife_run.gd:51, 369, 519-528`, `src/core/clock.gd:23, 89-90`
- **Código citado:**
```gdscript
# src/people/people_sim.gd:1168 ("rescatar") y 2069 / 2611-2621 (_send_rescuer)
			if who == null or who.fallen < 0.0 or who.carried_by >= 0 or p.carry != "" or Vector2(who.position.x - p.position.x, who.position.z - p.position.z).length() > 3.0:
				_fail(p)
				return t - need
...
const RESCUE_SEND_M: float = 140.0
...
		var d := Vector2(q.position.x - p.position.x, q.position.z - p.position.z).length()
		if d < RESCUE_SEND_M: anyone = true
		if now - float(_rescue_sent.get(q.id, -100.0)) < 0.5: continue
		if d < best_d and d < RESCUE_SEND_M:
			best_d = d
			best = q
	if best: ...
	elif not anyone:
		_say_rescue_blocked(p, "lejos")
```
```gdscript
# src/work/wildlife_run.gd:51, 369 y 519-528 (boar_guarding)
const DUSK: float = 19.0         ## desde esta hora recorre su territorio (y hasta DAWN_W)
...
	var night := Clock.hour >= DUSK or Clock.hour < DAWN_W
...
func boar_guarding(pos: Vector3, r: float) -> bool:
	for id in wildlife.animals:
		var a: Dictionary = wildlife.animals[id]
		if String(a.especie) != "jabali" or _flat(pos, a.pos) >= r: continue
		var est := state(int(id))
		if est == "huye" or (est == "echado" and float(a.get("vida", Fight.BOAR_HP)) < Fight.BOAR_HP * 0.6): continue
		var pl: Dictionary = wildlife.place(int(a.lugar))
		if pl.is_empty(): continue
		if _flat(pos, pl.centro) <= float(pl.radio) + float(Wildlife.SPECIES.jabali.suelta): return true
	return false
```
```gdscript
# src/core/clock.gd:22-23, 89-90 y src/people/decider.gd:45, 564-565
const DAWN: float = 6.0
const DUSK: float = 20.0
static func is_night_hour(h: float) -> bool:
	return h < DAWN or h >= DUSK
...
const RESCUE_MAX: float = 180.0
...
			var wolf_d: Callable = ctx.get("wolf_danger", ctx.get("danger", Callable()))
			if dark and wolf_d.is_valid() and bool(wolf_d.call(q.position)): continue   # de noche los lobos rondan su territorio: se espera a la mañana ... el jabalí de noche duerme
```
- **Qué falla y escenario concreto:**
  1. **Caído inalcanzable → bucle infinito del rescatador:** `_unreachable_work` (`people_sim.gd:3273-3345`) no tiene rama para `"rescatar"`. Si un aldeano cae tras una empalizada sin portón o en terreno donde la malla termina a `> 3.0 m`, el rescatador agota `TARGET_TRIES = 3`, camina hasta el borde, falla en `"rescatar"` (`1168`), vuelve a decidir y como `RESCUE_SCORE = 0.97` sigue ganando a todo, intenta rescatar al mismo caído en bucle hasta que el caído muere desangrado (o el rescatador llega a hambre/sed `URGENT`).
  2. **Brecha entre `RESCUE_SEND_M` (140 m) y `RESCUE_MAX` (180 m):** Si un cazador o minero cae a `155 m` del adulto más cercano, `_send_rescuer` compara contra `140 m`, concluye `anyone == false`, avisa `"no hay nadie libre cerca"` y **no interrumpe ni despierta a nadie**, aunque `Decider.choose` sí lo rescataría (`155 < 180 m`). Si todos los adultos están durmiendo o en tareas largas durante las `~4.5 h` de sangrado tras un ataque de lobos (`10.0 / 2.2`), el caído muere sin que nadie salga a buscarlo.
  3. **`boar_guarding` bloquea 24 horas (incluso con el jabalí dormido de noche):** En `wildlife_run.gd:524`, un jabalí echado solo se excluye si está **herido** (`vida < BOAR_HP * 0.6`). Un jabalí sano durmiendo de noche (`estado == "echado"`, `20:30–05:30`) sigue devolviendo `true` en `boar_guarding` (contradiciendo el comentario de `decider.gd:565`: `"el jabalí de noche duerme"`). Como el jabalí duerme a `<= 3 m` del revolcadero y de día hoza ahí mismo, un aldeano caído dentro del revolcadero tiene el rescate bloqueado **las 24 horas** (y muere en `~10 h` salvo que un cazador con `"Cazar jabalíes"` activado hiera/mate a todos los jabalíes a menos de 20 m).
  4. **Ventana 19:00–20:00 (`WildlifeRun.DUSK = 19.0` vs `GameClock.DUSK = 20.0`):** A las `19:00` los lobos ya entran en modo noche (`night == true` → patrullan todo el territorio con `ve_noche = 28 m` y `suelta = 27 m`), pero `GameClock.is_night_hour(19.5)` devuelve `false`. Tanto `Decider.choose:565` como `_send_rescuer:2594` consideran que todavía es de día y mandan rescatadores desarmados al borde del territorio de lobos mientras la manada patrulla activamente.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Desalineación de umbrales (`140` vs `180`, `19.0` vs `20.0`), estado nocturno omitido y falta de manejo de destino inalcanzable.
- **Cómo se comprobaría:**
  - Prueba GUT sobre `WildlifeRun.boar_guarding`: jabalí sano (`vida = 90`) con `estado = "echado"` a `5 m` del caído en su revolcadero → `boar_guarding` devuelve `true`.
  - Prueba GUT: a `Clock.hour = 19.5`, `GameClock.is_night_hour(19.5) == false` mientras `Clock.hour >= WildlifeRun.DUSK == true`.
  - Prueba GUT sobre `Decider.choose` con caído a `155 m`: `Decider` elige `"rescatar"` (`155 < 180`), mientras `_send_rescuer` no interrumpe a nadie (`155 >= 140`).

---

### Hallazgo 6 — Un aldeano muerto dentro de un revolcadero de jabalíes (o una guarida de lobos) queda sin enterrar para siempre

- **Archivo y líneas:** `src/people/decider.gd:552`, `src/people/burials.gd:131`, `src/work/wildlife_run.gd:504-507`, `src/work/hunting.gd:14, 100-101`, `src/work/wildlife.gd:127-128`
- **Código citado:**
```gdscript
# src/people/decider.gd:552 y src/people/burials.gd:131
		burial = burials.next_job(deaths, sites, from, now, func(q: Vector3) -> bool: return _dangerous(ctx, q))
...
		if risky.is_valid() and bool(risky.call(d.pos)): continue
```
```gdscript
# src/work/wildlife_run.gd:504-507 (danger_at)
func danger_at(pos: Vector3, margin: float = 8.0, kinds: Array = ["lobo", "jabali"]) -> bool:
	for pl in wildlife.places:
		if not String(pl.especie) in kinds or not String(pl.especie) in ["lobo", "jabali"] or wildlife.count(int(pl.i)) == 0: continue
		if _flat(pos, pl.centro) <= float(pl.radio) + margin: return true
```
```gdscript
# src/work/hunting.gd:14 y 100-101
const LIMIT := {"ciervo": 3, "jabali": 2}   ## cada manchón (o guarida) conserva tantos: no se caza por debajo
...
static func huntable(especie: String, n: int, reserved: int) -> bool:
	return LIMIT.has(especie) and n - reserved > int(LIMIT[especie])
```
- **Qué falla y escenario concreto:**
  Los ataques de jabalíes y lobos ocurren casi siempre dentro de `pl.radio + 8.0 m` (su propio territorio/revolcadero). Sin embargo, `Burials.next_job` filtra cuerpos con `_dangerous(ctx, d.pos)` → `danger_at(d.pos, 8.0)`, que devuelve `true` **las 24 horas del día mientras haya al menos 1 animal vivo en ese lugar** (sin distinguir si los lobos están dormidos de día ni si los jabalíes están apartados).
  **Escenario:** Un aldeano muere por colmillos de jabalí dentro de un revolcadero (p. ej. a 10 m del centro). Aunque el jugador active `"Cazar jabalíes"` en la cabaña del cazador, `Hunting.LIMIT["jabali"] = 2` **prohíbe cazar por debajo de 2 jabalíes**, así que el cazador jamás puede vaciar el revolcadero (`wildlife.count(pl.i)` nunca baja de 2). Sin construir una torre de vigía a `<= 30 m` del revolcadero (algo que el jugador puede no tener desbloqueado o no pensar hacer junto a un revolcadero lejano), **ese cuerpo queda sin enterrar por el resto de la partida**: su familia sufre el luto extendido de 6 días en vez de 3 (`Mourning.DAYS_NONE`), y si no hay cementerio terminado, `Mourning.village_gloom` penaliza `-5` de ánimo a toda la aldea indefinidamente. Lo mismo ocurre en guaridas de lobos, que nadie caza proactivamente y reponen 1 lobo por estación mientras quede uno vivo (`wildlife.gd:127-128`).
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Interacción de reglas que crea un estado irrecuperable (cuerpo eternamente sin enterrar).
- **Cómo se comprobaría:** Prueba GUT: colocar un cuerpo en el centro de un revolcadero con `2` jabalíes (`== Hunting.LIMIT.jabali`) y un cementerio terminado con lugar. Comprobar que `Hunting.huntable("jabali", 2, 0) == false`, `wildlife_run.danger_at(body.pos) == true` (tanto de día como de noche) y `burials.next_job(...)` devuelve `{}` indefinidamente.

---

### Hallazgo 7 — Al matar un jabalí en `PeopleSim._hunt` falta `Plan.go_to(c.pos)` antes de `"cargar_presa"`, teletransportando el cadáver desde hasta 22 m

- **Archivo y líneas:** `src/people/people_sim.gd:1205-1221, 1981-2017`, `src/people/decider.gd:1005-1008`
- **Código citado:**
```gdscript
# src/people/decider.gd:1005-1008
			plan = [Plan.hunt(hunt_prey, int(job_site.id), a.pos, "caza " + String(words[1])),
				Plan.lift_prey(hunt_prey, a.pos, "se carga %s al hombro" % la),
				Plan.go_to(Hunting.butcher_spot(job_site), "lleva %s a la cabaña" % la),
				Plan.butcher(int(job_site.id), hunt_prey, table, "carnea " + la)]
```
```gdscript
# src/people/people_sim.gd:1994-2017 (_hunt)
			if hit and String(a.especie) in ["lobo", "jabali"] and wildlife_run:   # el lobo (12c) y el jabalí (12c-2): una flecha no alcanza
				wildlife_run.damage(id, Fight.ARROW_DMG, p.position, p.id)
				if wildlife.animals.has(id):
					if wildlife_run.state(id) == "huye":   # herido, se va a su guarida: no lo sigue
						_next(p)
						return t - need
					p.step_t = 0.0   # tensa otra vez (el jabalí viene cargando: otra flecha antes de que llegue)
					return t - need
				st.mato = true
				if wildlife.carcasses.has(id): wildlife.carcasses[id]["cabana"] = SaveGame.whole(st, "obra", -1)
				if String(a.especie) == "jabali":
					stats["cazados"] = int(stats.get("cazados", 0)) + 1
					Events.say("%s cazó un jabalí." % p.name.get_slice(" ", 0), "info")
				_next(p)
				return t - need
			if hit:
				wildlife.kill(id, SaveGame.whole(st, "obra", -1))
				st.mato = true
				stats["cazados"] = int(stats.get("cazados", 0)) + 1
				var c: Dictionary = wildlife.carcasses[id]
				if wildlife_run: wildlife_run.scare_place(int(a.lugar), p.position)
				p.plan.insert(p.step + 1, Plan.go_to(Hunting.stalk_point(c.pos, p.position, 1.1), "va a buscar " + String(Hunting.prey_words(String(c.especie), bool(c.macho))[0])))
				_next(p)
				return t - need
```
```gdscript
# src/people/people_sim.gd:1210-1220 ("cargar_presa")
			var cid := SaveGame.whole(st, "presa", -1)
			var c: Dictionary = wildlife.carcasses.get(cid, {}) if wildlife else {}
			if c.is_empty() or int(c.por) >= 0 or p.carry != "":
				_fail(p)
				return t - need
			c.por = p.id
			c.mesa = -1
			p.carry = "presa_" + ...
```
- **Qué falla y escenario concreto:**
  1. Cuando el cazador abate un **ciervo** (`2009-2017`), inserta `Plan.go_to(Hunting.stalk_point(c.pos, p.position, 1.1), ...)` antes de `"cargar_presa"`. Cuando abate un **jabalí** (`1994-2008`, p. ej. con 3 flechas a 15–22 m mientras carga), **no inserta el `Plan.go_to`**. Avanza directo al paso siguiente (`"cargar_presa"`), que **no verifica la distancia al cadáver**: tras `3.0 s` en el sitio donde disparó, el jabalí muerto a 15–20 m de distancia **aparece teletransportado sobre el hombro del cazador** (`c.por = p.id`, y en la línea `415` `c.pos = p.position`).
  2. Además, en la misma rama, cuando el jabalí huye herido (`1997-1999`) o el cazador se queda sin flechas (`1981-1983`), llama `_next(p)` en lugar de `_fail(p)`, entrando en el paso `"cargar_presa"` durante `3.0 s` sobre una presa viva inexistente en `carcasses` antes de fallar en la línea `1213`.
- **Certeza:** **Seguro.**
- **Severidad:** **Media.**
- **Clase de error:** Paso faltante en rama paralela (`jabali` vs `ciervo`) y ausencia de validación de distancia en `"cargar_presa"`.
- **Cómo se comprobaría:** Prueba GUT sobre `PeopleSim._hunt`: cazador en `(0,0,0)` con plan de caza de jabalí (`[hunt, lift_prey, go_to, butcher]`) y jabalí con `vida = 20.0` en `(0,0,18.0)`. Hacer acertar la flecha: el jabalí muere en `(0,0,18.0)`, el plan no contiene `ir` hacia `(0,0,18.0)` y tras `3.0 s` el cazador en `(0,0,0)` termina `"cargar_presa"` con `p.carry == "presa_jabali"` y `c.pos == (0,0,0)`.

---

### Hallazgo 8 — `WildlifeRun.tick` reutiliza el snapshot `folks` tras muertes en el mismo cuadro, y `_bite_step`/`_tusk_step` no revisan la correa entre ciclos de `THINK_S`

- **Archivo y líneas:** `src/work/wildlife_run.gd:103-110, 146-156, 456-468, 661-669, 722-733`
- **Código citado:**
```gdscript
# src/work/wildlife_run.gd:103-110 (tick)
	var folks := _folks()
	for id in wildlife.animals.keys():
		var a: Dictionary = wildlife.animals[id]
		var b := _body(id)
		var near := _near(a.pos, cam, folks)
		var dt: float = b.lod.take(delta, _frame, 1 if near else LOD_EVERY)
		for s in SimStep.split(dt):
			_step(a, b, s, folks)
```
```gdscript
# src/work/wildlife_run.gd:661-668 (_think_boar)
	for p in folks:
		if p.fallen >= 0.0 or p.carried_by >= 0: continue
		var d := _flat(p.position, a.pos)
		if d < Fight.GRUNT_M * reach(p) and d < best and _flat(p.position, den) <= reach_m:
			best = d
			who = p
	if who != null:
		_grunt(a, b, who)
```
- **Qué falla y escenario concreto:**
  1. **Snapshot `folks` obsoleto dentro de `tick`:** `folks` se construye una vez antes del bucle sobre `wildlife.animals`. Si el Animal 1 mata a un aldeano `p` durante `_bite_step` o `_tusk_step` en ese cuadro (`people.remove(p.id)`), `p` sigue en el arreglo local `folks`. `_think_wolf` (`416`) tiene el chequeo `people_sim.people.get_person(p.id) == null`, pero **`_think_boar` (`662`) y `_think` de ciervos (`146`) no lo tienen**. El Jabalí 2 en el mismo cuadro detecta al aldeano ya muerto, llama `_grunt`, suma `stats.grunidos`, y pone a toda la piara a gruñir mirando un cadáver durante `0.4 s`; un ciervo cercano puede alertarse/huir por el muerto en ese mismo cuadro.
  2. **Mordida/colmillazo fuera de la correa durante hasta `THINK_S` (0.4 s):** `_think_wolf` (`385`) y `_think_boar` (`620-621`) sueltan a la presa al cruzar el límite del territorio (`terr + leash` / `reach_m`), pero solo corren cada `THINK_S = 0.4 s`. En cambio, `_bite_step` (`456-468`) y `_tusk_step` (`722-733`) corren en cada sub-paso sin comprobar la distancia a `den`, pudiendo asestar una mordida o colmillazo extra después de que el aldeano ya salió de la zona de persecución.
- **Certeza:** **Seguro.**
- **Severidad:** **Baja.**
- **Clase de error:** Ventana entre sub-pasos por cuadro y decisión periódica (`THINK_S`) / snapshot sin refrescar.
- **Cómo se comprobaría:** Prueba GUT sobre `WildlifeRun.tick`: dos jabalíes en el mismo revolcadero y un aldeano con `health = 5.0` a `1.0 m` del Jabalí 1 (en `"carga"`, `bite_t = 0.0`) y `5.0 m` del Jabalí 2 (en `"hoza"`, `think = 0.0`). Al correr `tick(0.1)`, el Jabalí 1 mata al aldeano y en el mismo `tick` el Jabalí 2 entra en `"grune"` apuntando al muerto (`stats.grunidos == 1`).

---

## Respuestas explícitas a las preguntas de la FASE 6

### 1. Lo que hace un animal cada cuadro vs cada `THINK_S` (0.4 s): mapa de ventanas

| Acción periódica (`THINK_S = 0.4 s`, o ×4 con `LOD_EVERY` lejos) | Acción por sub-paso (`_step` / `_move` / `_bite_step` / `_tusk_step`) | Ventana / resultado |
|---|---|---|
| `_think_wolf` suelta al herido (`vida <= WOLF_FLEE`) y mantiene quieto al que se levanta (`despierta > 0`) | `_bite_step` muerde cada sub-paso sin mirar `despierta > 0` ni correa (`leash`), y `_pack` recluta lobos con `vida <= WOLF_FLEE` | **Hallazgo 1 (Alta)** y **Hallazgo 8 (Baja)** |
| `_think_wolf` / `_think_boar` sueltan al aldeano que entró en una casa o subió a la torre (`out_of_reach()`) | `_bite_step:458` y `_tusk_step:724` sí comprueban `p.out_of_reach()`, `p.fallen >= 0` y `Walls.blocks_step` | **Cubierto** (sin ventana de daño a cubierto ni a través de muros) |
| `_think_wolf` / `_think_boar` sueltan al cruzar `terr + leash` / `reach_m` | `_bite_step` / `_tusk_step` no revisan distancia a `den`; `_move` persigue por el último `b.pts` hasta `0.4 s` más | **Hallazgo 8 (Baja):** posible golpe extra en los `0.4 s` tras salir de la correa |
| `_think` / `_think_boar` leen `folks` calculado al inicio de `tick()` | `_bite_step` / `_tusk_step` pueden matar a un aldeano en medio del bucle sobre `wildlife.animals` | **Hallazgo 8 (Baja):** `_think_boar` y ciervos ven un muerto del mismo cuadro |
| `WildlifeRun.tick` aplica `LOD_EVERY = 4` cuando `not _near` (`>= 90 m` de gente y `>= 135 m` de cámara) | Cuando hay alguien cerca (`< 90 m`), `every = 1` y `SimStep.split` limita cada sub-paso a `0.25 s` | **Cubierto:** las interacciones con personas siempre corren cuadro a cuadro (`near == true`) |

### 2. ¿Alguien puede quedar herido sin rescate nunca? ¿Un muerto sin enterrar para siempre?

- **Herido (caído) que nadie rescata:**
  1. **Por diseño / distancia:** si cae a `> 180 m` (`Decider.RESCUE_MAX`) de todo adulto sano, nadie lo rescata. Además, entre **`140 m` (`RESCUE_SEND_M`) y `180 m`** nadie es interrumpido por `_send_rescuer` (**Hallazgo 5**).
  2. **Inalcanzable:** si cae tras una empalizada sin portón o a `> 3 m` de la malla, el rescatador entra en bucle infinito porque `_unreachable_work` no contempla `"rescatar"` (**Hallazgo 5**).
  3. **Jabalí en revolcadero:** `boar_guarding` bloquea el rescate las 24 horas (incluso con jabalíes sanos dormidos de noche), hasta que muera desangrado en `~10 h`, salvo que el jugador mande un cazador a matar/herir a los jabalíes (**Hallazgo 5**).
  4. **Lobos de noche:** un caído por lobos queda en `NEAR_DEATH = 10` (`~4.54 h` de vida) mientras la noche dura `10 h` (`20:00–06:00`) y `Decider.choose:565` bloquea el rescate en territorio de lobos hasta las `06:00` (intencional como letalidad nocturna, aunque con la brecha extra de `19:00–20:00` del **Hallazgo 5**).
  5. **Todos los adultos incapacitados/urgentes:** si no queda ningún adulto sano (`health >= 40`, `sick == ""`) sin hambre/sed crítica.
- **Muerto sin enterrar para siempre:**
  1. **Dentro de un revolcadero de jabalíes (`pl.radio + 8 m`):** **sí, por bloqueo estructural** (**Hallazgo 6**): `danger_at` lo excluye siempre mientras haya jabalíes y `Hunting.LIMIT.jabali = 2` impide que los cazadores vacíen el revolcadero.
  2. **Dentro de una guarida de lobos (`pl.radio + 8 m`):** **sí** mientras quede al menos 1 lobo vivo (reponen 1 por estación y ningún cazador los limpia sin ataque o torre de vigía a ≤ 30 m; **Hallazgo 6**).
  3. **Sin peones libres:** solo `peon` entierra (`decider.gd:551`); si el jugador fija cupos manuales ocupando a todos los adultos, ningún cuerpo se entierra y no existe aviso específico (en invierno los puestos parados no-servicio ayudan vía `winter_helper`).
  4. **Sin cementerio / cementerio lleno / sin fosa común (enemigos):** los aldeanos solo van a cementerio (avisa cuando está lleno, no si falta construir el primero) y los enemigos solo a fosa común (sin aviso si se llena `FOSA_CAP`).
  5. **Cementerio/fosa demolido a destiempo:** un peón en camino puede enterrar dentro de uno marcado para demoler y dejar la demolición trabada (**Hallazgo 4**).

### 3. La empalizada y el portón: ¿un animal o una persona la cruza por algún lado?

- **Personas:**
  - **SÍ, en combate contra jabalíes (`PeopleSim._hunt:1975-1979`, Hallazgo 2):** al retroceder disparando de cerca (`close == true`), `p.position` se actualiza sin `_hits_wall` ni `Walls.person_blocked`, atravesando empalizadas terminadas.
  - **SÍ, caso intencional al terminarse el muro (`set_wall_lines:87-93`, `_hits_wall:323-325`):** quien estaba a `< 0.8 m` de la línea cuando el muro se terminó queda en `_on_wall` y puede salir hacia cualquier lado hasta alejarse de `0.8 m`.
  - **Movimiento normal (`_run`):** cubierto por la caja de malla (`Walls.obstacle`, `NAV_HALF = 0.95`, `NAV_END = 0.85`), por `Walls.path_crosses` en caminos de la aldea, y por `_hits_wall` → `Walls.person_blocked` en cada sub-paso (pasan libremente por portones terminados y en obra).
  - **Movimiento LOD (`_walk_only`, Hallazgo 3):** no deja cruzar un muro recto, pero al evaluar la cuerda de un `delta` sin partir puede generar **falsos choques** al doblar por un portón o punta de muro lejos de la cámara.
- **Fauna silvestre (ciervos, lobos, jabalíes):**
  - **No cruzan muros ni portones terminados al caminar/correr/cargar:** `Sites.barrier_lines()` incluye muros y portones con `estado == "lista"`; `Walls.clip_path` recorta los caminos `ANIMAL_BACK = 0.9 m` antes, `_clear_line` rechaza líneas rectas que cruzan `barriers`, y `WildlifeRun._move:337` frena todo paso que cruce `Walls.blocks_step` (con `BARRIER_PAD = 0.25 m` en puntas/esquinas para que no se cuelen por esquinas).
  - **No muerden ni cornean a través de muros/portones terminados:** `_bite_step:461`, `_tusk_step:726` y `_charge:707` comprueban `Walls.blocks_step(a.pos, p.position, barriers)`.
  - **Sí cruzan un portón en obra (`estado == "obra"`):** documentado y previsto (`ALDEANOS.md:1549`: "Mientras se hace, el portón es un hueco").
  - **Excepción de nacimiento (`Wildlife._spawn:147-154`):** si el jugador encierra o corta un manchón/guarida con una empalizada, las crías nuevas nacen aleatoriamente dentro de `pl.radio * 0.6` sin filtrar por qué lado del muro caen.
- **Animales domésticos (bueyes):**
  - **SÍ cruzan empalizadas sin portón (`OxenRun.walk:130-131`, Hallazgo 3):** cuando `people_sim.query` no llega al destino (`leg.is_empty()` o queda a `> 0.5 m`), `OxenRun` añade un segmento recto al objetivo y camina atravesando la empalizada.

---

## Lo que se revisó y estaba bien

- **Combate y daño (`Fight` + `_fight` + `wolf_bite` + `boar_gore`):** la aritmética de daño, remate por tamaño de manada (`Fight.FINISH` solo para desarmados), caída a `NEAR_DEATH`, defensa con herramienta (`armed_step`) y protección contra mordidas/colmillazos a través de muros o a cubierto (`out_of_reach()`) están bien implementadas.
- **Alarma y campana (`_alarm`, `_bell_tick`, `_can_ring`, `_shelter_from_bell`, `"refugiarse"`):** el vigía en la torre y los que curan/rescatan no son cortados por la campana; el que duerme al raso sí recibe la alarma; el corte por `BELL_MAX_H = 4 h` y la salida por hambre/sed `URGENT` (tanto con campana como en `"refugiarse"` sin lobo acechando) evitan encierros mortales.
- **Curandera y enfermedad (`Healing`, `Sickness`, `_sickness_tick`, `"curar"`, `"curarse"`, `"paciente"`):** la casa con fuego no enferma y limpia rápido `cold_h` (`COLD_DECAY_HEARTH`), el azar usa `Sickness.roll` sin tocar el RNG de la persona, la curandera enferma/herida no atiende ni se cura a sí misma, y la espera a la mesa caduca al atardecer (`CARE_UNTIL + 1.5`).
- **Luto y cementerio (`Mourning`, `Cemetery`, `Deaths`):** el cálculo de fechas de luto (`DAYS_TOMB = 3` / `DAYS_NONE = 6`), parientes vivos (`kin`), tumbas huérfanas al cargar (`orphan_graves` + `keeps_digging`), validación de terreno seco para el cuerpo (`body_spot`) y rechazo de portones/muros cruzados (`WallTool.gate_spot:283-291`, `Walls.check_segment:181-184`) son consistentes.
- **Torre de vigía (`Watchtower` + `"vigilar"` + `_tower_shot`):** tras las correcciones de `revision_gemini.md`, comprueba distancia a la escalera, no dispara si la torre se demuele, apunta hacia el objetivo, no provoca carga del jabalí (`by = -1`) y asigna los cadáveres a la cabaña del cazador más cercana (`_nearest_lodge`).
