# Auditoría de Salmar — FASE 13: Los puntajes del aldeano, cruzados

- **Árbol auditado:** rama `gemini/arreglos-fases-7-10` con los cambios sin commitear del árbol de trabajo actual (`src/people/decider.gd`, `src/people/people_balance.gd`, `src/people/needs.gd`, `src/people/people_sim.gd`, `src/world/climate.gd`, `src/work/healing.gd`, `src/people/burials.gd`, `src/people/mourning.gd`, `src/work/jobs.gd`, `docs/POR_MEDIR.md`, `docs/ALDEANOS.md`).
- **Cálculo en motor real:** todos los puntajes y ganadores de este informe fueron ejecutados con Godot 4.7.2 (`Godot --headless --path . --audio-driver Dummy -s /tmp/puntajes.gd`, fuera del repo, eliminado al terminar).
- **Referencias verificadas en Godot:**
  - `Decider.firewood_score(3.0, -3.0)` = **`0.5575`** (redondeado `0.56`).
  - `Decider.JOB_IDLE_SCORE` (esperar en el puesto) = **`0.4200`**.
  - Constantes clave: `JOB_SCORE = 0.60`, `BUILD_SCORE = 0.57` (+`0.03` prioridad = `0.60`), `HAUL_SCORE = 0.56` (+`0.03` = `0.59`), `HARVEST_SCORE = 0.55` (+`0.03` = `0.58`), `ROAD_SCORE = 0.54` (+`0.04` = `0.58`), `Burials` = `0.52..0.605`, `Mourning.VISIT_SCORE = 0.62`, `pantry_score(0)` = `0.62`, `water_score(0)` = `0.62`, `WEAR_SCORE = 0.50` (`WEAR_SCORE_COLD = 0.65`), `firewood_score(0, -3)` = `0.67`, `Healing.SCORE = 0.74` (`0.81` sin cama de curandera), `REST_SCORE = 0.80`, `sleep_score` = `0.95`, `RESCUE_SCORE = 0.97`, `FREEZING_SCORE = 1.40..1.50` (solo con `warms_there == true` y `calor < 15`).

---

## 1. Tabla de quién le gana a quién (calculada en Godot)

Condiciones base del escenario (salvo lo indicado en cada fila): adulto sano de 28 años, `hour = 10.0` (fuera de hora de comida y atardecer), choza propia a 15 m con 4 atados de leña, agua y despensa llenas, puesto en un molino con grano disponible, curandera a 30 m, pozo a 8 m, pilas con comida a 5–7 m. Cuando una tarea depende de otro factor (caído a 20 m, peón con cadáver y obra prioritaria, despensa vacía, etc.) se indica en la fila.

| Situación | Ganador (`_best`) | `comer` | `beber` | `abrigarse` | `dormir` | `rescatar` | `reposar` | `curarse` | `abastecer` | `oficio` / trabajo | Otros (`despensa`/`agua`/`plaza`/`guardar_cama`/`campamento`) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **1. Hambre a 20** (10 h, 15 °C, oficio) | **`comer`** | **0.886** | 0.00 | 0.00 | 0.00 | — | — | — | 0.40 | 0.60 (`oficio`) | `campamento=0.40` |
| **1b. Hambre a 20** (peón + caído + despensa/agua vacías) | **`comer`** | **0.886** | 0.00 | 0.00 | 0.00 | 0.876* | — | — | 0.40 | 0.605 (`enterrar`), 0.59 (`acarrear`) | `despensa=0.62`, `agua=0.62` |
| **2. Sed a 15** (10 h, 15 °C, oficio) | **`beber`** | 0.00 | **1.080** | 0.00 | 0.00 | — | — | — | 0.40 | 0.60 (`oficio`) | `campamento=0.40` |
| **2b. Sed a 15** (peón + caído + despensa/agua vacías) | **`beber`** | 0.00 | **1.080** | 0.00 | 0.00 | 0.970 | — | — | 0.40 | 0.605 (`enterrar`), 0.59 (`acarrear`) | `despensa=0.62`, `agua=0.62` |
| **3a. Frío: calor 25, invierno −3 °C** (casa 4 leña) | **`abrigarse`** | 0.00 | 0.00 | **0.656** | 0.00 | — | — | — | 0.52 | 0.60 (`oficio`) | `campamento=0.40` |
| **3b. Frío: calor 25, −3 °C** (casa 0 leña, sin abrigo) | **`abastecer`** | 0.00 | 0.00 | 0.656 | 0.00 | — | — | — | **0.706** | 0.60 (`oficio`) | `vestirse=0.65`, `despensa=0.62`, `agua=0.62` |
| **4. Cansancio: descanso 15** (10 h, 15 °C, peón) | **`dormir`** | 0.00 | 0.00 | 0.00 | **0.950** | — | — | — | 0.40 | 0.605 (`enterrar`), 0.59 (`acarrear`) | `campamento=0.40` |
| **5a. Herido: salud 30** (con cama en curandera) | **`reposar`** | 0.00 | 0.00 | 0.00 | 0.00 | — | **0.800** | 0.740 | 0.40 | 0.60 (`oficio`) | `campamento=0.40` |
| **5b. Herido: salud 30** (sin cama en curandera) | **`curarse`** | 0.00 | 0.00 | 0.00 | 0.00 | — | 0.800 | **0.810** | 0.40 | 0.60 (`oficio`) | `campamento=0.40` |
| **6a. Enfermo: resfrío** (10 h, 15 °C) | **`curarse`** | 0.00 | 0.00 | 0.00 | 0.00 | — | — | **0.740** | 0.00 | — | `guardar_cama=0.60`, `campamento=0.40` |
| **6b. Enfermo: resfrío** (−3 °C, casa 0 leña, calor 25) | **`curarse`** | 0.00 | 0.00 | 0.656 | 0.00 | — | — | **0.740** | 0.706 | — | `guardar_cama=0.60`, `campamento=0.40` |
| **7. De noche (22 h)** (15 °C, lleno, oficio) | **`oficio`** | 0.00 | 0.00 | 0.00 | 0.00 | — | — | — | 0.40 | **0.60** (`oficio`) | `campamento=0.40` |
| **7b. Atardecer (18 h)** (15 °C, lleno, oficio) | **`plaza`** | 0.00 | 0.00 | 0.00 | 0.00 | — | — | — | 0.40 | 0.42 (`oficio`×0.7) | **`plaza=0.45`** (`0.59` sociable), `camp=0.40` |
| **8a. Lobos cerca** (10 h, `danger=true`, hambre 20, caído) | **`comer`** | **0.886** | 0.00 | 0.00 | 0.00 | 0.00 | — | — | 0.40 | 0.60 (`oficio`†) | `campamento=0.40` (`rescatar` bloqueado por `wolf_near`) |
| **8b. Lobos cerca** (22 h, `danger=true`, lleno, peón) | **`abastecer`** | 0.00 | 0.00 | 0.00 | 0.00 | — | — | — | **0.40**‡ | 0.00 (obras/entierro vetados) | `campamento=0.40` (empate azar) |
| **9a. Invierno −3 °C, casa 0 leña, calor 25** | **`abastecer`** | 0.00 | 0.00 | 0.656 | 0.00 | — | — | — | **0.706** | 0.60 (`oficio`) | `campamento=0.40` (`warms_there=false`) |
| **9b. Invierno −3 °C, casa 0 leña, calor 10** | **`abastecer`** | 0.00 | 0.00 | 0.863 | 0.00 | — | — | — | **0.913** | 0.60 (`oficio`) | `campamento=0.40` (`warms_there=false`) |
| **9c. Invierno +4 °C, casa 0 leña, calor 10** | **`abrigarse`** | 0.00 | 0.00 | **1.433** | 0.00 | — | — | — | 0.670 | 0.60 (`oficio`) | `campamento=0.40` (`warms_there=true`) |
| **10. Un caído cerca** (20 m, sin lobos, lleno) | **`rescatar`** | 0.00 | 0.00 | 0.00 | 0.00 | **0.970** | — | — | 0.40 | 0.60 (`oficio`) | `campamento=0.40` |

*\*En 1b, `strong_need_score` rebajó `rescatar` de `0.97` a `0.886 - 0.01 = 0.876`.*
*†En 8a, `oficio` del molino (`craft_try`) no comprueba `_dangerous`, así que sigue ofreciendo `0.60` incluso con `danger=true` en todas las pilas (ver Camino D1).*
*‡En 8b, `abastecer` tampoco comprueba `_dangerous` sobre `fuel_pile`.*

### Curvas exactas de necesidades (sin redondear, calculadas en Godot)

| Valor `v` | `eat_score(10h)` | `eat_score(12h)` | `drink_score(10h)` | `drink_score(18h)` | `warm_score(warms=true)` | `warm_score(warms=false)` |
|---:|---:|---:|---:|---:|---:|---:|
| `0.0` | `1.0500` | `1.3500` | `1.0800` | `1.3800` | `1.5000` | `1.0000` |
| `5.0` | `1.0500` | `1.3500` | `1.0800` | `1.3800` | `1.4667` | `0.9313` |
| `10.0` | `1.0500` | `1.3500` | `1.0800` | `1.3800` | `1.4333` | `0.8625` |
| `15.0` | `0.9682` | `1.2682` | `1.0800` | `1.3800` | `0.7937` | `0.7937` |
| `16.0` | `0.9518` | `1.2518` | `1.0636` | `1.3636` | `0.7800` | `0.7800` |
| `20.0` | `0.8864` | `1.1864` | `0.9982` | `1.2982` | `0.7250` | `0.7250` |
| `24.9` | `0.8062` | `1.1062` | `0.9180` | `1.2180` | `0.6576` | `0.6576` |
| `25.0` | `0.8045` | `1.1045` | `0.9164` | `1.2164` | `0.6562` | `0.6562` |
| `29.0` | `0.7391` | `1.0391` | `0.8509` | `1.1509` | `0.6013` | `0.6013` |
| `30.0` | `0.7227` | `1.0227` | `0.8345` | `1.1345` | `0.5875` | `0.5875` |
| `33.0` | `0.6736` | `0.9736` | `0.7855` | `1.0855` | `0.5463` | `0.5463` |
| `35.0` | `0.6409` | `0.9409` | `0.7527` | `1.0527` | `0.5188` | `0.5188` |
| `37.5` | `0.6000` | `0.9000` | `0.7118` | `1.0118` | `0.4844` | `0.4844` |
| `40.0` | `0.5591` | `0.8591` | `0.6709` | `0.9709` | `0.0000` | `0.0000` |

---

## 2. Inversiones encontradas (Pregunta 2)

### H13-01. Helado (`calor = 10`, `< FREEZING`) en invierno (`−3 °C`) con casa sin leña: `rescatar` (`0.97`) y `dormir` (`0.95`) le ganan a buscar leña (`0.91`) y a abrigarse (`0.86`), congelándolo dormido o afuera

- **Archivo y líneas:** `src/people/decider.gd:455-456, 647-650, 1437-1449, 1517-1520` y `src/people/people_sim.gd:1585-1596`
- **Código citado:**
  ```gdscript
  # src/people/decider.gd:455-456
  if have <= 0.0 and air < PeopleBalance.HOME_COLD_C and not warms_there(air, home, ctx.get("weather", {}), p.traits):
      scores["abastecer"] = wood_first_score(a, float(scores.abrigarse))

  # src/people/decider.gd:1440-1449
  var v := 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55
  if warms and w < PeopleBalance.FREEZING: v = PeopleBalance.FREEZING_SCORE + 0.1 * (1.0 - w / PeopleBalance.FREEZING)
  return v

  static func strong_need_score(p: Person, scores: Dictionary) -> float:
      var v := 0.0
      if Needs.value(p, Needs.SATIETY) < PeopleBalance.URGENT: v = maxf(v, float(scores.get("comer", 0.0)))
      if Needs.value(p, Needs.THIRST) < PeopleBalance.URGENT: v = maxf(v, float(scores.get("beber", 0.0)))
      return v

  # src/people/decider.gd:1517-1520
  static func wakes(p: Person, food: bool, water: bool) -> bool:
      if water and Needs.value(p, Needs.THIRST) < PeopleBalance.WAKE_THIRST: return true
      if food and Needs.value(p, Needs.SATIETY) < PeopleBalance.WAKE_THIRST: return true
      return rested(p)
  ```
- **Qué falla (escenario concreto con números):** En invierno a `−3 °C` (o `−8 °C`) con la casa sin leña (`lena = 0`), `warms_there` es `false` (`casa_fria` suma `+9 °C`, insuficiente frente a `COMFORT_LOW = 12 °C`). Con `calor = 10` (`< FREEZING = 15`):
  - `abrigarse` da **`0.8625`** (no recibe `FREEZING_SCORE` porque `warms == false`);
  - `abastecer` da `wood_first_score(0.67, 0.8625)` = **`0.9125`**;
  - si el aldeano está cansado (`descanso = 20`), **`dormir` da `0.9500`** y **le gana a `abastecer` (`0.9125`)** en todo el rango `calor ∈ (7.3, 40)` (confirmado en Godot: `INV-4d`);
  - si hay un caído a menos de 180 m, **`rescatar` da `0.9700`** y **le gana a `abastecer` (`0.9125`)** en todo el rango `calor ∈ (5.8, 40)` (confirmado en Godot: `INV-4c`).
  - **Efecto mortal al elegir `dormir`:** entra a dormir en su casa sin leña (`felt_of`: `−3 + 9 + 4 = 10 °C < 12 °C`, baja calor `−1.8/h`; a `−8 °C`, `−6.3/h`). Como `Decider.wakes` no mira `WARMTH` y `_urgent` (`people_sim.gd:1585`) exige `warms_there == true`, **nadie lo despierta y muere congelado en la cama con 30 atados de leña en las pilas**. Al elegir `rescatar`, tampoco lo corta el frío por la misma condición `warms_there == true` y muere afuera cargando al caído.
- **Certeza:** Seguro (reproducido en `/tmp/puntajes.gd`: `INV-4c`, `INV-4d`, y causa/efecto citados en `decider.gd` y `people_sim.gd`).
- **Gravedad:** Alta (mata gente de frío con leña en las pilas).
- **Clase de error:** Puntajes cruzados / Espera sin salida.
- **Cómo se comprobaría:** Prueba GUT con adulto en invierno (`air = -5.0`), choza con `lena = 0`, pila de leña a 10 m, `calor = 10`, `descanso = 20`: hoy `Decider.choose` elige `"dormir"` (`0.95 > 0.91`) y corriendo `sim.step` pierde vida hasta morir sin levantarse a buscar leña.

---

### H13-02. `curarse` (`0.81`) y `reposar` (`0.80`) quedan fuera del tope `strong_need_score` y le ganan a `comer` con hambre fuerte (`< URGENT`) o justo en `25.0`

- **Archivo y líneas:** `src/people/decider.gd:579, 617-619, 647-650`
- **Código citado:**
  ```gdscript
  # src/people/decider.gd:579, 617-619
  if p.health < REST_BELOW and not p.in_cradle and Needs.heal_per_hour(p, true) > 0.0: scores["reposar"] = REST_SCORE
  ...
  		if not care_site.is_empty():
  			scores["curarse"] = Healing.SCORE
  			if scores.has("reposar") and (ctx.get("care_bed", func(_x): return []).call(from) as Array).is_empty(): scores["curarse"] = REST_SCORE + 0.01

  # src/people/decider.gd:647-650
  	var strong := strong_need_score(p, scores)
  	if strong > 0.0:
  		for k in ["abastecer", "rescatar", "dormir"]:
  			if scores.has(k) and float(scores[k]) >= strong: scores[k] = strong - 0.01
  ```
- **Qué falla (escenario concreto con números):**
  1. Con `saciedad = 24.9` (`< URGENT = 25.0`), herido (`health = 30`) y las camas de la curandera ocupadas (`care_bed == []`): `comer` vale **`0.8062`** y `curarse` vale **`0.8100`** (`REST_SCORE + 0.01`). Como `"curarse"` no está en la lista de la línea 649, **`curarse` gana** (confirmado en Godot: `INV-1b`) y manda al herido hasta `Healing.REACH_M = 260 m` a esperar hasta `90 s` (`4.5 h`) en la mesa — un plan en `URGENT_KEEP` que el hambre nunca corta (ver H13-07).
  2. Justo en el borde `saciedad = 25.0` (`strong_need_score == 0.0`), `comer` vale **`0.8045`**, por debajo de `rescatar` (**`0.97`**), `dormir` (**`0.95`**) y `curarse` sin cama (**`0.81`**); con `hidratacion = 25.0`, `beber` vale **`0.9164`**, por debajo de `rescatar` (**`0.97`**) y `dormir` (**`0.95`**) (confirmados en Godot: `INV-2a..2d`). Con `saciedad = 25.5`, `reposar` (**`0.8000`**) ya le gana a `comer` (**`0.7964`**), y con `saciedad = 29.0`, `curarse` (**`0.7400`**) le gana a `comer` (**`0.7391`**). Si luego camina 180 m a rescatar o 260 m a la curandera, entra en `URGENT_KEEP` y baja a `0` sin poder cortarse.
- **Certeza:** Seguro (reproducido en `/tmp/puntajes.gd`: `INV-1b`, `INV-2a..2d`, `INV-3a`, `INV-3b`).
- **Gravedad:** Media (en `saciedad < 25` con `curarse = 0.81`, manda a esperar en `URGENT_KEEP` con hambre urgente; en `25.0`, inicia viajes largos protegidos justo antes de cruzar `URGENT`).
- **Clase de error:** Puntajes cruzados.
- **Cómo se comprobaría:** Prueba GUT con herido (`health = 30`, `wounded = true`, `care_bed = []`) y `saciedad = 24.9` a las 10 h: comprobar que `Decider.choose` elija `"comer"` (hoy elige `"curarse"`, plan `"va a que le curen la herida"`).

---

### H13-03. Con frío real en invierno (`calor` entre `16` y `30`, ya tiritando), tareas que no calientan (`curarse`, `tumba`, `despensa`, `agua`, `enterrar`, `oficio`) le ganan a `abrigarse`

- **Archivo y líneas:** `src/people/decider.gd:35, 44, 579, 617, 631, 1375-1382, 1437-1442` y `src/people/burials.gd:19`
- **Código citado:**
  ```gdscript
  # src/people/decider.gd:1437-1442
  static func warm_score(p: Person, warms: bool = true) -> float:
      var w := Needs.value(p, Needs.WARMTH)
      if w >= PeopleBalance.FIND_WARMTH: return 0.0
      var v := 0.45 + (PeopleBalance.FIND_WARMTH - w) / PeopleBalance.FIND_WARMTH * 0.55
      if warms and w < PeopleBalance.FREEZING: v = PeopleBalance.FREEZING_SCORE + 0.1 * (1.0 - w / PeopleBalance.FREEZING)
      return v
  ```
- **Qué falla (escenario concreto con números):** En invierno a `−3 °C` (donde afuera el calor cae `−13.5/h` quieto y `−11.7/h` caminando), el comentario de `decider.gd:1429` dice *"Con 30 de calor ya le gana a su puesto (0,6)"*, pero en `w = 30.0`, `warm_score(30.0) = 0.45 + 10/40 × 0.55` = **`0.5875` < `0.60`** (`oficio`, `guardar_cama`, `construir` prioritaria)! Además, por debajo de `COLD = 30.0` (ya tiritando, caminando al 85 % y sin curarse):
  - `calor = 29.0` (`abrigarse = 0.6013`): le ganan **`tumba` (`0.62`)**, **`despensa` vacía (`0.62`)**, **`agua` vacía (`0.62`)** y **`enterrar` (`0.605`)** (`INV-4f`, `INV-4g`).
  - `calor = 25.0` (`abrigarse = 0.6562`): le ganan **`curarse` (`0.74`)** —incluso a un enfermo con `casa 0 leña` a `−3 °C` (`6b`: `curarse = 0.74 > abastecer = 0.706 > abrigarse = 0.656`), sacándolo hasta 260 m afuera en `−3 °C`— y **`reposar` (`0.80` desde `calor = 30.1`)**.
  - `calor = 16.0` (`abrigarse = 0.7800`, a 1 punto de helarse): le ganan **`rescatar` (`0.97`)** y **`dormir` (`0.95`)** (`INV-4a`, `INV-4b`). Si sale a rescatar, 5 segundos después cae bajo `15`, `_urgent` corta el rescate y deja al caído tirado en la nieve.
- **Certeza:** Seguro (reproducido en `/tmp/puntajes.gd`: `6b`, `INV-4a`, `INV-4b`, `INV-4f`, `INV-4g`, `INV-4h`, `INV-4j`).
- **Gravedad:** Media (contradice el comentario de `warm_score` en `calor = 30`, manda a visitar tumbas, enterrar o caminar a la curandera a `−3 °C` tiritando, y provoca rescates abortados a `calor = 16`).
- **Clase de error:** Puntajes cruzados / Doc que contradice al código.
- **Cómo se comprobaría:** Prueba GUT verificando que con `calor = 30.0` a `−3 °C`, `abrigarse` le gana a `oficio` (`0.60`), y con `calor = 25.0` a `−3 °C`, `abrigarse` le gana a `tumba`, `enterrar`, `despensa`, `agua` y `curarse`.

---

### H13-04. Con `saciedad` entre `33` y `38` (fuera de hora de comida), `oficio` (`0.60`), `despensa`/`agua`/`tumba` (`0.62`), `vestirse` (`0.65`) y `abastecer` (`0.67`) le ganan a `comer` y arrancan viajes largos

- **Archivo y líneas:** `src/people/decider.gd:35, 49, 443, 1365-1382, 1478-1484`
- **Código citado:**
  ```gdscript
  # src/people/decider.gd:1478-1484
  static func eat_score(p: Person, hour: float) -> float:
      var s := Needs.value(p, Needs.SATIETY)
      var start := 65.0 + (10.0 if "gloton" in p.traits else 0.0)
      var v := 0.0
      if s < start: v = 0.15 + 0.9 * clampf((start - s) / (start - 10.0), 0.0, 1.0)
      if s < start + 15.0 and is_meal_hour(hour): v += 0.3
      return v
  ```
- **Qué falla (escenario concreto con números):** Fuera de `MEAL_HOURS`:
  - `saciedad = 38.0` → `eat_score = 0.5918` < `oficio` (`0.60`) y `enterrar` (`0.605`) (`INV-3e`);
  - `saciedad = 36.0` → `eat_score = 0.6245` (y en `36.5` → `0.6164` < `despensa`/`agua`/`tumba` = `0.62`);
  - `saciedad = 34.0` → `eat_score = 0.6573` < `abastecer` en invierno sin leña (`0.67`).
  Por sí solo, diferir comer hasta `37.5` en tareas cortables (`oficio`) solo hace que se corte más tarde; el problema se vuelve peligroso cuando el que gana es un plan **protegido** que no se corta (`abastecer`, `despensa`, `agua` vía `_bringing_home`, o `enterrar` vía `URGENT_KEEP`, ver H13-06 y H13-07): el aldeano sale con `saciedad = 34` a buscar leña a 180 m (12 h ida y vuelta, pierde `~54` de saciedad) y llega en `0` sin poder cortarse.
- **Certeza:** Seguro (números comprobados en `/tmp/puntajes.gd`: `INV-3e` y tabla de curvas).
- **Gravedad:** Baja por sí sola; **Alta** en combinación con H13-06 / H13-07.
- **Clase de error:** Puntajes cruzados.
- **Cómo se comprobaría:** Ver H13-06 y H13-07 (el arreglo de fondo es no blindar la ida vacía de `_bringing_home` ni `enterrar`).

---

### H13-05. `Decider.ranked()` miente en `d.why[0]` cuando dos opciones redondean al mismo `0.01`, mostrando un ganador distinto al de `Decider._best()`

- **Archivo y líneas:** `src/people/decider.gd:651, 1256, 1639-1643, 1697-1709` y `src/people/people_sim.gd:1745-1746`
- **Código citado:**
  ```gdscript
  # src/people/decider.gd:1639-1643
  static func ranked(scores: Dictionary) -> Array:
      var out: Array = []
      for k in scores: out.append([k, snappedf(float(scores[k]), 0.01)])
      out.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[0] < b[0]))
      return out

  # src/people/decider.gd:1697-1709
  static func _best(scores: Dictionary, rng: RandomNumberGenerator) -> String:
      ...
          if v > top + 0.0001:
              top = v
              tied = [k]
  ```
- **Qué falla (escenario concreto con números):** `ranked()` redondea primero a `0.01` y luego ordena desempatando alfabéticamente; `_best()` elige con precisión `0.0001` sin redondear. Confirmado en 4 casos reales de `/tmp/puntajes.gd`:
  - `INV-1b` (`sac=24.9` + herido sin cama): `curarse = 0.8100 > comer = 0.8062` → `plan` es **`"va a que le curen la herida"`**, pero `d.why[0]` devuelve **`["comer", 0.81]`**!
  - `INV-3a` (`sac=25.5` + herido): `reposar = 0.8000 > comer = 0.7964` → `plan` es **`"va a la choza de la curandera"`**, pero `d.why[0]` devuelve **`["comer", 0.80]`**!
  - `INV-3b` (`sac=29.0` + herido): `curarse = 0.7400 > comer = 0.7391` → `plan` es **`"va a que le curen la herida"`**, pero `d.why[0]` devuelve **`["comer", 0.74]`**!
  - `INV-3c` (`sac=33.0` + casa 0 leña a `−3 °C`): `comer = 0.6736 > abastecer = 0.6700` → `plan` es **`"va a comer a su choza"`**, pero `d.why[0]` devuelve **`["abastecer", 0.67]`** (y encima `people_sim.gd:1746` suma falsamente `stats["errands"] += 1` mirando `d.why[0][0]`!).
- **Certeza:** Seguro (reproducido en 4 casos de `/tmp/puntajes.gd`).
- **Gravedad:** Baja (miente la carta del aldeano y falsea `stats["errands"]` y pruebas que leen `d.why[0][0]`).
- **Clase de error:** Ficha o texto que miente.
- **Cómo se comprobaría:** Prueba GUT llamando `Decider.choose` con `saciedad = 33.0`, `air = -3.0`, casa sin leña (`comer = 0.6736`, `abastecer = 0.6700`): afirmar que `d.why[0][0]` coincide con el plan generado (`"comer"`), no `"abastecer"`.

---

## 3. Planes que no se cortan cuando aparece algo que mata (Pregunta 3)

### H13-06. `_bringing_home(p)` blinda contra el hambre y la sed toda la IDA vacía de `abastecer`, `despensa` y `agua` (incluida leña sin tope de distancia en invierno)

- **Archivo y líneas:** `src/people/people_sim.gd:1595, 1605, 1685-1691` y `src/people/decider.gd:440-443`
- **Código citado:**
  ```gdscript
  # src/people/people_sim.gd:1605 y 1685-1691
  if _starving(p) and not _keeps(p) and not _bringing_home(p) and not _hunt_to_finish(p) and now_hours() - float(_urgent_cut.get(p.id, -99.0)) >= 1.0:
      _urgent_cut[p.id] = now_hours()
      return true
  ...
  func _bringing_home(p: Person) -> bool:
      var mine := int(_home_of(p).get("id", -1))
      if mine < 0: return false
      for i in range(p.step, p.plan.size()):
          var st: Dictionary = p.plan[i]
          if st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine: return true
      return false

  # src/people/decider.gd:440-443
  wood_pile = fuel_pile(stocks, from if air < PeopleBalance.HOME_COLD_C else Sites.door_of(home))
  if wood_pile >= 0 and air >= PeopleBalance.HOME_COLD_C and Vector2(stocks.piles[wood_pile].uso.x - Sites.door_of(home).x, stocks.piles[wood_pile].uso.z - Sites.door_of(home).z).length() > PeopleBalance.HOME_STOCK_M: wood_pile = -1
  ```
- **Qué falla (escenario concreto):** Para el corte por **frío** (`people_sim.gd:1595`, arreglo `5.55`), se corrigió que ir a buscar a una pila lejana con las manos vacías no quede blindado si la casa ya tiene fuego (`((_fuel_trip(st) and Sites.heat_of(...) <= 0.0) or p.carry != "")`). Para el corte por **hambre o sed**, en cambio, `_bringing_home(p)` sigue devolviendo `true` desde el paso 0 (`ir` a la pila, con `p.carry == ""`).
  - Un aldeano en invierno (`air = -3 °C`) con `saciedad = 34` elige `abastecer` (`0.67 > comer 0.657`) hacia una pila de leña a 180 m (no hay límite `HOME_STOCK_M` con frío).
  - Ida + vuelta = 360 m = **12 h de caminata** (`×1.3` gasto: pierde **54.6** de saciedad y **46.8** de hidratación).
  - A las 2 horas baja de `URGENT (25)` y luego a `0`, pero `_bringing_home(p)` es `true` durante las 12 horas y `_urgent` **no lo corta ni siquiera cuando todavía va vacío hacia la pila** (aunque pase al lado de una pila de comida o del pozo!).
- **Certeza:** Seguro (causa en `decider.gd:443` y `people_sim.gd:1685-1691`, efecto directo en `people_sim.gd:1605`).
- **Gravedad:** Alta (puede matar de hambre o sed yendo a buscar leña/comida/agua para casa).
- **Clase de error:** Puntajes cruzados / Espera sin salida.
- **Cómo se comprobaría:** Prueba GUT con aldeano en invierno (`air = -3 °C`), plan de `abastecer` en paso 0 (`p.carry == ""`, pila a 180 m) y `saciedad = 10` (o `hidratacion = 10`): verificar que `sim._urgent(p)` devuelve `true` mientras todavía no cargó la leña (hoy devuelve `false`).

---

### H13-07. Planes en `URGENT_KEEP` (`curarse`, `levantar`/`enterrar`, `rescatar`/`acostar`, `abrigarse` con `spent < 50 s`) impiden comer o beber incluso con saciedad o hidratación en `0`

- **Archivo y líneas:** `src/people/people_sim.gd:1482-1491, 1512-1518, 1605, 1627-1633, 1696-1697` y `src/work/healing.gd:24-25`
- **Código citado:**
  ```gdscript
  # src/people/people_sim.gd:1512-1518
  func warmed_up(p: Person, spent: float, cap: float) -> bool:
      var warmth := Needs.value(p, Needs.WARMTH)
      if warmth >= PeopleBalance.WARM_ENOUGH: return true
      if spent < cap: return false
      if not _by_own_fire(p) or spent >= cap * PeopleBalance.WARM_HEARTH_MAX: return true
      if _needs_outside(p): return warmth >= PeopleBalance.WARM_TO_GO_OUT
      return false

  # src/people/people_sim.gd:1696-1697
  const URGENT_KEEP := ["comer", "beber", "despensa", "dormir", "abrigarse", "reposar", "paciente", "curarse", "curar", "rescatar", "acostar", "caido",
      "pelear", "refugiarse", "tocar_campana", "levantar", "enterrar"]
  ```
- **Qué falla (escenarios concretos):**
  1. **`abrigarse` + `warmed_up` (`spent < 50 s`):** La regla `5.55` dice *"con sed o hambre fuertes y nada adentro, sale cuando tiene calor para ir y volver (`WARM_TO_GO_OUT = 55`)"*. Pero `warmed_up` exige primero `spent >= cap` (`50 s` = **2.5 horas de juego**) en la línea 1515 ANTES de comprobar `_needs_outside(p)` en la línea 1517. Si un aldeano con `hidratacion = 0` entra a su casa con fuego (`warmth_rate = +12/h`) con `calor = 35` y llega a `55` en ~1.7 h (`33 s`), o entra a una casa fría con `calor = 50`, queda encerrado hasta completar las 2.5 h perdiendo `4 HP/h` por sed porque `"abrigarse"` está en `URGENT_KEEP`.
  2. **`curarse` (`WAIT_S = 90 s`, `REACH_M = 260 m`):** A diferencia de `"reposar"` y `"paciente"` (que sí tienen salida por hambre/sed en `people_sim.gd:1611-1619`), `"curarse"` está en `URGENT_KEEP` sin ninguna salida por hambre ni sed en `_run` (`people_sim.gd:1192-1201`). Si un herido o enfermo camina hasta 260 m (hasta 8.7 h) y espera sentado hasta 90 s (`4.5 h`) en la mesa (p. ej. si la curandera está comiendo o durmiendo), puede bajar a `0` de hambre o sed y perder vida hasta morir sentado.
  3. **`levantar` / `enterrar`:** Un peón que empieza a caminar hacia un cadáver a 150 m (con las manos vacías, `p.carry == ""`) nunca puede ser cortado por hambre ni sed porque `"levantar"` y `"enterrar"` están en `URGENT_KEEP` desde el paso 0 (`_keeps` recorre `p.step .. p.plan.size()`).
  4. **`rescatar` / `acostar`:** Un rescate a `180 m` empezado con `saciedad = 25.0` (donde `rescatar = 0.97 > comer = 0.8045`, ver H13-02) dura `6 h` de ida + `~12 h` de vuelta cargado a mitad de paso: el rescatador llega a `saciedad = 0` mucho antes de llegar y `_urgent` no lo corta ni siquiera en la ida vacía antes de levantar al caído.
- **Certeza:** Seguro (todas las condiciones citadas en `people_sim.gd` y `healing.gd`).
- **Gravedad:** Alta (`abrigarse` contradice `5.55` y quita vida por sed/hambre esperando `50 s`; `curarse`, `levantar` y `rescatar` en ida vacía bloquean comer/beber en `0`).
- **Clase de error:** Espera sin salida / Puntajes cruzados.
- **Cómo se comprobaría:**
  - Prueba GUT para `warmed_up`: `calor = 60` (`>= WARM_TO_GO_OUT`), `hidratacion = 5`, casa con fuego y agua `0`, `spent = 10.0`: hoy `warmed_up` devuelve `false`.
  - Prueba GUT para `"curarse"`: enfermo esperando en mesa con `hidratacion = 5` y pozo disponible: hoy `sim._urgent(p)` devuelve `false` durante los 90 s completos.

---

### H13-08. El corte por frío (`_urgent:1585`) interrumpe `"comer"` y `"beber"`, y el cooldown de 1 hora de `_urgent_cut` se comparte entre sed y hambre

- **Archivo y líneas:** `src/people/people_sim.gd:1585-1596, 1605-1607, 1617-1618`
- **Código citado:**
  ```gdscript
  # src/people/people_sim.gd:1585-1596
  if Needs.value(p, Needs.WARMTH) < PeopleBalance.FREEZING and tent_of(p) != Vector3.INF and Decider.warms_there(air_c, _home_of(p), _weather, p.traits):
      var warming := false
      var mine := int(_home_of(p).get("id", -1))
      for st in p.plan:
          if st.get("k") in ["abrigarse", "dormir"] and st.get("suelo", false) != true: warming = true
          elif st.get("k") == "guardar" and SaveGame.whole(st, "casa", -2) == mine and ((_fuel_trip(st) and Sites.heat_of(_home_of(p)) <= 0.0) or p.carry != ""): warming = true
      if not warming: return true

  # src/people/people_sim.gd:1605-1607
  if _starving(p) and not _keeps(p) and not _bringing_home(p) and not _hunt_to_finish(p) and now_hours() - float(_urgent_cut.get(p.id, -99.0)) >= 1.0:
      _urgent_cut[p.id] = now_hours()
      return true
  ```
- **Qué falla (escenario concreto):**
  1. Cuando un aldeano con despensa vacía sale en invierno (`−10 °C`) hacia una pila de comida a 100 m y su `calor` baja de `15` antes de llegar, la línea 1596 **corta `"comer"`** (incluso si ya tenía la comida en la mano y le faltaban 5 m para sentarse a comer!) y lo manda de vuelta a su casa a `"abrigarse"`. Si al salir con `WARM_TO_GO_OUT = 55` tampoco le alcanza para recorrer 100 m a `−10 °C` (`3.3 h × −17/h = −56` de calor), entra en un ciclo infinito `casa → mitad de camino → corte por frío → casa` hasta morir de hambre o sed (ver Camino D2 de Delfina).
  2. `_urgent_cut[p.id]` guarda una sola marca de tiempo para hambre Y sed juntas: si `_urgent` cortó un trabajo por **sed** (`hidratacion = 24`) cuando `saciedad = 26`, y tras beber (5 s después) vuelve a un trabajo y `saciedad` cruza `< 25`, `_urgent` no puede cortarlo durante una hora entera de juego (`~30 m` de caminata).
- **Certeza:** Seguro (líneas citadas en `people_sim.gd`).
- **Gravedad:** Alta (el primer punto es un bucle directo de muerte por hambre/sed en invierno con despensa vacía y pilas lejos).
- **Clase de error:** Puntajes cruzados / Bucle de decisión.
- **Cómo se comprobaría:** Prueba GUT con aldeano en choza con fuego y despensa `0/12`, pila de comida a 100 m, `air_c = -10.0`, `calor = 55`, `saciedad = 10`: correr `sim.step` y verificar si logra comer o si `_urgent` lo devuelve a `"abrigarse"` antes de llegar a la pila.

---

## 4. El caso de Delfina (semilla 1234, día 56 — Pregunta 4)

Hechos registrados en `docs/POR_MEDIR.md:17-20`:
> *"Murió de hambre el día 56 con la despensa 0/12 y 1945 raciones en las pilas, y su último paso era el del molinero ('va a buscar grano para moler'). La que nació el día 19 tenía unos 6 años y no podía tener puesto (`Jobs.assign` se lo saca): ver si es otra Delfina (llegada) o una falla. En la medición del mercado, su madre Marina murió igual en la misma choza 11."*

### Aclaración sobre la edad (6 años vs. puesto de molinero)

- `Jobs.can_work` (`src/work/jobs.gd:53-54`) exige `p.stage(day) in ["adulto", "anciano"]`, `Jobs.assign` (`jobs.gd:74-76`) le quita `p.job` a cualquiera que no cumpla `can_work`, y `Decider.is_laborer` (`decider.gd:1288-1289`) excluye `"nino"`. Por código, una niña de 6 años **no puede** recibir el paso `"va a buscar grano para moler"`. Como `PeopleBalance.NAMES_F` (`people_balance.gd:51-55`) solo tiene 20 nombres de mujer (como ya confirmó el devlog de Fase 1), la Delfina molinera del día 56 tenía que ser otra Delfina adulta (llegada en bote o sobreviviente).

### Todos los caminos posibles en el código actual por los que un molinero en choza 11 muere de hambre con 1945 raciones en las pilas

1. **Camino D1 — Asimetría de vetos (`pile_ok`): `food_pile` salta las pilas vetadas y deja `comer = 0.0`, mientras `craft_try` del molino las ignora y gana con `"va a buscar grano para moler"` (`Seguro`, reproducido en Godot en `CASO: DELFINA-2`)**
   - **Causa:** Cuando el camino a una pila de comida no llega (4 intentos fallidos), `_far_step` (`src/people/people_sim.gd:506-507`) veta esa pila para la persona durante 1 hora: `_veto_for(p.id, "p%d" % SaveGame.whole(st, "pila", -1))`.
   - **Efecto en `Decider.food_pile` (`src/people/decider.gd:1677`):**
     ```gdscript
     if ok.is_valid() and not bool(ok.call(i)): continue
     ```
     Si las pilas con comida libre quedaron vetadas para Delfina, `usable_foods` y `nearest_food` devuelven vacío → `food = ""` → `scores["comer"] = 0.0` (aun con `saciedad = 0.0` y 1945 raciones en las pilas!).
   - **Efecto en `Decider.craft_try` (`src/people/decider.gd:1329`):**
     ```gdscript
     var src_far := stocks.pile_of(String(rc.de), job_site.pos, int(job_site.id)) if Crafts.needs_input(rc) and stocks else -1
     ```
     `craft_try` **NO consulta `pile_ok` (ni `_dangerous`)**. Si la choza 11 está a `> HOME_STOCK_M (70 m)` de las pilas (o cubierta por un mercado sin stock), `despensa` no entra y **`scores["oficio"] = 0.60` GANA** con el plan exacto: **`"va a buscar grano para moler"`**. (Y si la choza está a `≤ 70 m`, `pantry_pile` en `decider.gd:471,481` también ignora `pile_ok` y manda a `"despensa"`, que es un viaje protegido por `_bringing_home`.)

2. **Camino D2 — Invierno (día 56 = último día de invierno) + choza 11 con despensa `0/12` + corte de `"comer"` por frío (`Seguro`, causa y efecto citados)**
   - `GameClock.season_of(56)` (`src/core/clock.gd:83-84`) devuelve **`3` (Invierno)**.
   - Si la choza 11 está a `> HOME_STOCK_M (70 m)` de las pilas de comida (`decider.gd:477`), sus residentes **nunca llenan la despensa** (`0/12`, coincidiendo con que **dos residentes distintos de la misma choza 11** —Marina y Delfina— murieron con despensa vacía).
   - Al salir en invierno a buscar comida a una pila lejana (o al volver de moler), si el aire está muy frío (`−5` a `−11 °C`, fin de invierno) y su `calor` cae bajo `FREEZING (15)`:
     - `_urgent` (`people_sim.gd:1585-1596`) **corta `"comer"`** (que no figura en `warming`) y la devuelve a choza 11;
     - `abrigarse` (`1.40..1.50`) le gana a `comer` (`1.05` aun con `saciedad = 0`, `INV-5a`);
     - adentro, `_eat_drink_inside` no encuentra comida (`0/12`), `warmed_up` (`people_sim.gd:1515`) la retiene `50 s` (`2.5 h`) y la suelta con `WARM_TO_GO_OUT = 55`;
     - si la pila de comida queda a más de ~90–100 m con helada fuerte, vuelve a caer bajo `15` antes de llegar y repite el ciclo hasta morir de hambre.

3. **Camino D3 — `oficio` (`0.60`) le gana a `comer` hasta `saciedad = 37.5` + cooldown compartido de 1 h en `_urgent_cut` (`Seguro`, causa y efecto citados)**
   - Con `saciedad = 38` fuera de hora de comida (`eat_score = 0.5918 < JOB_SCORE = 0.60`), Delfina decide `"oficio"` (`"va a buscar grano para moler"`).
   - Si `_urgent_cut[p.id]` (`people_sim.gd:1605`) se disparó hace menos de 1 hora (p. ej. por un corte previo de sed o por un intento fallido de comida), `_urgent` no vuelve a interrumpir el viaje de molino durante 1 hora entera de juego (`now_hours() - _urgent_cut < 1.0`). Si además el camino al grano está atascado en `PathQueue` (`people_sim.gd:526`) o choca con obstáculos/muros, la saciedad cae a `0` en ese paso.

4. **Camino D4 — Comida en `Stocks.total()` que no tiene `free_of(i) > 0` (`Sospecha` para 1945 raciones, pero hueco real de diseño)**
   - `Stocks.total()` (`src/people/stocks.gd:336-340`) suma `p.n` bruto (incluyendo lo reservado, el `piso` de recetas como los 4 jarros de leche y pilas cerradas con resto), mientras `Decider.food_pile` (`decider.gd:1676`) exige `stocks.free_of(i) > 0`. Con 1945 raciones es muy improbable que las 1945 estén reservadas, salvo si casi todas estuvieran en pilas cerradas o en `loose` (aunque `total()` no suma `loose`).

5. **Camino D5 — Causa histórica de la medición del 8-dic (antes de Fase 1 y `5.55`, ya corregida parcialmente)**
   - La corrida registrada en `docs/POR_MEDIR.md:8-10` se ejecutó **antes** de Fase 1 (`SALMAR_DEVLOG.md:4509`: caminar a `> 90 m` de la cámara no aplicaba necesidades en `_walk_only`) y **antes** de `5.55` (`warmed_up` salía a los 50 s con calor 20–30). Sin embargo, los caminos **D1, D2 y D3** siguen presentes en el código actual.

---

## Lo que revisaste y estaba bien

- **Tope `strong_need_score` para `abastecer`, `rescatar` y `dormir` (`src/people/decider.gd:647-650`):** con `saciedad < 25` o `hidratacion < 25`, los tres quedan rebajados a `strong - 0.01` (verificado en Godot: `1b` y `2b`).
- **Manta al raso sin abrigo (`src/people/decider.gd:1454-1463`):** verificado en Godot entre `−11 °C` y `+7.9 °C` (`warms = false`, `helps = false` → `shelter_score = 0.0`); los sin casa no dejan de construir su choza para helarse sobre la manta.
- **Guardia de `wood_first_score` (`src/people/decider.gd:455-456`):** solo sube `abastecer` sobre `abrigarse` cuando la casa fría NO calienta (`air < 3 °C` sin rasgos); a `+4..+7.9 °C`, donde `casa_fria` sí calienta (`warms_there = true`), no infla `abastecer` por encima de comer o tomar (`INV-5c`).
- **Prioridad de agua cercana con sed fuerte (`WATER_FIRST_M = 15 m`, `src/people/decider.gd:125-131`):** con sed `< 25` y comida más de 15 m más lejos que el agua, `beber` pasa a `comer + 0.01`.
- **`PeopleSim._keeps` (`src/people/people_sim.gd:1627-1633`):** revisa solo los pasos que quedan (`p.step .. size`) y excluye correctamente `"despensa"` de casas ajenas (el reparto del mercader se corta con hambre o sed).
- **`PeopleSim._hunt_to_finish` (`src/people/people_sim.gd:1662-1681`):** calcula la distancia restante a la mesa + `BUTCHER_S` y solo protege la presa si saciedad e hidratación quedan `>= Hunting.KEEP_CARRYING_TO (8.0)`.
- **Salidas de cama y refugio por hambre/sed (`src/people/people_sim.gd:1079, 1095, 1611-1619`):** `"reposar"`, `"paciente"` y `"refugiarse"` (salvo con lobo acechando) sí permiten levantarse/salir con hambre o sed urgentes.
- **Edades y puestos (`src/work/jobs.gd:53-54, 74-76`):** `Jobs.assign` y `Decider.is_laborer` impiden coherentemente que niños menores de 16 años reciban o ejecuten puestos de oficio.
