# Revisión de código — Fase 11: Lo que dicen los docs contra lo que hace el código

- **Proyecto:** Salmar (Godot 4.7.2, GDScript 2.0)
- **Rama auditada:** `reinicio` (estado actual del árbol de trabajo)
- **Alcance:** `docs/ALDEANOS.md`, `docs/AYUNTAMIENTO.md`, `docs/ARQUITECTURA.md` y los comentarios `##` / textos descriptivos en `src/` contrastados contra la implementación real.
- **Criterio:** Solo se listan afirmaciones concretas y vigentes (o comentarios `##` en archivos vivos) donde el código hace otra cosa. No se repiten los 10 hallazgos ya corregidos de `revision_gemini.md` ni se reportan entradas del diario histórico de `docs/ALDEANOS.md` que el propio documento marca después como reemplazadas salvo cuando siguen presentadas como regla vigente sin aclaración.

---

## Resumen de hallazgos

| ID | Severidad | Certeza | Doc / comentario | Código real | Resumen |
|---|---|---|---|---|---|
| F11-01 | **Media** | Seguro | `src/ui/build_menu.gd:22` | `src/work/sites.gd:37-39, 58-61` | La nota de la recolectora dice `"Junta bayas y hierbas en su zona"`, pero solo cosecha `"bayas"` (las hierbas salen únicamente de la huerta de la curandera). |
| F11-02 | **Media** | Seguro | `docs/ALDEANOS.md:1701` | `src/work/ledger.gd:11` | `ALDEANOS.md` (5.56) dice que `Ledger` `"Guarda 12 años de días"`, pero `Ledger.KEEP_DAYS = 168` (6 años de 28 días). |
| F11-03 | **Media** | Seguro | `docs/ALDEANOS.md:1671` | `src/work/sites.gd:1370` | `ALDEANOS.md` (5.52) dice que no se puede demoler `"un puesto suelto del mercado"`, cuando el código bloquea el puesto DE un mercado (`s.has("mercado_de")`) y sí deja demoler un puesto suelto. |
| F11-04 | **Media** | Seguro | `docs/ARQUITECTURA.md:99`, `src/people/people_balance.gd:425-427` | `src/core/clock.gd:24-26, 38, 50-52`, `src/people/decider.gd:62-64` | Siguen afirmando que de noche una hora dura 9 s de juego (todo dura el doble de horas) y que la gente se acuesta a las 19:30, contradiciendo el cambio de 5.39 (noche solo visual, todas las horas de 20 s de juego). |
| F11-05 | **Media** | Seguro | `docs/ARQUITECTURA.md:103, 107`, `src/world/camp_planner.gd:4-5`, `src/people/people_balance.gd:94` | `src/world/camp_view.gd:222-230`, `src/people/people_view.gd:301`, `src/people/person.gd` | Siguen afirmando que el campamento tiene `"tres carpas mirando al centro"` donde el que duerme no se dibuja (`Person.hidden`), contradiciendo las mantas al raso (visibles y alcanzables por lobos). |
| F11-06 | **Media** | Seguro | `docs/ARQUITECTURA.md:89` | `docs/ARQUITECTURA.md:26`, `src/people/people_view.gd:289-294` | La sección "El tiempo" dice que la altura sale de `TerrainData.get_height`, contradiciendo la Regla 12 del mismo doc (`ground_height`, nunca `get_height`) y a `PeopleView._ground`. |
| F11-07 | **Media** | Seguro | `docs/ARQUITECTURA.md:145-161` | `project.godot` (`[shader_globals]`) | La tabla de uniformes globales prohíbe escribir uniformes que no figuren en ella, pero omite `global_road_tex` y `global_road_map` ya declarados en `project.godot`. |
| F11-08 | **Baja** | Seguro | `docs/ALDEANOS.md:350-351, 358-359` | `src/work/sites.gd:38, 79-82`, `src/work/jobs.gd:53-54`, `src/world/climate.gd:81-86` | Las fichas de 5.3 y 5.4 siguen afirmando reglas viejas (recolectora 30 m, ancianos sin puesto, leñera sin zona, casa quema hasta 4/día) sin marcar que fueron cambiadas. |
| F11-09 | **Baja** | Seguro | `docs/ALDEANOS.md:1677, 1681-1682`, `src/ui/build_menu.gd:4, 56-57` | `src/ui/build_menu.gd:9-17, 60-61` | Dicen `"38 edificios"` y que el candado es `"solo para la mina"`, cuando hay 40 edificios en `BuildMenu` y el candado también bloquea por `TownHall` y tope de torres. |
| F11-10 | **Baja** | Seguro | `src/work/house_levels.gd:26-48, 70`, `src/people/needs.gd:114-115`, `src/work/barrows.gd:4-5, 29`, `docs/ARQUITECTURA.md:30-42, 118` | `src/work/sites.gd`, `src/people/mood.gd`, `src/work/barrows.gd:13`, `src/main/main.gd` | Comentarios `##` y mapas de arquitectura obsoletos que dicen `"Hoy no existe"`, `"Hoy solo se muestra en la carta"`, omiten `"almacen"` en carretillas y listan carpetas/archivos inexistentes (`src/entities`, `task_board.gd`, `steward.gd`). |

Totales: **10 hallazgos confirmados (`Seguro`)** — 0 Alta, 7 Media, 3 Baja.

---

## Hallazgos detallados

### [F11-01] `BuildMenu.BLURB["recolectora"]` promete `"bayas y hierbas"`, pero la recolectora solo cosecha bayas

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc / ficha que contradice al código
- **Archivo y líneas:** `src/ui/build_menu.gd:22` contra `src/work/sites.gd:37-39` y `src/work/sites.gd:55-61`

```gdscript
# src/ui/build_menu.gd:22
	"recolectora": "Junta bayas y hierbas en su zona.",
```

```gdscript
# src/work/sites.gd:37-39
	"recolectora": {"nombre": "choza de la recolectora", "fem": true, "pide": {"madera": 3}, "trabajo": 45.0, "radio": 1.9, "constructores": 2,
		"puestos": 2, "oficio": ["recolector", "recolectora"], "oficios": "recolectores", "zona": 50.0, "cosecha": "bayas",
		"pilas": [["bayas", Vector3(2.6, 0.0, -0.3)]], "solido": [3.0, 3.0]},
```

```gdscript
# src/work/sites.gd:55-61
	## La choza de la curandera ... junta hierbas de su huerta (`huerta`) de primavera a otoño.
	"curandera": {..., "pilas": [["hierbas", Vector3(-2.5, 0.0, 2.95)]], ...}
```

- **Qué falla (escenario concreto):**
  El jugador quiere subir el ayuntamiento al nivel 3 (`TownHall.LEVELS[3]`), que exige `"Hierbas en las pilas"`. Al recorrer el menú de construir, lee en la tarjeta de la choza de la recolectora `"Junta bayas y hierbas en su zona."`, construye recolectoras y asigna gente esperando conseguir hierbas. En el código, `"recolectora"` solo cosecha `"bayas"` y solo tiene pila de `"bayas"`; las hierbas únicamente salen de la huerta de `"curandera"`.

- **Cómo comprobarlo:**
  Inspección o prueba GUT verificando que `Sites.BUILDINGS["recolectora"].cosecha == "bayas"` y que ninguna pila ni tarea de `"recolectora"` produce `"hierbas"`, mientras `BuildMenu.blurb("recolectora")` contiene `"hierbas"`.

---

### [F11-02] `docs/ALDEANOS.md` (5.56) dice que el Libro de cuentas guarda 12 años; el código guarda 6 (`KEEP_DAYS = 168`)

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc que contradice al código
- **Archivo y líneas:** `docs/ALDEANOS.md:1701` contra `src/work/ledger.gd:11` y `src/core/clock.gd:21`

```markdown
<!-- docs/ALDEANOS.md:1701 -->
- **El libro de cuentas** (`Ledger`): ... Guarda 12 años de días; lo más viejo se suma aparte. Se guarda en la sección "cuentas".
```

```gdscript
# src/work/ledger.gd:11
const KEEP_DAYS: int = 168          ## los días que se guardan (6 años de juego): lo de antes se suma a `older` (el revisor: con 1...
```

```gdscript
# src/core/clock.gd:21
const DAYS_PER_SEASON: int = 7
```

- **Qué falla (escenario concreto):**
  Un año de juego dura `4 × 7 = 28` días. El código redujo `KEEP_DAYS` a `168` días (`168 / 28 = 6` años) en la revisión del módulo, pero `docs/ALDEANOS.md:1701` sigue documentando `"12 años de días"`. A partir del año 7, los días más viejos desaparecen de la curva diaria del Libro Mayor el doble de pronto de lo documentado.

- **Cómo comprobarlo:**
  Comprobar en GUT `assert_eq(Ledger.KEEP_DAYS / (GameClock.DAYS_PER_SEASON * 4), 6)` frente a la afirmación de `docs/ALDEANOS.md:1701`.

---

### [F11-03] `docs/ALDEANOS.md` (5.52) invierte qué puesto de mercado no se puede demoler

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc que contradice al código
- **Archivo y líneas:** `docs/ALDEANOS.md:1671` contra `src/work/sites.gd:1366-1373`

```markdown
<!-- docs/ALDEANOS.md:1671 -->
- **No se puede:** una obra a medias (se cancela), un puesto suelto del mercado (se demuele el mercado entero, con sus puestos), un cementerio con tumbas o una fosa con cuerpos, una casa con la mejora a medias (primero se cancela).
```

```gdscript
# src/work/sites.gd:1366-1373
static func demolish_why_not(s: Dictionary) -> String:
	if s.is_empty(): return "ya no está"
	if String(s.get("estado", "")) != "lista": return "todavía es una obra: se cancela"
	if String(s.get("tipo", "")) == TownHall.TIPO: return "es el ayuntamiento: no se desarma (como el centro del pueblo de Farthest Frontier)"
	if s.has("mercado_de"): return "es un puesto del mercado: se demuele el mercado entero"
	if not (s.get("tumbas", {}) as Dictionary).is_empty(): return "tiene tumbas"
	if int(s.get("cuerpos", 0)) > 0: return "tiene cuerpos adentro"
	return ""
```

- **Qué falla (escenario concreto):**
  La documentación llama `"puesto suelto"` al puesto que pertenece a un mercado por área (`s.has("mercado_de")`), invirtiendo el vocabulario usado en el resto de `ALDEANOS.md` (donde "puesto suelto" es el puesto independiente de partidas anteriores sin `mercado_de`). En el código, un puesto suelto (sin `mercado_de`) **sí** se puede demoler (`demolish_why_not` devuelve `""`), mientras que lo que no se puede demoler individualmente es un puesto **del mercado por área** (`s.has("mercado_de")`).

- **Cómo comprobarlo:**
  Prueba GUT: `Sites.demolish_why_not({"tipo": "puesto", "estado": "lista"})` devuelve `""`, mientras que con `"mercado_de": 1` devuelve `"es un puesto del mercado: se demuele el mercado entero"`.

---

### [F11-04] `docs/ARQUITECTURA.md` y `PeopleBalance` siguen describiendo la regla eliminada de "de noche todo dura el doble de horas"

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc y comentario `##` que contradicen al código
- **Archivo y líneas:** `docs/ARQUITECTURA.md:99` y `src/people/people_balance.gd:425-427` contra `src/core/clock.gd:5-9, 24-26, 38, 50-52, 94-95` y `src/people/decider.gd:62-64`

```markdown
<!-- docs/ARQUITECTURA.md:99 -->
- **De noche todo dura el doble de horas:** una hora de día son 20 s y una de noche 9 s (la noche pasa rápido, como en Farthest Frontier), pero caminar, comer o esperar duran segundos de juego. Una cena que empezaba a las 20 terminaba a las 23, y un paseo empezado un minuto antes de acostarse, pasadas las 22. Por eso la gente cena antes de que oscurezca, se acuesta con la última luz (19:30), de noche solo come o toma si es algo que la despertaría, y la hora de dormir corta lo que no importa. Todo lo que se agregue con hora (turnos, guardias, misa) tiene que contar con esto.
```

```gdscript
# src/people/people_balance.gd:425-427
## Las horas de comer: dan ganas. La cena termina antes de que oscurezca: de noche una hora de
## juego son 9 s y no 20, así que todo lo que se hace de noche dura el doble de horas (una cena
## que empezaba a las 20 terminaba a las 23; la sonda del 2-dic).
```

```gdscript
# src/core/clock.gd:24-26, 38, 50-52, 94-95
const SECONDS_PER_DAY_HOUR: float = 20.0
const SECONDS_PER_NIGHT_HOUR: float = 9.0   ## segundos REALES a ×1 que se ve pasar una hora de noche
const NIGHT_PACE: float = SECONDS_PER_DAY_HOUR / SECONDS_PER_NIGHT_HOUR   ## de noche el mundo corre así de rápido
...
	hour += delta / SECONDS_PER_DAY_HOUR   # `delta` ya viene acelerado de noche (_apply_pace)
...
func _apply_pace() -> void:
	var want := speed * (NIGHT_PACE if is_night_hour(hour) else 1.0) if speed > 0.0 else 0.0
	if not is_equal_approx(Engine.time_scale, want): Engine.time_scale = want
...
static func hours_for(secs: float) -> float:
	return maxf(secs, 0.0) / SECONDS_PER_DAY_HOUR
```

```gdscript
# src/people/decider.gd:62-63
	# La noche es solo visual (decisión del usuario, 7-dic): se trabaja, se caza y se camina igual de día y de noche.
	# Lo que es de verdad de noche mira el reloj: la sal no se seca y los lobos rondan (`dark`).
```

- **Qué falla (escenario concreto):**
  El 7 de diciembre (sección 5.39 de `ALDEANOS.md`) se cambió la noche a puramente visual: ahora TODAS las horas duran `20 s` de juego (`Engine.time_scale` se multiplica por `20/9` de noche), la gente trabaja igual de noche y ya no se acuesta a las 19:30 ni la hora de dormir corta tareas. Sin embargo, `docs/ARQUITECTURA.md:99` sigue dando como regla vigente que `"Todo lo que se agregue con hora (turnos, guardias, misa) tiene que contar con esto"` y `people_balance.gd:425-427` repite la explicación vieja de 9 s de juego por hora nocturna, confundiendo a cualquiera que diseñe nuevos turnos o eventos nocturnos.

- **Cómo comprobarlo:**
  Comparar `GameClock.hours_for(20.0)` (= `1.0` siempre, sin depender de la hora) y `Clock._apply_pace()` con las afirmaciones de `docs/ARQUITECTURA.md:99` y `src/people/people_balance.gd:425-427`.

---

### [F11-05] `docs/ARQUITECTURA.md`, `CampPlanner` y `PeopleBalance` siguen afirmando que el campamento tiene tres carpas donde el dormido es invisible (`Person.hidden`)

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc y comentario `##` que contradicen al código (resto de algo que ya no existe)
- **Archivo y líneas:** `docs/ARQUITECTURA.md:103, 107`, `src/world/camp_planner.gd:4-5, 11`, `src/people/people_balance.gd:94` contra `src/world/camp_view.gd:218-230` y `src/people/people_view.gd:236, 301`

```markdown
<!-- docs/ARQUITECTURA.md:103, 107 -->
- **El campamento (`CampPlanner`, puro):** tres carpas mirando al centro, una pila por comida (lo salvado del naufragio) y el pozo viejo a 12–32 m, en el claro, donde hay más agua subterránea dulce. Sus lugares son zonas libres (sin vegetación) y obstáculos de la navegación.
...
- **Pasos nuevos de `Plan`:** tomar, comer, beber y dormir, con hacia dónde mira (`mx`, `mz`). Durmiendo no se dibuja, no tiene barrita ni se puede elegir (`Person.hidden`).
```

```gdscript
# src/world/camp_planner.gd:4-5
## Como en Manor Lords: los náufragos llegan sin casa, arman CARPAS en el claro y dejan lo que
## salvaron del barco en PILAS en el suelo; ...
```

```gdscript
# src/people/people_balance.gd:94
const CAMP_TENTS: int = 3          ## carpas del arranque (los ocho, de a tres por carpa)
```

```gdscript
# src/world/camp_planner.gd:62 (código real debajo del comentario)
		# sin carpas (8-dic): el lugar de las mantas no es un obstáculo (las que caen sobre un árbol las saca off_nodes)
```

```gdscript
# src/people/people_view.gd:301 (código real)
	if (cur.get("suelo", false) == true or cur.get("raso", false) == true) and String(cur.get("k", "")) in ["dormir", "reposar"] and not p.walking: return _fallen_transform(p, st)   # duerme en el suelo (7-dic) o en su manta (8-dic): tendido, como el caído
```

- **Qué falla (escenario concreto):**
  Desde el 8 de diciembre (`docs/AYUNTAMIENTO.md` y 5.57) no existen carpas en el juego ni son obstáculos de navegación: los náufragos duermen **al raso sobre mantas**, **sí se dibujan tendidos**, **sí pueden seleccionarse** y **sí son visibles para lobos/alarma** (`hidden()` es `false` cuando `raso == true` o `suelo == true`). Sin embargo, `docs/ARQUITECTURA.md:103, 107` y las cabeceras `##` de `CampPlanner` y `PeopleBalance` siguen afirmando lo contrario — exactamente la fuente histórica de la clase de error "Predicado equivocado" de Fase 2.

- **Cómo comprobarlo:**
  Verificar en `CampView` que nunca se coloca ningún modelo de carpa (solo `MANTA_MODEL`), en `CampPlanner.plan` que las mantas no se agregan a `out.obstacles`, y en `Person.hidden()` que un aldeano con `raso: true` o `suelo: true` devuelve `false` (se dibuja tendido en `PeopleView`).

---

### [F11-06] `docs/ARQUITECTURA.md:89` dice que la altura de la gente sale de `TerrainData.get_height`, contradiciendo la Regla 12 del mismo archivo y a `PeopleView`

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc que contradice a sí mismo y al código
- **Archivo y líneas:** `docs/ARQUITECTURA.md:89` contra `docs/ARQUITECTURA.md:26` y `src/people/people_view.gd:288-294`

```markdown
<!-- docs/ARQUITECTURA.md:89 -->
- **Sin física para la gente ni los animales:** nada de `CharacterBody3D` ni `move_and_slide`. A ×5 cada paso de física es de 0,083 s y la física pierde precisión. Se camina por la malla con `PathWalk` y la altura sale del terreno (`TerrainData.get_height`), no de la malla.
```

```markdown
<!-- docs/ARQUITECTURA.md:26 -->
12. **Todo lo que se apoya en el suelo usa el suelo que se ve:** `TerrainData.ground_height` / `ground_normal` (las facetas de `TerrainFacets`), nunca `get_height`. `get_height` (la grilla lisa de 2 m) es para lo que CLASIFICA el terreno (agua, playa, pendiente, caminable) y para la navegación (ver "El suelo que se ve").
```

```gdscript
# src/people/people_view.gd:288-294
## La altura del suelo que se ve bajo una persona (TerrainFacets), empezando por su última cara.
func _ground(pos: Vector3, st: Pose) -> float:
	if terrain == null: return pos.y
	if terrain.facets == null: return terrain.ground_height(pos.x, pos.z)
	var r := terrain.facets.height_hint(pos.x, pos.z, st.tri)
	st.tri = r[1]
	return terrain.ground_height(pos.x, pos.z) if is_nan(r[0]) else r[0]
```

- **Qué falla (escenario concreto):**
  En la sección "El tiempo" de `docs/ARQUITECTURA.md`, la línea `89` sigue recomendando `TerrainData.get_height` para la altura visual de gente y animales, en contradicción directa con la Regla 12 (`ground_height`, nunca `get_height`) y con la implementación actual en `PeopleView._ground`, `WildlifeView` y `OxenRun` (que usan `ground_height` / `TerrainFacets.height_hint`). Alguien que siga la línea 89 en un nuevo tipo de entidad la dejaría flotando o hundida hasta 5,5 m en laderas.

- **Cómo comprobarlo:**
  Comparar `docs/ARQUITECTURA.md:89` con `docs/ARQUITECTURA.md:26` y `src/people/people_view.gd:289-294`.

---

### [F11-07] `docs/ARQUITECTURA.md:145-161` omite `global_road_tex` y `global_road_map` de la tabla obligatoria de uniformes globales

- **Severidad:** Media
- **Certeza:** Seguro
- **Clase de error:** Doc desactualizado que contradice una regla explícita
- **Archivo y líneas:** `docs/ARQUITECTURA.md:145-161` contra `project.godot` (`[shader_globals]`)

```markdown
<!-- docs/ARQUITECTURA.md:145-161 -->
Declarados en `project.godot` (`[shader_globals]`). Un shader nuevo que necesite el clima los lee con `global uniform`; nadie más que los que figuran en la tabla los escribe.
...
| `global_soil_view` | float | la capa que se pinta: 0 ninguna, 1 fertilidad, 2 agua de pozo | SoilView | terreno, pasto |
```

```ini
# project.godot ([shader_globals])
global_road_tex={
"type": "sampler2D",
"value": ""
}
global_road_map={
"type": "vec2",
"value": Vector2(0.0009765625, 0)
}
```

- **Qué falla (escenario concreto):**
  La regla de `docs/ARQUITECTURA.md:145` exige que todos los uniformes globales de `project.godot` figuren en la tabla con su único escritor autorizado. Al agregarse los caminos pintados en el terreno (`RoadMask` / `RoadsView`, paso 13a), se añadieron `global_road_tex` y `global_road_map` a `project.godot` sin actualizar la tabla de `ARQUITECTURA.md`.

- **Cómo comprobarlo:**
  Comparar las claves bajo `[shader_globals]` en `project.godot` (15 uniformes) contra las filas de la tabla en `docs/ARQUITECTURA.md:147-161` (13 uniformes).

---

### [F11-08] `docs/ALDEANOS.md` (secciones 5.3 y 5.4) conserva reglas y números viejos contradichos por el código actual

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Doc con afirmaciones desactualizadas
- **Archivo y líneas:** `docs/ALDEANOS.md:350-351, 358-359` contra `src/work/sites.gd:38, 79-82`, `src/work/jobs.gd:53-54` y `src/world/climate.gd:81-86`

```markdown
<!-- docs/ALDEANOS.md:350-351, 358-359 -->
- **Los edificios:** la cabaña del leñador (zona de 24 m, tala árboles) y la choza de la recolectora (zona de 30 m, junta bayas), cada uno con 2 puestos y su pila al costado.
- **El cupo:** ... Va el adulto libre más cerca; chicos y ancianos no tienen puesto (`Jobs`).
...
- **La leñera** (F, 3 troncos, 2 puestos de hachero o hachera): sin zona; toma un tronco de la pila más cerca, lo parte en el tajo y deja 3 atados en su pila...
- **La casa:** guarda hasta 8 atados y los quema según el aire de afuera (nada a 15 °C o más; 2,5 por día a 0 °C; hasta 4 con helada fuerte).
```

```gdscript
# src/work/sites.gd:38
		"puestos": 2, "oficio": ["recolector", "recolectora"], "oficios": "recolectores", "zona": 50.0, "cosecha": "bayas",
# src/work/jobs.gd:53-54
static func can_work(p: Person, day: float) -> bool:
	return p.stage(day) in ["adulto", "anciano"]   # los ancianos conservan su oficio (como Farthest Frontier: el usuario, 4-dic)
# src/work/sites.gd:79-81
	"lenera": {"nombre": "leñera", "fem": true, "pide": {"madera": 3}, "trabajo": 40.0, "radio": 2.0, "constructores": 2,
		"puestos": 2, "oficio": ["hachero", "hachera"], "oficios": "hacheros", "zona": 24.0, "cosecha": "arbol",
# src/world/climate.gd:81-86
const BURN_FROM: float = 15.0
const BURN_PER_DEGREE_DAY: float = 1.0 / 12.0   ## atados por día por cada grado bajo BURN_FROM
const BURN_MAX_DAY: float = 2.0                  ## tope por día (con helada fuerte)
```

- **Qué falla (escenario concreto):**
  Cuatro afirmaciones concretas de 5.3 y 5.4 quedaron contradichas por cambios posteriores (5.12, 5.14 y la auditoría del 7-dic), sin nota de reemplazo en esas secciones:
  1. Zona de `recolectora`: doc dice `30 m`; código usa `50.0 m`.
  2. Puestos para ancianos: doc dice `"chicos y ancianos no tienen puesto"`; código (`Jobs.can_work`) incluye `"anciano"`.
  3. `lenera`: doc dice `"sin zona; toma un tronco de la pila más cerca"`; código tiene `"zona": 24.0, "cosecha": "arbol"` (tala y parte en su zona).
  4. Consumo de leña por casa: doc dice `2,5/día` a `0 °C` y hasta `4/día`; código (`Climate.burn_rate`) quema `15 / 12 = 1,25/día` a `0 °C` y tiene tope `BURN_MAX_DAY = 2.0/día`.
  (De modo similar, `docs/ALDEANOS.md:310` dice `"unas 145 raciones"` del naufragio mientras el código en `PeopleBalance.FOODS` entrega `85 + 70 + 50 + 50 = 255` raciones, como se actualizó en 3.11.)

- **Cómo comprobarlo:**
  Comparar las constantes citadas (`Sites.BUILDINGS["recolectora"].zona`, `Jobs.can_work`, `Sites.BUILDINGS["lenera"].zona`, `Climate.BURN_MAX_DAY`, suma de `inicial` en `PeopleBalance.FOODS`) contra `docs/ALDEANOS.md:310, 350-351, 358-359`.

---

### [F11-09] `docs/ALDEANOS.md` (5.53) y `BuildMenu` dicen `"38 edificios"` y candado `"solo para la mina"` cuando hoy hay 40 y candados de `TownHall`

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Doc y comentario `##` desactualizados
- **Archivo y líneas:** `docs/ALDEANOS.md:1677, 1681-1682` y `src/ui/build_menu.gd:4, 56-57` contra `src/ui/build_menu.gd:9-17, 60-61`

```markdown
<!-- docs/ALDEANOS.md:1677, 1681-1682 -->
- 38 edificios en una sola grilla se salían de la pantalla...
- **El candado** (panel 4) solo para lo que de verdad no se puede: la mina, si a ninguna veta de hierro le queda nada (`BuildMenu.locked_why`).
```

```gdscript
# src/ui/build_menu.gd:4, 56-61
## ... 38 edificios en una sola grilla se salieron de la pantalla dos veces.
...
## Por qué NO se puede construir ("" si se puede; puro con los datos): solo lo imposible de verdad, la tarjeta sale con
## el candado (panel 4 de la referencia). Hoy: la mina, si a ninguna veta de hierro le queda nada.
static func locked_why(tipo: String, sites) -> String:
	if sites == null: return ""
	var town: String = sites.build_locked(tipo) if sites.has_method("build_locked") else ""   # el ayuntamiento (8-dic): el nivel, el tope de torres
	if town != "": return town
```

- **Qué falla (escenario concreto):**
  Tras agregarse el ayuntamiento y la torre de vigía (5.57), `BuildMenu.CATEGORIES` tiene **40 edificios** (41 en `Sites.BUILDINGS` contando `"puesto"`), y el motivo principal del candado de `locked_why` dejó de ser "solo la mina" para pasar a ser `sites.build_locked(tipo)` (nivel del ayuntamiento, unicidad del ayuntamiento y tope de torres). El comentario `##` de `locked_why` contradice la primera línea de su propia implementación.

- **Cómo comprobarlo:**
  Contar los elementos de `BuildMenu.CATEGORIES` (`1 + 11 + 9 + 4 + 5 + 6 + 4 = 40`) y leer `BuildMenu.locked_why` líneas `56-61`.

---

### [F11-10] Comentarios `##` y mapas de estructura obsoletos en código vivo (`HouseLevels`, `Needs`, `Barrows`, `ARQUITECTURA.md`)

- **Severidad:** Baja
- **Certeza:** Seguro
- **Clase de error:** Comentarios `##` que contradicen al código
- **Archivo y líneas:**
  - `src/work/house_levels.gd:26-48, 70`
  - `src/people/needs.gd:114-115`
  - `src/work/barrows.gd:4-5, 29`
  - `docs/ARQUITECTURA.md:30-42, 118` y `docs/ALDEANOS.md:242-258`

```gdscript
# src/work/house_levels.gd:26, 32, 38, 44-45, 70
##   - "nivel" (int): el nivel de ahora. Hoy no existe: sería una clave nueva de la obra (`s["nivel"]`
##     ... Hoy nadie lo anota: `Person.meals` guarda las últimas comidas SIN el día.
##     ... Hoy no se anota: hace falta llevar por casa los días sin leña.
##     ... la ropa de lino (el lino ya se siembra) necesita un tejedor que todavía no existe.
##   - "con_zapatos" (int): de esos adultos, cuántos tienen zapatos. Hoy no existen (un zapatero...
const BREAD := "pan"               ## el tipo de comida del pan (todavía no existe: molino y panadería)
```

```gdscript
# src/people/needs.gd:114-115
## El ánimo (0 … 100): sale de las necesidades y de la variedad. Hoy solo se muestra en la
## carta; el trabajo y la lealtad lo usan desde el paso 9.
```

```gdscript
# src/work/barrows.gd:4-5, 13, 29
## ... el depósito y el granero terminados tienen dos cada uno.
const PER_BUILDING := {"deposito": 2, "granero": 2, "almacen": 2}
## Cuántas tiene un edificio (puro): las del depósito y el granero, terminados.
```

```markdown
<!-- docs/ARQUITECTURA.md:38-42, 118 -->
  entities/  aldeanos, animales (después)
  ai/        tareas y decisiones (después)
  cinematics/ inicio y escenas (después)
...
Hoy: `reloj` (Clock), `clima` (WeatherState), `camara` (RtsCamera), `gente` (People...).
```

- **Qué falla (escenario concreto):**
  1. `HouseLevels` tiene un bloque `##` de 25 líneas afirmando que `"nivel"`, `comidas`, `dias_sin_lena_3d`, `tejedor`, `zapatos`, `molino` y `panadería` `"no existen"` ni `"nadie los anota"`, cuando todos están implementados e integrados en `Sites` (`note_meal`, `note_cold`, `house_snapshot`), `Clothing` y `Sites.BUILDINGS`.
  2. `Needs.mood` dice `"Hoy solo se muestra en la carta"` y `"sale de las necesidades y de la variedad"`, cuando `mood_parts` incluye salud, frío, luto, muertos sin enterrar y dormir al raso, y `Mood` lo usa activamente para ralentizar trabajo, frenar llegadas por mar y disparar deserciones.
  3. `Barrows` documenta solo `"depósito y granero"`, omitiendo `"almacen"` que figura en `PER_BUILDING` y `SLOTS` del mismo archivo.
  4. `docs/ARQUITECTURA.md` y `docs/ALDEANOS.md:242-258` listan carpetas y archivos que nunca se crearon (`src/entities/`, `src/ai/`, `src/cinematics/`, `src/people/balance.gd`, `src/work/task_board.gd`, `src/work/steward.gd`) y solo 4 secciones de `SaveFlow` en vez de las 12+ registradas en `main.gd`.

- **Cómo comprobarlo:**
  Leer las líneas citadas en `house_levels.gd`, `needs.gd`, `barrows.gd` y `ARQUITECTURA.md` contra la estructura real de `src/` y `main.gd`.

---

## Afirmaciones concretas comprobadas que SÍ se cumplen (Lo que se revisó y estaba bien)

Se contrastaron contra el código todas las tablas y números recientes de los tres documentos, verificando coincidencia exacta en:

- **`docs/AYUNTAMIENTO.md` (5 niveles del ayuntamiento, torres y mantas):**
  - Los 9 edificios base (`TownHall.BASE`), los costos, requisitos, niveles de casa permitidos (`1/1/2/3/3`), topes de torres (`1/2/3/4/5`) y listas de `desbloquea` de los 5 niveles en `TownHall.LEVELS` (`src/work/town_hall.gd:16-36`) coinciden 1 a 1 con la tabla de `docs/AYUNTAMIENTO.md:60-67`.
  - `"La arquería pasa al nivel 1"`, `"El ayuntamiento no se demuele"`, `"El tope de torres cuenta las terminadas y las obras"` (`Sites.towers_count`), `"Las teclas de un edificio bloqueado no lo prenden"` (`BuildTool.set_active:150-152`) y `"Lo que mata queda para la cabaña del cazador más cerca"` (`PeopleSim._tower_shot:1954-1955`) se cumplen tal cual.
  - Mantas al raso (`CampPlanner.MANTA_RINGS` = `1 + 6 + 11 = 18` por lugar, `Climate.SHELTER_C["carpa"] = 2.0`, lluvia y viento en `Climate.felt:64-66`, `Needs.HOMELESS_MOOD = 10.0`, avisos `Families.waiting_text` y `Stocks.camp_warning` actualizados a `"al raso"`, alarma despertando a quienes duermen al raso): todo verificado y coherente.
- **`docs/ALDEANOS.md` 5.55 (calentarse junto al fuego):** `WARM_ENOUGH = 85.0`, `WARM_TO_GO_OUT = 55.0`, `WARM_HEARTH_MAX = 4.0`, `PeopleSim.warmed_up` y la exención en `PeopleSim._urgent:1537` solo para casa fría o regreso cargado coinciden exactamente.
- **`docs/ALDEANOS.md` 5.37 y 5.39 (comer, tomar y dormir):** `MEAL_FULL = 75.0`, `MEAL_MAX = 3`, `EAT_S = 14.0`, `EAT_MORE_S = 3.5`, `DRINK_FULL = 60.0`, `DRINK_MAX = 2`, `THIRST_PER_HOUR = 3.0`, `SLEEP_AT = 25.0`, `WAKE_REST = 85.0`, `BED_NEAR_M = 45.0`, `GROUND_REST = 0.8` coinciden exactamente en `PeopleBalance`.
- **`docs/ALDEANOS.md` 5.40 y 5.21 (enfermedad):** `DYSENTERY_P = 0.03`, `COLD_CATCH_H = 3.0`, `COLD_P_PER_H = 0.15`, `COLD_DECAY_HEARTH = 4.0`, `COLD_FROM_DAY = 3`, `Sickness.exposed` excluyendo `"casa"` con fuego coinciden exactamente en `src/work/sickness.gd`.
- **`docs/ALDEANOS.md` 5.23, 5.45, 5.46, 5.47, 5.48 y 5.49 (talleres, ahumadero, carbonera, corrales, yacimientos y arquería):** todas las recetas de los 9 talleres, `HouseLevels` (camas `4/6/8`, calor `+0/+2/+4`, despensa `12/16/20`, costos y requisitos), ahumadero (`4 + 2 leña → 4` en `50 s`), carbonera (`12` atados, `12 h`, `6` bolsas, `CHARCOAL_HEAT = 2.0`, ficha `home_firewood`), gallinero/cabras (`6` gallinas `0,5/día`, `4` cabras `0,75/día`, `4 leche + 1 sal → 2 quesos`, comedero `3 días`, hambre `2 días`), yacimientos (`120` piedra, `100` arcilla, `5` vetas de `40–60`, mina `14 m` y `40 s`, horno `2 mineral + 1 carbón → 1 lingote`) y arquería (`18` flechas/tronco, `1 tablón + 1 lino → 1 arco`, `QUIVER = 10`, `BOW_SHOTS = 120`, `SHIPWRECK_GEAR = 2/24`) coinciden con `Sites.BUILDINGS` y sus clases puras.
- **`docs/ALDEANOS.md` 5.16, 5.17, 5.18, 5.19, 5.22, 5.50, 5.51 y 5.52:** constantes de `Families`, `Mourning` (`3/6` días), `Cemetery` (`1,2 × 2,4 m`), `Oxen` (`DRAG_MIN = 6`, `DRAG_LOAD = 8`), `Market` (`24/12/12`, `RADIUS = 30`, `AREA_WAIT = 0,5`), `Marketplace` (`40/25/20/15 %`, `18 h`, `2 d`, `3 d`), `Roads` (`+25/+40/+60 %`, `20/30/50 s`, `0/2/5` piedra, `2,6 m`), `Walls` (`12 m`, `2 m`, `3` troncos/módulo, portón `3 m` y `12` troncos, `800/650` HP) y `Demolition` (`DEMOLISH_SHARE = 0,5`, `DEMOLISH_REFUND = 1,0`) coinciden con el código.
- **`docs/ARQUITECTURA.md` (guardado y ranuras):** `SaveFlow.QUICK_SLOT = "rapido"`, `AUTO_SLOT = "auto"`, y `GameClock.SPEEDS = [0, 1, 2, 3, 5]` (usados en `TopBar` y `DebugPanel`) coinciden con la documentación.
