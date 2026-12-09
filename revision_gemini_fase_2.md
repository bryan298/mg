# Auditoría de código — FASE 2: Los predicados y los cambios de estado

**Estado auditado:** rama `reinicio`, código actual en el árbol de trabajo (con los 10 arreglos de `revision_gemini.md` aplicados; no se repite ninguno).  
**Alcance:** cada uso en todo `src/` de los siete predicados y estados de `Person`: `hidden()`, `resting()`, `out_of_reach()`, `walking`, `fallen`, `carried_by` e `in_cradle`.  
**Modo:** solo lectura (ningún archivo del proyecto fue editado).

### Significado real de cada predicado (`src/people/person.gd:18, 25-26, 65, 149-170`)

| Predicado / Estado | Definición exacta en código | Qué significa |
|---|---|---|
| `in_cradle` | `Families.is_baby(p, day)` (`age < 2.0`) | Bebé en cuna a la puerta de la casa; no camina ni actúa. |
| `hidden()` | `in_cradle` o `st.k in ["dormir", "abrigarse", "refugiarse", "reposar", "paciente"]` sin `suelo: true` ni `raso: true` | **Adentro de un edificio o en cuna:** no se dibuja, no se clickea, no lo alcanzan animales. |
| `out_of_reach()` | `hidden()` o (`not walking` y `st.k == "vigilar"`) | **Fuera del alcance de lobos y jabalíes:** adentro de una casa, en cuna, o arriba de la torre de vigía. El que duerme en manta (`raso`) o en el suelo (`suelo`) **sí** es alcanzable (`false`). |
| `resting()` | `hidden()` o `st.get("raso", false) == true` | **Acostado/descansando en casa o en su manta** (ojo: incluye `refugiarse` con `raso: true`, pero **no** incluye `dormir` con `suelo: true`). |
| `walking` | `true` mientras avanza un `PathWalk` del paso `"ir"` | Caminando activamente (no detenido esperando camino). |
| `fallen` | `>= 0.0` (día+hora de caída) | Tendido malherido desangrándose (`"caido"`). |
| `carried_by` | `>= 0` (id del rescatador) | Caído cargado al hombro de otro aldeano (normalmente también tiene `fallen >= 0.0`). |

---

## Hallazgos de la Fase 2

### 1. `_call_hunters` no revisa `h.hidden()` (ni salud/enfermedad): arranca a un cazador herido de la cama de la curandera o enfermo de su casa para pelear contra lobos

- **Archivo y líneas:** `src/people/people_sim.gd:2132-2141`.
- **Código citado:**
```gdscript
func _call_hunters(wolf: int, victim: Person) -> void:
	if wildlife == null or not wildlife.animals.has(wolf): return
	var wpos: Vector3 = wildlife.animals[wolf].pos
	for h in people.all():
		if h.id == victim.id or h.fallen >= 0.0 or not _is_hunter(h) or h.carry != "" or not Archery.armed(h): continue   # sin arco o sin flechas no sale a defender (7-dic)
		if h.plan.slice(h.step).any(func(x): return x.get("defensa", false) == true): continue
		if Vector2(h.position.x - wpos.x, h.position.z - wpos.z).length() > DEFEND_M: continue
		var plan := Plan.hunt(wolf, h.job, wpos, "defiende a %s del lobo" % victim.name.get_slice(" ", 0))
		plan["defensa"] = true
		_set_plan(h, [plan])
```
- **Qué falla (escenario concreto):**
  Un cazador con arco y flechas fue herido antes, rescatado y acostado en una cama de la curandera (`"paciente"`, `hidden() == true`, `health = 14`, `fallen = -1.0`), o está enfermo haciendo cama (`"reposar"`, `sick != ""`), o calentándose helado (`"abrigarse"`, `WARMTH = 5`). Un lobo ataca a alguien a menos de `DEFEND_M (70 m)`. `_call_hunters` solo filtra `h.fallen >= 0.0` y `h.carry != ""`, así que saca al cazador de la cama de la curandera con 14 de vida y lo manda a enfrentarse a la manada de lobos (`_set_plan`), donde la primera mordida lo vuelve a derribar o lo mata.
- **Estado:** **seguro**.
- **Gravedad:** **alta** (saca de la cama a un cazador moribundo o enfermo y lo manda a morir contra lobos).
- **Clase:** Predicado faltante (`hidden()` / `health` / `sick`).
- **Cómo se comprobaría:** Prueba GUT: cazador armado en `[Plan.patient(hut, 0, 160.0, "...")]` con `health = 15.0` a 30 m de un lobo; llamar `sim._call_hunters(wolf_id, victim)` y verificar que le pisa el plan con `Plan.hunt(..., defensa: true)`.

---

### 2. Caché `folks` por cuadro en `WildlifeRun`: `_think_boar` no filtra muertos del mismo cuadro ni `out_of_reach()`, y `_think_wolf` tampoco re-filtra `out_of_reach()`

- **Archivo y líneas:** `src/work/wildlife_run.gd:102-119`, `src/work/wildlife_run.gd:415-419`, `src/work/wildlife_run.gd:661-669`.
- **Código citado:**

`src/work/wildlife_run.gd:113-119`
```gdscript
func _folks() -> Array:
	var out: Array = []
	var day := float(Clock.day) + Clock.hour / 24.0
	for p in people_sim.people.all():
		if p.out_of_reach() or Families.is_baby(p, day): continue
		out.append(p)
	return out
```

`src/work/wildlife_run.gd:415-419`
```gdscript
	for p in folks:
		if p.fallen >= 0.0 or people_sim.people.get_person(p.id) == null: continue   # el que murió en este mismo cuadro (el revisor)
		if _flat(p.position, a.pos) < see and _flat(p.position, den) <= terr + Wildlife.WOLF_WATCH_M:
			_pack(a, p, "acecha")
			return
```

`src/work/wildlife_run.gd:661-669`
```gdscript
	for p in folks:
		if p.fallen >= 0.0 or p.carried_by >= 0: continue
		var d := _flat(p.position, a.pos)
		if d < Fight.GRUNT_M * reach(p) and d < best and _flat(p.position, den) <= reach_m:
			best = d
			who = p
	if who != null:
		_grunt(a, b, who)
```

- **Qué falla (escenario concreto):**
  `folks` se arma una sola vez por cuadro en `WildlifeRun._process` antes de correr todos los animales y todos sus subpasos de `SimStep.split(dt)`:
  1. Si en el mismo cuadro otro jabalí o lobo mata de golpe a `p` (por ejemplo, lobos rematando al caer, donde `p.fallen` sigue siendo `-1.0` y `people.remove(p.id)` lo saca del registro), `_think_wolf:416` sí lo filtra (`people.get_person(p.id) == null`), pero **`_think_boar:662` no lo filtra**: un jabalí cercano gruñe a un muerto (`_grunt` fija `b.estado = "grune"`, `b.mira = p.id`, suma `stats.grunidos`) hasta el siguiente `THINK_S`.
  2. Si `p` quedó `out_of_reach()` entre subpasos del mismo cuadro (por ejemplo, entró en su casa o subió a la torre), ni `_think_wolf:416` ni `_think_boar:662` vuelven a comprobar `p.out_of_reach()`: el lobo puede disparar `_pack(a, p, "acecha")` -> `wolves_spotted(p)` sobre alguien ya adentro de su casa (ver hallazgo 4).
- **Estado:** **seguro**.
- **Gravedad:** **media** (el jabalí gruñe a muertos del mismo cuadro; los lobos pueden acechar a alguien que ya entró a cubierto en ese cuadro).
- **Clase:** Predicado faltante sobre caché de cuadro.
- **Cómo se comprobaría:** Prueba GUT: con un jabalí en `hoza` y `p` dentro de `GRUNT_M`, llamar a `_think_boar(a, b, [p])` después de `people.remove(p.id)` (con `p.fallen == -1.0`) y comprobar que el jabalí entra en `"grune"` apuntando a `p.id` y suma `stats.grunidos`.

---

### 3. `_send_rescuer` no revisa `q.out_of_reach()`: baja al vigía de arriba de la torre de vigía para ir a rescatar

- **Archivo y líneas:** `src/people/people_sim.gd:2555-2569`.
- **Código citado:**
```gdscript
	for q in people.all():
		if q.id == p.id or q.fallen >= 0.0 or q.in_cradle or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: continue
		if q.health < Decider.REST_BELOW or q.sick != "": continue   # herido él también, o enfermo (12f)
		var st: Dictionary = q.current_step()
		if String(st.get("k", "")) in ["pelear", "rescatar", "acostar", "reposar", "paciente"] or st.get("huye", false) == true or st.get("aleja", false) == true or q.carry == "herido" or q.carry == "cuerpo": continue   # ni al que se aleja del jabalí ni al que lleva un muerto (el revisor)
		if String(st.get("k", "")) == "refugiarse" and not st.has("campana"): continue
...
	if best:
		_rescue_sent[best.id] = now
		interrupt(best)   # también al que duerme: lo despiertan los gritos (el rescate le gana a dormir)
```
- **Qué falla (escenario concreto):**
  Un aldeano cae malherido cerca de la torre de vigía (a menos de `RESCUE_SEND_M = 140 m`). El vigía, que está arriba de la torre (`st.k == "vigilar"`, `out_of_reach() == true`) defendiendo el perímetro con el arco, resulta ser el adulto más cercano. Como `_send_rescuer` no excluye `q.out_of_reach()` (ni `"vigilar"`), lo interrumpe (`interrupt(best)`), lo hace bajar de la torre y en el siguiente `_decide` el `Decider` elige `"rescatar"` (`RESCUE_SCORE = 0.97 > JOB_SCORE = 0.60`), dejando la torre desguarnecida justo cuando hay amenazas cerca.
- **Estado:** **seguro**.
- **Gravedad:** **media** (desarma la defensa de la torre cuando un animal derriba a alguien cerca, al revés de `_alarm` y `_bell_tick` que dejan al vigía arriba).
- **Clase:** Predicado equivocado / faltante (`out_of_reach()`).
- **Cómo se comprobaría:** Prueba GUT: vigía arriba de la torre en paso `"vigilar"` a 15 m de un caído (sin lobos en 20 m); llamar `sim._send_rescuer(fallen_person)` y comprobar que `guard.plan` queda vacío (`interrupt` lo bajó de la torre).

---

### 4. `boar_charge` y `wolves_spotted` no verifican `p.out_of_reach()` (ni `p.fallen >= 0.0` en `wolves_spotted`)

- **Archivo y líneas:** `src/people/people_sim.gd:2058-2066`, `src/people/people_sim.gd:2457-2458`, `src/people/people_sim.gd:2476-2483`.
- **Código citado:**

`src/people/people_sim.gd:2058-2066`
```gdscript
func wolves_spotted(p: Person, den: int) -> void:
	var now := now_hours()
	if now - float(_attack_said.get(den, -100.0)) > 2.0:
		_attack_said[den] = now
		Events.say("¡Lobos! Acechan a %s cerca de su guarida.%s" % [p.name.get_slice(" ", 0), " Tocá la campana." if sites and sites.has_bell() and sites.ringing_bell() < 0 else ""], "danger")
	if not Fight.armed_step(p.current_step()) or p.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: _flee_home(p)
	_alarm(p.position, p.id)
	var wolf := _wolf_after(p.id)
	if wolf >= 0: _call_hunters(wolf, p)
```

`src/people/people_sim.gd:2476-2483`
```gdscript
func boar_charge(p: Person, boar: int) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0 or wildlife == null or not wildlife.animals.has(boar): return
	var a: Dictionary = wildlife.animals[boar]
	_say_boar(int(a.lugar), "¡Un jabalí carga contra %s!" % p.name.get_slice(" ", 0), "danger")   # (sin "tocá la campana": la carga dura segundos)
	if _hunting(p, boar) or String(p.current_step().get("k", "")) == "pelear": return
	if p.carry == "herido" or p.carry.begins_with("presa_"): return
	_boar_flee(p, a)
```

- **Qué falla (escenario concreto):**
  Mientras `boar_grunt:2458` sí exige `not p.out_of_reach()`, ni `boar_charge:2477` ni `wolves_spotted:2058` lo hacen:
  1. Si `wolves_spotted(p, den)` llega para alguien que entró a `"dormir"`, `"abrigarse"` o `"paciente"` en ese mismo cuadro (ver hallazgo 2, `folks` cacheado) o ya cayó (`fallen >= 0.0`), llama a `_flee_home(p)`: `_flee_home` ignora `"refugiarse"`/`"caido"`, pero **sí interrumpe `"dormir"`, `"abrigarse"`, `"reposar"`, `"paciente"` y `"vigilar"`**, sacando al aldeano de la cama o de la torre y disparando `_alarm` y `_call_hunters`.
  2. Si `boar_charge(p, boar)` llega con `p.out_of_reach()` (por ejemplo desde `WildlifeRun.damage` o un cambio de estado en el mismo cuadro), `_boar_flee(p, a)` interrumpe al aldeano aunque ya esté adentro de una casa o arriba de la torre, y emite el aviso falso `"¡Un jabalí carga contra …!"`.
- **Estado:** **seguro**.
- **Gravedad:** **media** (falta de guarda defensiva simétrica con `boar_grunt`; combinable con el caché `folks` del hallazgo 2).
- **Clase:** Predicado faltante (`out_of_reach()`, `fallen`).
- **Cómo se comprobaría:** Prueba GUT: aldeano en `"vigilar"` arriba de la torre (o en `"dormir"` adentro de su casa); llamar `sim.boar_charge(p, boar_id)` y `sim.wolves_spotted(p, den_id)` y comprobar que ambos reemplazan `p.plan` por huida en lugar de ignorar al que está `out_of_reach()`.

---

### 5. Los ciervos se espantan de los caídos (`fallen >= 0.0`) porque `_folks()` y `_think()` no los excluyen

- **Archivo y líneas:** `src/work/wildlife_run.gd:113-119`, `src/work/wildlife_run.gd:144-169`.
- **Código citado:**
```gdscript
func _folks() -> Array:
	var out: Array = []
	var day := float(Clock.day) + Clock.hour / 24.0
	for p in people_sim.people.all():
		if p.out_of_reach() or Families.is_baby(p, day): continue
		out.append(p)
	return out
```
```gdscript
func _think(a: Dictionary, b: Dictionary, folks: Array) -> void:
	var sp: Dictionary = Wildlife.SPECIES[a.especie]
	var who := nearest(a.pos, folks)
	var d: float = who[1]
	var p: Person = who[0]
...
	if p != null and d < float(sp.huye) * reach(p):
		_flee(a, b, p.position)
		return
```
- **Qué falla (escenario concreto):**
  Tanto `_think_wolf:416` como `_think_boar:662` descartan a `p.fallen >= 0.0`, pero `_folks()` no lo hace y `_think()` (ciervos) tampoco. Un aldeano tendido malherido (`fallen >= 0.0`) en el borde de un manchón de ciervos sigue espantando a la manada entera cada `THINK_S` mientras espera rescate.
- **Estado:** **seguro**.
- **Gravedad:** **baja**.
- **Clase:** Predicado faltante (`fallen`).
- **Cómo se comprobaría:** Prueba GUT: ciervo en `"pasta"` a 5 m de un aldeano con `p.fallen = 1.5` (sin otros aldeanos); correr `_step` y verificar que el ciervo pasa a `"huye"`.

---

### 6. `_can_ring` usa `q.resting()` (excluye mantas `raso: true`, pero NO excluye dormir en el suelo `suelo: true`)

- **Archivo y líneas:** `src/people/people_sim.gd:2417-2421`, `src/people/person.gd:169-170`.
- **Código citado:**

`src/people/person.gd:169-170`
```gdscript
func resting() -> bool:
	return hidden() or (step >= 0 and step < plan.size() and plan[step].get("raso", false) == true)
```

`src/people/people_sim.gd:2417-2421`
```gdscript
func _can_ring(q: Person) -> bool:
	if q.fallen >= 0.0 or q.carried_by >= 0 or q.carry == "herido" or q.in_cradle or q.resting() or q.out_of_reach() or q.age(float(Clock.day)) < PeopleBalance.ADULT_AGE: return false
```

- **Qué falla (escenario concreto):**
  Si suena la campana y un adulto duerme en su manta (`raso: true`), `q.resting()` es `true` y `_can_ring` lo saltea; si otro adulto duerme echado en el suelo (`"dormir"` con `suelo: true`), `q.resting()` y `q.out_of_reach()` son ambos **`false`**, así que `_can_ring` sí lo despierta y lo manda a tocar la campana. (Además, en esa misma línea `q.in_cradle` es redundante porque `resting()` y `out_of_reach()` ya llaman a `hidden()`, que incluye `in_cradle`.)
- **Estado:** **seguro**.
- **Gravedad:** **baja**.
- **Clase:** Predicado inconsistente (`resting()` vs `suelo: true`).
- **Cómo se comprobaría:** Prueba GUT: comparar `sim._can_ring(p_manta)` (`dormir`, `raso: true`) → `false`, contra `sim._can_ring(p_suelo)` (`dormir`, `suelo: true`) → `true`.

---

### 7. `_taken_near` usa `o.hidden()` en vez de `o.out_of_reach()` (y no filtra `o.carried_by >= 0`)

- **Archivo y líneas:** `src/people/people_sim.gd:2874-2884`.
- **Código citado:**
```gdscript
func _taken_near(p: Person) -> Array:
	var out: Array = []
	for o in people.all():
		if o == p or o.hidden() or absf(o.position.x - p.position.x) > 40.0 or absf(o.position.z - p.position.z) > 40.0: continue
		var st: Dictionary = o.current_step()
		if st.get("k") == "ir":
			var tg := Plan.target(st)
			out.append(Vector3(tg.x, 0.0, tg.y))
		else:
			out.append(o.position)
	return out
```
- **Qué falla (escenario concreto):**
  El vigía que está arriba de la torre (`out_of_reach() == true`, `hidden() == false`) tiene `o.position` al pie de la escalera en el suelo. `_taken_near` solo descarta `o.hidden()`, así que trata el pie de la escalera como un espacio ocupado en el suelo por alguien que está a 4 m de altura (desplazando innecesariamente a otros aldeanos que buscan `free_spot` cerca de la base de la torre). Lo mismo pasa con un caído cargado al hombro (`carried_by >= 0`), que agrega la misma posición que su rescatador.
- **Estado:** **seguro**.
- **Gravedad:** **baja**.
- **Clase:** Predicado equivocado (`hidden()` en vez de `out_of_reach()`).
- **Cómo se comprobaría:** Prueba GUT: vigía en `"vigilar"` arriba de la torre; llamar `sim._taken_near(otro)` a 5 m de la torre y comprobar que incluye `Watchtower.ladder(tower)` en el array devuelto.

---

### 8. `HealthBars` dibuja la barra del vigía en el suelo (usa `p.hidden()` sin `perched_at()`), y `SiteCard` cuenta peones libres sin excluir `fallen >= 0.0` ni enfermos

- **Archivo y líneas:** `src/people/health_bars.gd:59, 67-72`, `src/ui/site_card.gd:261, 291` (contra `src/people/people_sim.gd:2284`).
- **Código citado:**

`src/people/health_bars.gd:66-72`
```gdscript
	for p in list:
		if not visible_for(p.combat_left, mode) or p.hidden(): continue   # adentro de la carpa, no
		var top: float = p.head_height(day) + ABOVE_HEAD
		var y: float = (terrain.ground_height(p.position.x, p.position.z) if terrain else p.position.y) + top
		_buf[o] = 1.0; _buf[o + 1] = 0.0; _buf[o + 2] = 0.0; _buf[o + 3] = p.position.x
		_buf[o + 4] = 0.0; _buf[o + 5] = 1.0; _buf[o + 6] = 0.0; _buf[o + 7] = y
		_buf[o + 8] = 0.0; _buf[o + 9] = 0.0; _buf[o + 10] = 1.0; _buf[o + 11] = p.position.z
```

`src/ui/site_card.gd:261` y `291`
```gdscript
		var free := people.all().filter(func(p): return p.job < 0 and p.stage(day) != "nino" and not p.in_cradle).size()
```

`src/people/people_sim.gd:2284`
```gdscript
		if p.job < 0 and p.stage(day) != "nino" and not p.in_cradle and p.sick == "" and p.fallen < 0.0: free += 1
```

- **Qué falla (escenario concreto):**
  1. Con `F3` en modo "siempre" (o si un vigía subió herido en combate), `HealthBars` lo muestra (`not p.hidden()`), pero coloca la barra en `p.position` (el suelo vacío al pie de la escalera) en vez de usar `p.perched_at()` como ya hacen `VillagerCard` y `SiteCard`. Además, para un caído al hombro (`carried_by >= 0`), la barra se dibuja a altura de persona de pie en vez de sobre el hombro del rescatador.
  2. Si los únicos peones sin puesto están caídos (`fallen >= 0.0`) o enfermos (`sick != ""`), `PeopleSim._check_stalled` avisa que no hay peones libres para construir/demoler, pero `SiteCard` los cuenta igual en `free` y oculta el aviso de la ficha.
- **Estado:** **seguro**.
- **Gravedad:** **baja**.
- **Clase:** Predicado incompleto / ficha que contradice al aviso / resto sin `perched_at()`.
- **Cómo se comprobaría:** Prueba GUT: (a) vigía en `"vigilar"` con `HealthBars.mode = 2` -> `y` de la barra queda a ~2 m del suelo y no a ~6 m (`Watchtower.top.y + head_height`); (b) único peón libre con `p.fallen = 2.0` -> `SiteCard` calcula `free == 1` mientras `_check_stalled` calcula `free == 0`.

---

## Tabla completa de cada uso de los predicados en `src/`

*(Se listan todos los usos de `hidden()`, `resting()`, `out_of_reach()`, `walking`, `fallen`, `carried_by` e `in_cradle` sobre `Person` en todo `src/`. Se excluyen `BarrowLook.resting()` en `barrow_look.gd:55` y `OxenRun.walking()`/`b.walking` en `oxen_run.gd`/`oxen_view.gd`, que son estados de carretillas y bueyes.)*

| Archivo:línea | Predicado usado | ¿Corresponde? | Cuál debería usar y por qué |
|---|---|---|---|
| `src/people/person.gd:149-153` | Definición `hidden()` | Sí | Adentro de edificio o en cuna (`in_cradle`); excluye `suelo` y `raso`. |
| `src/people/person.gd:156-157` | Definición `out_of_reach()` (`hidden()`, `walking`) | Sí | Adentro o arriba de la torre (`not walking` y `"vigilar"`). |
| `src/people/person.gd:161-165` | `perched_at()` (`walking`) | Sí | Posición elevada en torre solo quieto arriba (`not walking`). |
| `src/people/person.gd:169-170` | Definición `resting()` (`hidden()`) | Atención | Incluye `raso: true` (incluso `"refugiarse"` en manta), pero NO `suelo: true`; ver `people_sim.gd:2418`. |
| `src/people/person.gd:177, 232, 245` | `fallen`, `carried_by` (save/load) | Sí | Persistencia de estado. |
| `src/people/people.gd:172` | `p.in_cradle = true` | Sí | Inicialización inmediata del recién nacido. |
| `src/people/needs.gd:33, 35` | parámetro `walking` | Sí | Factor `WALK_NEED_FACTOR` al caminar (si no está `sleeping`). |
| `src/people/decider.gd:555` | `not p.in_cradle` (rescate) | Sí (redundante con `age >= ADULT_AGE`) | Correcto; un bebé nunca tiene edad >= 16. |
| `src/people/decider.gd:571` | `not p.in_cradle` (`reposar`) | Sí | Bebés no deciden acostarse por herida. |
| `src/people/decider.gd:578` | `not p.in_cradle` (abrigo) | Sí (redundante con `age >= 3.0`) | Correcto. |
| `src/people/decider.gd:594` | `not p.in_cradle` (ropa/zapatos) | Sí (redundante con `age >= ADULT_AGE`) | Correcto. |
| `src/people/decider.gd:606` | `not p.in_cradle` (`curarse`) | Sí | Bebés en cuna no van a la mesa de la curandera. |
| `src/people/decider.gd:615` | `not p.in_cradle` (`tumba`) | Sí | Bebés no visitan tumbas. |
| `src/people/decider.gd:632` | `not p.in_cradle` (enfermo `guardar_cama`) | Sí | Bebés en cuna no cambian de plan por enfermedad. |
| `src/people/people_sim.gd:298, 305, 306` | `p.walking` (`_walk_only`) | Sí (como flag de caminata) | El flag es el correcto; el bug de `_walk_only` es de LOD/tiempo (Fase 1, hallazgo 1). |
| `src/people/people_sim.gd:328` | `p.walking = false` (`_hits_wall`) | Sí | Detiene caminata al chocar con muro. |
| `src/people/people_sim.gd:343-350` | `p.in_cradle`, `p.walking = false` (`think`) | Sí | Recalcula `in_cradle` y fija estado del bebé (ver Fase 1, hallazgo 11.1 al cumplir 2 años). |
| `src/people/people_sim.gd:354` | `p.fallen >= 0.0` (`think`) | Sí | Caído solo ejecuta `_bleed(p, dt)`. |
| `src/people/people_sim.gd:366` | `p.resting()` (`think` -> `sleeping`) | Sí | Descansa como dormido adentro, en manta (`raso`) o en suelo (`"dormir"`). |
| `src/people/people_sim.gd:368` | `p.walking` (`Needs.tick`) | Sí | Aplica desgaste extra caminando. |
| `src/people/people_sim.gd:423-424` | `p.walking` (`_run` `"ir"`) | Sí | Actualiza flag de caminata. |
| `src/people/people_sim.gd:1144, 1147` | `who.fallen`, `who.carried_by` (`"rescatar"`) | Sí | Solo levanta a un caído que nadie lleva ya. |
| `src/people/people_sim.gd:1156, 1163-1164` | `who.carried_by`, `who.fallen` (`"acostar"`) | Sí | Suelta al rescatado y limpia `fallen` y `carried_by`. |
| `src/people/people_sim.gd:1569` | `p.walking = false` (`_next`) | Sí | Al pasar de paso deja de caminar. |
| `src/people/people_sim.gd:1766` | `q.fallen >= 0.0` (`_healer_huts`) | Sí | Curandera caída no puede atender (y `health < REST_BELOW` ya descarta heridas graves). |
| `src/people/people_sim.gd:1821` | `q.walking` (`_patients_of`) | Sí | No atiende a un paciente que todavía camina hacia el asiento. |
| `src/people/people_sim.gd:1916, 1994, 2033` | `p.walking = false` (`_hunt`, `_set_plan`) | Sí | Detiene caminata al apuntar o cambiar plan. |
| `src/people/people_sim.gd:2038` | `p.fallen >= 0.0` (`wolf_bite`) | Sí (caller ya revisa `out_of_reach()`) | Conviene reforzar también `p.out_of_reach()` por defensa en profundidad. |
| `src/people/people_sim.gd:2058-2066` | *(ninguno en `wolves_spotted`)* | **No (Hallazgo 4)** | **Debería usar `p.out_of_reach()` y `p.fallen >= 0.0`:** si `folks` quedó desactualizado en el mismo cuadro, no debe sacar de cama/torre ni alarmar por alguien a cubierto. |
| `src/people/people_sim.gd:2125` | `q.fallen >= 0.0`, `q.out_of_reach()`, `q.in_cradle` (`_alarm`) | Sí | Exacto: despierta a durmientes en manta/suelo y respeta casa y torre (`in_cradle` redundante con `out_of_reach()`). |
| `src/people/people_sim.gd:2136` | `h.fallen >= 0.0` (`_call_hunters`) | **No (Hallazgo 1)** | **Debería sumar `h.hidden()` (y `h.health < Decider.REST_BELOW or h.sick != ""`):** hoy arranca cazadores de la cama de la curandera (`"paciente"`) o enfermos/helados en casa. |
| `src/people/people_sim.gd:2197` | `q.out_of_reach()`, `q.fallen`, `q.carried_by`, `q.in_cradle` (`_bell_tick`) | Sí | Exacto: deja arriba al vigía, adentro a los refugiados/en casa, y mete a los de mantas/suelo (`in_cradle` redundante). |
| `src/people/people_sim.gd:2241` | `not p.in_cradle` (`_sickness_tick`) | Sí | Bebés no se resfrían (`age >= 3.0` también los excluye). |
| `src/people/people_sim.gd:2284` | `not p.in_cradle`, `p.fallen < 0.0` (`_check_stalled`) | Sí | Peones libres reales (adultos sanos y de pie). |
| `src/people/people_sim.gd:2400` | `q.in_cradle` (`_coatless`) | Sí | Bebés en cuna no cuentan para reparto de abrigos. |
| `src/people/people_sim.gd:2418` | `q.fallen`, `q.carried_by`, `q.in_cradle`, `q.resting()`, `q.out_of_reach()` (`_can_ring`) | **Parcial (Hallazgo 6)** | **`q.resting()` excluye `raso: true` pero NO `suelo: true`:** inconsistente entre dormir en manta y dormir en el suelo (`in_cradle` redundante). |
| `src/people/people_sim.gd:2458` | `p.fallen >= 0.0`, `p.out_of_reach()` (`boar_grunt`) | Sí | Exacto: el que duerme al raso oye el gruñido; el de la torre o adentro de casa no. |
| `src/people/people_sim.gd:2477` | `p.fallen >= 0.0` (`boar_charge`) | **No (Hallazgo 4)** | **Debería sumar `p.out_of_reach()`:** simétrico con `boar_grunt`; hoy si llega con `p` adentro o en torre lo hace huir igual. |
| `src/people/people_sim.gd:2486` | `p.fallen >= 0.0` (`boar_gore`) | Sí (caller ya revisa `out_of_reach()`) | Conviene reforzar `p.out_of_reach()` por defensa en profundidad. |
| `src/people/people_sim.gd:2530` | `p.fallen = ...` (`fall`) | Sí | Marca al aldeano como caído. |
| `src/people/people_sim.gd:2556` | `q.fallen >= 0.0`, `q.in_cradle` (`_send_rescuer`) | **No (Hallazgo 3)** | **Debería excluir `q.out_of_reach()` (o `"vigilar"`):** hoy baja al vigía de arriba de la torre para rescatar. (Despertar al que duerme en casa sí es intencional según el comentario de la línea 2569, así que debe excluir `"vigilar"` específicamente si quiere seguir despertando a durmientes en casa.) |
| `src/people/people_sim.gd:2609` | `q.fallen >= 0.0 and q.carried_by < 0` (`fallen_people`) | Sí | Caídos en el suelo que todavía nadie lleva. |
| `src/people/people_sim.gd:2614, 2616-2618` | `p.walking = false`, `p.carried_by` (`_bleed`) | Sí | Si el rescatador soltó o murió, limpia `carried_by`. |
| `src/people/people_sim.gd:2694, 2697-2699` | `carried_by` (`restore_hunts`) | Sí | Reconcilia rescatador y rescatado al cargar. |
| `src/people/people_sim.gd:2813` | `not p.hidden() or p.in_cradle` (`_movable`) | Sí | Quien está adentro de su casa no se muda hasta salir; el de la manta (`_home_of.is_empty()`) y el bebé sí. |
| `src/people/people_sim.gd:2823` | `not p.hidden()` (`shelter_of`) | Sí (el bug es línea 2826-2828, Fase 1 #8) | Distingue afuera vs adentro después de tratar `"paciente"` y `raso: true`. |
| `src/people/people_sim.gd:2843` | `p.walking` (`felt_of`) | Sí | Caminando suma `ACTIVE_C`. |
| `src/people/people_sim.gd:2877` | `o.hidden()` (`_taken_near`) | **No (Hallazgo 7)** | **Debería usar `o.out_of_reach() or o.carried_by >= 0`:** el vigía está 4 m arriba (no en el suelo al pie de la escalera) y el herido al hombro no ocupa un segundo sitio en el suelo. |
| `src/people/people_sim.gd:2898, 2904` | `not p.hidden()` (`_rethink_idle`, `_back_to_work`) | Sí | Solo interrumpe planes `["ir", "esperar"]` de gente afuera. |
| `src/people/people_sim.gd:2931` | `p.hidden()` (`forget_sites`) | Sí | Detecta a cualquiera oculto adentro de una obra demolida; al vigía arriba ya lo atrapa `SITE_KEYS` (`"obra"`) en la línea 2936. |
| `src/people/people_sim.gd:3023, 3047-3048` | `p.walking = false`, `q.carried_by` (`_drop`) | Sí | Limpieza al interrumpir/morir. |
| `src/people/people_sim.gd:3334, 3339` | `p.walking` (`is_walking`, `heading`) | Sí | Consultas de estado de caminata. |
| `src/people/people_sim.gd:3451` | `p.in_cradle` (`_cradles_now`) | Sí | Recalcula cunas al cargar o cambiar la lista de gente. |
| `src/work/wildlife_run.gd:117` | `p.out_of_reach()` (`_folks`) | **Parcial (Hallazgo 5)** | Correcto para visibilidad de animales, pero debería filtrar también `p.fallen >= 0.0` (o hacerlo en `_think` de ciervos) para que los ciervos no huyan de un caído. (`Families.is_baby` redundante con `out_of_reach()`.) |
| `src/work/wildlife_run.gd:385` | `p.out_of_reach()`, `p.fallen >= 0.0` (`_think_wolf` acecha/ataca) | Sí | El lobo suelta a quien entró a casa, subió a la torre o cayó. |
| `src/work/wildlife_run.gd:416` | `p.fallen >= 0.0` (`_think_wolf` busca presa) | **Parcial (Hallazgo 2)** | **Debería re-verificar `p.out_of_reach()`** porque `folks` se cachea al inicio del cuadro. |
| `src/work/wildlife_run.gd:458` | `p.fallen >= 0.0`, `p.out_of_reach()` (`_bite_step`) | Sí | No muerde a caídos, ni adentro de casa ni arriba de la torre. |
| `src/work/wildlife_run.gd:621` | `p.out_of_reach()`, `p.fallen >= 0.0` (`_think_boar` carga) | Sí | El jabalí suelta a quien entró a casa, subió a la torre o cayó. |
| `src/work/wildlife_run.gd:628` | `p.walking` (`_think_boar` anticipación de carga) | Sí | Predice posición solo si `p` está caminando. |
| `src/work/wildlife_run.gd:641` | `p.out_of_reach()`, `p.fallen >= 0.0` (`_think_boar` gruñe) | Sí | Deja de gruñir si `p` se metió a cubierto o cayó. |
| `src/work/wildlife_run.gd:662` | `p.fallen >= 0.0`, `p.carried_by >= 0` (`_think_boar` busca blanco) | **No (Hallazgo 2)** | **Debería sumar `people_sim.people.get_person(p.id) == null or p.out_of_reach()`** (igual que `_think_wolf:416`, más `out_of_reach()` por el caché de cuadro). |
| `src/work/wildlife_run.gd:724` | `p.fallen >= 0.0`, `p.out_of_reach()` (`_tusk_step`) | Sí | Arreglado tras `revision_gemini.md`: no embiste a caídos ni adentro ni en torre. |
| `src/people/people_view.gd:218, 236` | `p.walking`, `p.in_cradle`, `p.hidden()` | Sí | Oculta solo bebés en cuna y gente adentro de edificios; el de la manta y el vigía se dibujan. |
| `src/people/people_view.gd:299, 301` | `p.fallen`, `p.walking` | Sí | Tendido si cayó o si duerme/reposa en suelo o manta. |
| `src/people/people_view.gd:313` | `p.carried_by` (`_fallen_transform`) | Sí | Dibuja al caído sobre el hombro de su rescatador. |
| `src/people/people_view.gd:570` | `not p.walking` (`_show_hunter`) | Sí | Arco y carcaj visibles arriba de la torre (`vigilar`). |
| `src/people/people_view.gd:1405, 1409` | `not p.walking` (`_shiver`, pose) | Sí | Tiritar y pose de trabajo solo cuando no camina. |
| `src/people/people_view.gd:1603, 1611, 1614` | `p.walking` (carretilla) | Sí | Empuje y giro de rueda solo caminando. |
| `src/people/health_bars.gd:59, 67` | `p.hidden()` | **Parcial (Hallazgo 8)** | Ocultar con `p.hidden()` es correcto, pero debe usar `p.perched_at()` para ubicar la barra del vigía arriba (y no en el suelo). |
| `src/people/cold_fx.gd:31, 36` | `p.hidden()`, `p.walking` | Sí | Solo dibuja aliento a los visibles afuera (nota visual menor: en tendidos `fallen`/manta la altura usa `+1.45` vertical sobre el nodo acostado). |
| `src/world/cradles_view.gd:38` | `p.in_cradle` | Sí | Muestra la cuna en la puerta de las casas con bebé. |
| `src/world/felling_view.gd:93, 179, 211` | `p.walking` | Sí | Solo sacude/achica/tala el nodo quien está quieto trabajando. |
| `src/ui/top_bar.gd:149` | `p.in_cradle` (`village_parts`) | Sí | Excluye bebés del desglose de ánimo de la aldea (coherente con `Mood.village`). |
| `src/ui/villager_card.gd:101, 117` | `p.hidden()` | Sí | Oculta selección y aro solo para gente adentro; usa `perched_at()` para el vigía. |
| `src/ui/villager_card.gd:177` | `p.fallen >= 0.0` | Sí | Muestra horas restantes si está tendido desangrándose. |
| `src/ui/site_card.gd:261, 291` | `not p.in_cradle` | **No (Hallazgo 8)** | **Debería sumar `and p.sick == "" and p.fallen < 0.0`** para coincidir con `PeopleSim._check_stalled:2284`. |
| `src/main/main.gd:856` | `p.in_cradle` (`_check_enclosure`) | Sí | Bebés en cuna no se chequean por encierro aparte de su casa. |

---

## Lo que se revisó en la Fase 2 y estaba bien

- **Separación `hidden()` vs `out_of_reach()` en combate directo:** `_bite_step` (`wildlife_run.gd:458`), `_tusk_step` (`wildlife_run.gd:724`), `_think_wolf` en `acecha`/`ataca` (`385`), `_think_boar` en `carga`/`grune` (`621, 641`), `_alarm` (`people_sim.gd:2125`), `_bell_tick` (`people_sim.gd:2197`) y `boar_grunt` (`people_sim.gd:2458`) usan `out_of_reach()` de forma coherente: el que duerme en manta o suelo es visto y despertado, el que está adentro de una casa o arriba de la torre no es tocado ni bajado por alarma/campana.
- **Renderizado y selección:** `PeopleView` (`236, 299, 301, 313, 570`), `VillagerCard` (`101-119`), `CradlesView` (`38`) y `FellingView` (`93, 179, 211`) distinguen bien `in_cradle`, `hidden()`, `fallen`, `carried_by`, `walking` y `perched_at()`.
- **Rescate y carga al hombro:** `"rescatar"`, `"acostar"`, `_bleed`, `fallen_people`, `restore_hunts` y `_drop` mantienen sincronizados `fallen`, `carried_by` y `p.carry == "herido"`.
