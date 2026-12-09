# Revisión de código — commit `e4bd538` (rama `reinicio`)

**Alcance revisado:** ayuntamiento de 5 niveles (`src/work/town_hall.gd` y su integración en `Sites`, `BuildTool`, `Toolbar`, `SiteCard`, `SitesView`, `Main`), torre de vigía (`src/work/watchtower.gd` y su integración en `Decider`, `PeopleSim`, `PeopleView`, `WildlifeRun`, `Jobs`, `SiteCard`, `VillagerCard`) y campamento sin carpas / mantas al raso (`CampPlanner`, `CampView`, `PeopleSim`, `Person`, `Climate`, `Decider`, `Main`).

Todos los hallazgos de abajo son **seguros** (comprobados directamente sobre el código y los assets actuales; no se incluyeron sospechas sin prueba en código). No se modificó ningún archivo del proyecto.

---

## Hallazgos seguros

### 1. Vigía entra en bucle infinito al marcar la torre de vigía para demoler

**Ubicación y código:**

`src/people/people_sim.gd:629-633`
```gdscript
		"vigilar":   # la torre de vigía (8-dic, Watchtower): arriba, mira alrededor y le tira al lobo o al jabalí que entre en su alcance
			var tower: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if tower.is_empty() or String(tower.estado) != "lista" or Sites.demolishing(tower):
				_next(p)
				return t
```

`src/work/jobs.gd:22-25`
```gdscript
static func workplaces(sites: Sites) -> Array:
	var out: Array = []
	for s in sites.sites:
		if s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0: out.append(s)
```

`src/people/people_sim.gd:2816-2819`
```gdscript
func job_site(p: Person) -> Dictionary:
	if p.job < 0 or sites == null: return {}
	var s := sites.get_site(p.job)
	return s if not s.is_empty() and s.estado == "lista" and int(Sites.BUILDINGS[s.tipo].get("puestos", 0)) > 0 else {}
```

`src/people/decider.gd:302-316`
```gdscript
		elif info.get("vigia", false):   # la torre de vigía (8-dic, Watchtower): primero el arco y las flechas; armado, sube a vigilar
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)
			var why_gear := ""
			if not cut_off and stocks:   # lo mismo que el cazador antes de salir (Archery)
				var need := Archery.needs(p)
				var bp := stocks.pile_of("arco", from) if bool(need.arco) else -1
				var ap := stocks.pile_of("flechas", from) if int(need.flechas) > 0 else -1
				why_gear = Archery.wait_why(p, stocks.free_of(bp) if bp >= 0 else 0, stocks.free_of(ap) if ap >= 0 else 0)
				if why_gear == "" and (bp >= 0 or ap >= 0): hunt_equip = [bp, ap, mini(int(need.flechas), stocks.free_of(ap)) if ap >= 0 else 0]
			guard_on = not cut_off and why_gear == "" and hunt_equip.is_empty() and Archery.armed(p)
			var threat: bool = guard_on and Watchtower.target(job_site, ctx.get("wildlife")) >= 0
			idle_why = "no llegan a la torre" if cut_off else (why_gear if why_gear != "" else ("" if not hunt_equip.is_empty() or threat else "vigila"))
			# Armado, vigila siempre (como el mercader que atiende): con un lobo o un jabalí a tiro, como un oficio; si no,
			# como esperar en su puesto (así lo de su casa y la comida van antes)
			scores["oficio" if idle_why == "" else "puesto"] = JOB_SCORE if idle_why == "" else JOB_IDLE_SCORE
```

`src/people/decider.gd:968-971`
```gdscript
		"oficio" when guard_on:   # el vigía (8-dic, Watchtower): sube a la torre; arriba le tira a lo que se acerque
			plan = _watch_plan(job_site, p, "le tira a lo que se acerca a la torre")
		"puesto" when guard_on:
			plan = _watch_plan(job_site, p, "vigila desde la torre")
```

**Qué falla (escenario concreto):**
El jugador construye una torre de vigía; el vigía se equipa arco y flechas, camina hasta `Watchtower.ladder(tower)` y sube a vigilar (`"vigilar"`). Luego el jugador marca esa torre para demoler (`sites.mark_demolish(tower_id)`). Mientras los peones la desarman, `tower.estado` sigue siendo `"lista"`, así que ni `Jobs.workplaces` ni `PeopleSim.job_site` le quitan el puesto al vigía. En el siguiente cuadro, `"vigilar"` detecta `Sites.demolishing(tower)` y termina de inmediato (`_next(p); return t`). En el mismo sub-paso, `_decide(p)` llama a `Decider.choose`, que no comprueba `Sites.demolishing(job_site)`: deja `guard_on = true`, elige `"puesto"` (`0.42`, por encima de `"campamento"`/`"casa"` que valen `0.40`) o `"oficio"` (`0.60`), y vuelve a armar `_watch_plan` (`[ir a Watchtower.ladder(tower), vigilar]`). Como el vigía ya está parado en `Watchtower.ladder(tower)`, el paso `"ir"` termina en 0 m apenas llega el camino, vuelve a entrar en `"vigilar"`, vuelve a salir en el acto por `Sites.demolishing(tower)`, y repite el ciclo sin parar (pidiendo caminos nuevos en `PathQueue` y re-decidiendo en cada cuadro, o 8 veces por sub-paso hasta el tope `guard < 8` con `sync_paths = true`) hasta que terminan de desarmar la torre.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT basada en `test_el_vigia_sube_y_le_tira_al_lobo` (`test/unit/test_torre_vigia.gd`): con el vigía armado ya parado en `Watchtower.ladder(tower)` en paso `"vigilar"`, llamar a `s.mark_demolish(tid)`, anotar `var d0: int = sim.stats.decisions`, correr `for i in 10: sim.step(0.1)` y comprobar `assert_lt(sim.stats.decisions - d0, 5)`: falla con decenas de decisiones (hasta 80) porque re-decide en bucle sobre la torre en demolición.

---

### 2. Torre de vigía inalcanzable: el vigía se teletransporta arriba cruzando muros o agua y nunca se marca como bloqueada

**Ubicación y código:**

`src/people/decider.gd:302-303, 313`
```gdscript
		elif info.get("vigia", false):   # la torre de vigía (8-dic, Watchtower): primero el arco y las flechas; armado, sube a vigilar
			var cut_off: bool = ctx_sites != null and ctx_sites.blocked(int(job_site.id), now)
...
			idle_why = "no llegan a la torre" if cut_off else (why_gear if why_gear != "" else ("" if not hunt_equip.is_empty() or threat else "vigila"))
```

`src/people/people_sim.gd:3160-3184, 3189-3259`
```gdscript
	var reached := Vector2(end.x, end.z).distance_to(tg) <= ARRIVE_SLACK
	if not reached and _unreachable_work(p):   # una obra o algo marcado al que no se llega: de lado un rato
		_fail(p)
		return
	if not reached and _fails.get(p.id, 0) < PeopleBalance.TARGET_TRIES:
		_fails[p.id] = _fails.get(p.id, 0) + 1
		...
		return
	_fails.erase(p.id)
	...
	_walks[p.id] = {"key": _key(p), "walk": PathWalk.new(path, factors)}
```
```gdscript
func _unreachable_work(p: Person) -> bool:
	var until := now_hours() + Sites.UNREACHABLE_HOURS
	for i in range(p.step, p.plan.size()):
		var st: Dictionary = p.plan[i]
		match st.get("k"):
			...
			"entregar", "construir", "rastrillar", "salar", "guardar_sal", "trillar", "taller", "cargar_horno", "carbonera", "corral":
				var id := SaveGame.whole(st, "obra", -1)
				if sites and sites.mark_unreachable(id, until):
					...
				return true
			...
			"ir": continue
		return false
	return false
```

`src/people/people_sim.gd:629-649`
```gdscript
		"vigilar":   # la torre de vigía (8-dic, Watchtower): arriba, mira alrededor y le tira al lobo o al jabalí que entre en su alcance
			var tower: Dictionary = sites.get_site(SaveGame.whole(st, "obra", -1)) if sites else {}
			if tower.is_empty() or String(tower.estado) != "lista" or Sites.demolishing(tower):
				_next(p)
				return t
			var need: float = SaveGame.num(st, "s") - p.step_t
```

`src/people/people_view.gd:302-303`
```gdscript
	if String(cur.get("k", "")) == "vigilar" and not p.walking and cur.has("ay"):   # arriba de la torre de vigía (8-dic, Watchtower)
		return Transform3D(Basis(Vector3.UP, st.yaw).scaled(Vector3(s * p.build.y, s * p.build.x, s * p.build.y)), Vector3(float(cur.ax), float(cur.ay), float(cur.az)))
```

**Qué falla (escenario concreto):**
El jugador encierra una torre de vigía con empalizada sin portón (o la escalera queda del otro lado de un obstáculo o agua sin paso). El vigía pide camino a `Watchtower.ladder(tower)`; el camino no llega (`reached == false`). `_on_path` llama a `_unreachable_work(p)`, pero `"vigilar"` falta en el `match` de `_unreachable_work`, que devuelve `false`: `sites.mark_unreachable(id, until)` nunca se llama y el estado `"no llegan a la torre"` de `Decider` nunca se activa. Tras `PeopleBalance.TARGET_TRIES` reintentos, `_on_path` acepta el camino incompleto; el vigía camina hasta el borde del muro o la orilla, termina `"ir"` lejos de la torre y entra en `"vigilar"`, que tampoco comprueba si llegó al pie de la escalera. En ese instante, `PeopleView._transform` lo dibuja teletransportado a `Watchtower.top(tower)`, `p.out_of_reach()` pasa a `true` y dispara flechas desde la torre estando físicamente a decenas de metros.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT con `sim.query` devolviendo un camino truncado 10 m antes de `Watchtower.ladder(tower)` (por ejemplo `PackedVector3Array([a, a.lerp(b, 0.2)])`): tras correr `sim.step(0.1)` varias veces hasta superar `PeopleBalance.TARGET_TRIES`, `assert_true(s.blocked(tid, sim.now_hours()))` falla (`false`) y `assert_ne(String(g.current_step().get("k", "")), "vigilar")` falla porque el vigía entra a `"vigilar"` a 10 m de la escalera.

---

### 3. Un jabalí en carga puede cornear al vigía arriba de la torre (o a alguien que ya entró en su casa)

**Ubicación y código:**

`src/work/wildlife_run.gd:719-733`
```gdscript
func _tusk_step(a: Dictionary, b: Dictionary, dt: float) -> void:
	if float(a.get("vida", Fight.BOAR_HP)) < Fight.BOAR_HP and not String(b.estado) in ["carga", "grune"]:
		a.vida = minf(float(a.vida) + BOAR_HEAL * dt, Fight.BOAR_HP)
	if String(b.estado) != "carga": return
	var p: Person = people_sim.people.get_person(int(b.mira))
	if p == null or p.fallen >= 0.0: return
	if _flat(p.position, a.pos) > Fight.REACH: return
	if not barriers.is_empty() and Walls.blocks_step(a.pos, p.position, barriers): return   # del otro lado de la empalizada, no (el revisor, 7-dic)
	b.bite_t = float(b.get("bite_t", 0.0)) - dt
	if float(b.bite_t) > 0.0: return
	b.bite_t = float(b.bite_t) + Fight.TUSK_S
	var dmg := Fight.tusk(b.rng, p.current_step().get("huye", false) == true)
	stats.colmillazos += 1
	bit.emit(int(a.id), p.id, dmg)
	if people_sim and people_sim.has_method("boar_gore"): people_sim.boar_gore(p, int(a.id), dmg)
```

Comparar con el lobo en el mismo archivo (`src/work/wildlife_run.gd:458`):
```gdscript
	if p == null or p.fallen >= 0.0 or p.out_of_reach(): return   # ya adentro de la casa, no (el revisor: lo mordían hasta que el lobo volvía a pensar)
```

**Qué falla (escenario concreto):**
Un jabalí está en estado `"carga"` persiguiendo al vigía (que iba hacia la torre) o a un aldeano que corre hacia su casa. El vigía llega al pie de la escalera y entra en `"vigilar"` (`p.out_of_reach() == true`, a 4 m de altura, pero con `p.position` en la base de la escalera), o el aldeano entra en su casa (`p.hidden() == true`). Durante la ventana de hasta `THINK_S = 0.4 s` antes de que vuelva a correr `_think_boar`, `_tusk_step` se ejecuta en cada sub-paso sin comprobar `p.out_of_reach()` y mide solo la distancia horizontal `_flat(p.position, a.pos) <= Fight.REACH`. Si el jabalí está a ≤ 1,4 m del pie de la torre o de la puerta y vence `bite_t`, cornea al vigía que ya está arriba (y `boar_gore` le pisa el plan con `_boar_flee`, bajándolo de la torre) o al aldeano que ya está adentro.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT con `WildlifeRun`: colocar un vigía en `"vigilar"` (`g.walking = false`, `assert_true(g.out_of_reach())`) y un jabalí a 1 m en `estado = "carga"`, `mira = g.id`, `bite_t = 0.0`, `think = 0.35`. Al llamar a `run.tick(0.1)`, `assert_eq(int(run.stats.colmillazos), 0)` y `assert_eq(g.health, PeopleBalance.HEALTH_MAX)` fallan: el jabalí lo cornea estando arriba de la torre.

---

### 4. Al guardar y cargar la partida desaparecen todas las mantas (`jergon.glb`) bajo los sin casa que duermen (y quien caminaba a su manta puede quedar encimado con otro)

**Ubicación y código:**

`src/people/people_sim.gd:54, 2728-2760`
```gdscript
var _manta := {}             ## persona → índice en `mantas` (la primera libre, al pedirla; se suelta al tener casa)
```
```gdscript
## Las mantas tendidas ahora (8-dic, CampView): las de los que no tienen casa, o siguen acostados en ella.
func mantas_in_use() -> Array:
	var out: Array = []
	for id in _manta:
		var q := people.get_person(int(id))
		if q != null and (q.home < 0 or bool(q.current_step().get("raso", false))): out.append(int(_manta[id]))
	return out

func manta_of(p: Person) -> Vector3:
	if mantas.is_empty(): return Homes.tent_for(p, tents)
	if _manta.has(p.id) and int(_manta[p.id]) < mantas.size(): return mantas[int(_manta[p.id])]
	var used := {}
	for id in _manta.keys():
		var q := people.get_person(int(id))
		if q == null or (q.home >= 0 and not bool(q.current_step().get("raso", false))): _manta.erase(id)
		else: used[int(_manta[id])] = true
	var lying: Array = []
	for q in people.all():
		if q != p and bool(q.current_step().get("raso", false)): lying.append(q.position)
	if bool(p.current_step().get("raso", false)):
		for i in mantas.size():
			if not used.has(i) and _flat(p.position, mantas[i]) < 0.8:
				_manta[p.id] = i
				return mantas[i]
	for i in mantas.size():
		if used.has(i) or lying.any(func(at): return _flat(at, mantas[i]) < 0.8): continue
		_manta[p.id] = i
		return mantas[i]
	return Homes.tent_for(p, tents)
```

`src/world/camp_view.gd:222-231`
```gdscript
func refresh_mantas() -> void:
	var want: Array = used_mantas.call() if used_mantas.is_valid() else []
	for i in _manta_nodes.keys():
		if not i in want:
			if is_instance_valid(_manta_nodes[i]): _manta_nodes[i].queue_free()
			_manta_nodes.erase(i)
	for i in want:
		if _manta_nodes.has(i) or int(i) < 0 or int(i) >= _mantas.size() or not ResourceLoader.exists(MANTA_MODEL): continue
		_manta_nodes[i] = _place_path(MANTA_MODEL, "Manta_%d" % int(i), manta_xf(_mantas[int(i)], _center))
```

`src/main/main.gd:366-382, 532`
```gdscript
	people_sim = PeopleSim.new()
...
	people_sim.mantas = camp.get("mantas", [])   # 8-dic: cada uno la suya
...
	camp_view.used_mantas = people_sim.mantas_in_use   # las mantas tendidas (8-dic)
```

**Qué falla (escenario concreto):**
1. El jugador guarda la partida (F5) cuando los náufragos sin casa están acostados al raso (`k == "dormir"` o `"reposar"`, `"raso": true`) y la carga (F9). `main.gd` crea un `PeopleSim` nuevo con `_manta = {}` y nada vuelve a poblar `_manta` al cargar. Mientras siguen dormidos no llaman a `_decide()` ni a `manta_of(p)`, por lo que `mantas_in_use()` devuelve `[]` y `CampView.refresh_mantas()` no dibuja ningún `jergon.glb`: todos quedan tendidos directamente sobre el pasto/la nieve hasta que se despiertan y toman una decisión nueva. (La prueba `test_las_mantas_al_cargar_y_la_alarma` en `test_campamento.gd:549-562` solo llamó a `manta_of(a)` a mano y nunca consultó `mantas_in_use()` tras cargar.)
2. Además, si el aldeano A se guardó mientras **caminaba** hacia `mantas[0]` (`step = 0` `"ir"` a `mantas[0]`, `step = 1` `"dormir"` con `"raso": true`), al cargar su `current_step()` es `"ir"` (no tiene `"raso": true`). Si otro sin casa B decide antes de que A llegue, `manta_of(B)` solo excluye posiciones con `q.current_step().get("raso", false)`, así que le asigna `mantas[0]` a B; luego A llega y ambos se acuestan en el mismo punto, encimados.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT (como `test_las_mantas_al_cargar_y_la_alarma`):
1. Crear `sim` con `sim.mantas = c.mantas` y una persona `a` en `c.mantas[0]` con `plan = [nap]` (`nap["raso"] = true`), sin llamar antes a `manta_of(a)`: `assert_eq(sim.mantas_in_use(), [0])` falla (devuelve `[]`).
2. Poner a `a` en `step = 0` de `[Plan.go_to(c.mantas[0], "va a su manta"), nap]` y llamar a `sim.manta_of(b)`: `assert_ne(sim.manta_of(b), c.mantas[0])` falla (le da la misma manta a `b`).

---

### 5. El rescate de caídos (`_bed_near`) sigue usando las carpas viejas inexistentes (`tents`) y deja heridos al raso aunque haya casas

**Ubicación y código:**

`src/people/people_sim.gd:1735-1753`
```gdscript
## La cama más cerca de `pos` (12c: al caído lo llevan ahí, no a la suya si queda lejos): [la puerta, la
## casa (-1: una carpa)]. Cualquier casa terminada o carpa del campamento.
func _bed_near(pos: Vector3) -> Array:
	var best: Array = [camp, -1]
	var best_d := INF
	if sites:
		for s in sites.sites:
			if not Sites.is_home(s) or String(s.estado) != "lista": continue
			var door := Sites.door_of(s)
			var d := Vector2(door.x - pos.x, door.z - pos.z).length()
			if d < best_d:
				best_d = d
				best = [door, int(s.id)]
	for door in tents:
		var d := Vector2(door.x - pos.x, door.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = [door, -1]
	return best
```

`src/people/decider.gd:921-929`
```gdscript
		"rescatar":   # al caído (12c): lo levanta, se lo carga al hombro y lo lleva a su cama
			var q := rescue_of
			var bed: Array = ctx.get("care_bed", func(_x): return []).call(q.position)   # una cama de la curandera si hay y no queda mucho más lejos (12d)
			if bed.is_empty(): bed = ctx.get("bed_near", func(_x): return [camp, -1]).call(q.position)   # si no, la cama más cerca: cargado se camina despacio
			...
			plan = [..., Plan.go_to(bed[0], ...), Plan.lay_down(q.id, int(bed[1]), "acuesta a " + who, int(bed[2]) if bed.size() > 2 else -1)]
```

`src/people/people_sim.gd:1166-1169`
```gdscript
			else:
				var lay := Plan.rest(REST_S, "repone sus heridas en " + bed_name(who))
				if hut_id < 0: lay["raso"] = true   # sin casa: en su manta, a la vista (8-dic)
				_set_plan(who, [lay])
```

**Qué falla (escenario concreto):**
Un aldeano cae malherido cerca del campamento (por ejemplo a 10 m de la puerta fantasma de una de las 3 carpas viejas que `main.gd:373` sigue cargando en `people_sim.tents`) y hay una choza terminada y con fuego a 20 m (sin choza de la curandera libre). Otro aldeano sale a rescatarlo. A diferencia de `_flee_home` (`people_sim.gd:2094-2109`) y `_shelter_from_bell` (`people_sim.gd:2419-2433`), que solo recurren a `manta_of` cuando no existe ninguna casa terminada, `_bed_near` compara las `tents` en pie de igualdad con las casas: elige `[door_de_carpa_vieja, -1]`. El rescatador lleva al herido a un punto vacío donde antes había una carpa y lo deja tirado al raso (`raso: true`), expuesto al frío, a la lluvia y a los lobos, sin siquiera un `jergon.glb` debajo (porque ese punto es `carpas[k].puerta`, no una manta en `_manta`). Incluso sin ninguna casa en la aldea, lo deja en la puerta de una carpa inexistente en lugar de su manta (`manta_of`).

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT: crear `sim` con `sim.tents = [Vector3(5, 0, 0)]` y una choza terminada en `Vector3(25, 0, 0)` (`id = hut`). Llamar a `var bed := sim._bed_near(Vector3(0, 0, 0))` y comprobar `assert_eq(int(bed[1]), hut)`: falla porque devuelve `-1` (la carpa vieja a 5 m en vez de la choza).

---

### 6. El fantasma 3D del ayuntamiento es invisible al colocarlo (`BuildTool`)

**Ubicación y código:**

`src/ui/build_tool.gd:104-110`
```gdscript
	for o in OPTIONS:
		if Sites.model_of(o[0]) == "" or not ResourceLoader.exists(SitesView.MODELS % Sites.model_of(o[0])):   # el cementerio se traza: su fantasma es el rectángulo (trace); y un modelo que falta no rompe la partida
			var none := Node3D.new()
			world.add_child(none)
			_ghosts[o[0]] = none
			continue
		var g: Node3D = (load(SitesView.MODELS % Sites.model_of(o[0])) as PackedScene).instantiate()
```

`src/work/sites.gd:237-238`
```gdscript
	"ayuntamiento": {"nombre": "casa comunal", "fem": true, "pide": {"madera": 10, "piedra": 4}, "trabajo": 90.0, "radio": 3.6, "constructores": 3,
		"solido": [6.4, 4.2], "armazon": "armazon_ayuntamiento"},
```

`src/work/sites.gd:1101-1102`
```gdscript
static func model_of(tipo: String) -> String:
	return BUILDINGS[tipo].get("modelo", tipo)
```

**Qué falla (escenario concreto):**
El jugador construye 2 chozas con gente, abre el menú de construir → Aldea y elige "Casa comunal" (`ayuntamiento`). Como `Sites.BUILDINGS["ayuntamiento"]` no tiene clave `"modelo"`, `Sites.model_of("ayuntamiento")` devuelve `"ayuntamiento"` y `BuildTool.setup` busca `res://assets/buildings/salmar/ayuntamiento.glb`. Ese archivo no existe (en `assets/buildings/salmar/` solo existen `ayuntamiento_1.glb` a `ayuntamiento_5.glb`, que `SitesView` carga mediante `Sites.model_for`, no `model_of`). Por eso `_ghosts["ayuntamiento"]` es un `Node3D` vacío: al mover el mouse y girar la obra, el jugador solo ve el rectángulo plano de la huella en el suelo, sin silueta del edificio ni forma de ver hacia qué lado apunta la puerta.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT: `assert_true(ResourceLoader.exists(SitesView.MODELS % Sites.model_of(TownHall.TIPO)))` falla (`false`, frente a `Sites.model_for({"tipo": TownHall.TIPO})` que sí existe como `ayuntamiento_1.glb`). O en una sonda: tras `m.build_tool.set_active(true, "ayuntamiento")`, `m.build_tool._ghost.get_child_count()` es `0`.

---

### 7. El vigía en la torre se dibuja sin arco ni carcaj, sin pose de apuntar y sin girar hacia el animal al que dispara

**Ubicación y código:**

`src/people/people_view.gd:564-603`
```gdscript
func _show_hunter(body: Dictionary, p: Person, delta: float) -> void:
	var forced: bool = pose_override.has(p.id)
	var hunter: bool = forced or (p.job >= 0 and _is_hunter(p) and p.bow_shots > 0)   # 7-dic (Archery): el arco y el carcaj, si tiene arco
	var bow: MeshInstance3D = body.get("arco")
	var quiver: MeshInstance3D = body.get("carcaj")
	var hunting: bool = forced or (hunter and p.carry == "" and p.plan.slice(p.step).any(func(x): return String(x.get("k", "")) == "cazar"))
	if quiver: quiver.visible = hunter
...
static func hunt_pose(st: Dictionary, step_t: float) -> Vector3:
	match String(st.get("k", "")):
		"ir": return Vector3(1.0, 0.3, 0.0) if String(st.get("anim", "")) == "acechar" else Vector3.ZERO
		"cazar":
			match String(st.get("fase", "")):
				"apuntar": return Vector3(0.55, 1.0, clampf((step_t - 0.35) / (Hunting.DRAW_S - 0.6), 0.0, 1.0))
				_: return Vector3(1.0, 0.3, 0.0)
	return Vector3.ZERO

func _is_hunter(p: Person) -> bool:
	var s: Dictionary = sim.sites.get_site(p.job) if sim and sim.sites else {}
	return not s.is_empty() and bool(Sites.BUILDINGS.get(String(s.tipo), {}).get("caza", false))
```

`src/people/people_sim.gd:1833-1838`
```gdscript
func _tower_shot(p: Person, tower: Dictionary, prey: int) -> void:
	var a: Dictionary = wildlife.animals[prey]
	var top := Watchtower.top(tower)
	var d := Vector2(a.pos.x - top.x, a.pos.z - top.z).length()
	p.heading = Vector3(a.pos.x - top.x, 0.0, a.pos.z - top.z).normalized()
	if not Archery.shoot(p): return
```

`src/people/people_view.gd:230-235`
```gdscript
		if walking and p.heading != Vector3.ZERO:
			st.yaw = lerp_angle(st.yaw, atan2(p.heading.x, p.heading.z), clampf(delta * TURN_RATE, 0.0, 1.0))
		elif not walking:
			var f := Plan.facing(cur)   # mira la pila o el pozo mientras agarra o toma
			if f != Vector2.INF and Vector2(f.x - p.position.x, f.y - p.position.z).length() > 0.2:
				st.yaw = lerp_angle(st.yaw, atan2(f.x - p.position.x, f.y - p.position.z), clampf(delta * TURN_RATE * 0.6, 0.0, 1.0))
```

**Qué falla (escenario concreto):**
El jugador mira a su vigía arriba de la torre cuando un lobo o un jabalí entra en los 30 m.
1. `_is_hunter(p)` solo mira la bandera `"caza"` (no `"vigia"`) y `hunting` solo mira el paso `"cazar"` (no `"vigilar"`). Resultado: el vigía está parado en `ANIM_IDLE` con las manos vacías, sin arco, sin carcaj en la espalda y sin gesto de apuntar/tensar; las flechas salen del aire.
2. Al disparar, `_tower_shot` actualiza `p.heading`, pero `PeopleView._process` solo usa `p.heading` cuando `walking == true`. Quieto en `"vigilar"`, solo mira `Plan.facing(cur)` (`mx`/`mz`), que ni `Plan.watch` ni `_tower_shot` escriben jamás. Resultado: el vigía queda mirando en la dirección con que llegó a la escalera y dispara de costado o de espaldas sin girarse hacia la presa.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT pura:
- `var st := Plan.watch(1, Vector3(0, 4, 0), 30.0, "vigila")`: tras ejecutar `_tower_shot`, `Plan.facing(st)` sigue devolviendo `Vector2.INF` (el paso nunca recibe `mx`/`mz`).
- `PeopleView.hunt_pose(st, 1.0)` devuelve `Vector3.ZERO`.
- En una sonda (como `sonda_torre.gd`, fase 6 con `force_tier = "cerca"`): `m.people_view._near[guard.id].arco.visible` y `.carcaj.visible` son `false` mientras dispara.

---

### 8. Ficha de la torre de vigía incompleta: retrato en blanco, `Watchtower.watch_text` nunca se llama y muestra "En su pila: nada"

**Ubicación y código:**

`src/work/watchtower.gd:45-48`
```gdscript
## Lo que dice la ficha de la torre del que vigila (pura).
static func watch_text(armed: bool, threat: bool) -> String:
	if not armed: return "sin arco o sin flechas: los hace la arquería"
	return "le tira a lo que se acerca" if threat else "vigila"
```

`src/ui/site_card.gd:229-230`
```gdscript
	var path := Toolbar.BUILDING_ICONS % (Sites.model_for(s) if String(s.tipo) in ["choza", TownHall.TIPO] else String(s.tipo))   # la casa y el ayuntamiento, el de su nivel
	_portrait.texture = load(path) if ResourceLoader.exists(path) else null
```

`src/ui/site_card.gd:761-782`
```gdscript
	elif not info.has("cosecha"):
		...
		if info.has("taller"): ...
		elif info.get("carbonera", false): ...
		elif info.get("curte", false): ...
		else: _zone_text.text = ""
```

`src/ui/site_card.gd:832-834`
```gdscript
	_pile_text.text = "En su pila: " + (", ".join(parts) if not parts.is_empty() else "nada") + rot_note(rotting) + store_pickup_note(s)
	_pile_text.add_theme_color_override("font_color", UIStyle.INK_RED if rotting >= 3.0 else UIStyle.INK_SOFT)
	_pile_text.visible = not bool(info.get("corral", false)) and not bool(info.get("mercado", false)) and not Storage.is_store(s)
```

**Qué falla (escenario concreto):**
El jugador hace clic en una torre de vigía terminada para abrir su ficha (`SiteCard`):
1. El retrato superior sale **vacío (`null`)**: `SiteCard._refresh` busca `res://assets/ui/buildings/torre_vigia.png`, que no existe (en `assets/ui/buildings/` el ícono se llama `watchtower.png`, mientras que el retrato cuadrado en `assets/ui/buildings/cards/` sí se llama `torre_vigia.png`).
2. `Watchtower.watch_text` —cuyo comentario afirma que es "Lo que dice la ficha de la torre del que vigila"— **no se llama en ningún archivo de `src/`** (solo en `test_torre_vigia.gd`). En `SiteCard._refresh_work`, `"torre_vigia"` cae en `else: _zone_text.text = ""`, por lo que la ficha nunca informa si el vigía vigila, dispara o le faltan arco/flechas.
3. `_pile_text` queda visible y muestra `"En su pila: nada"`, aunque la torre de vigía no tiene pilas (`Sites.BUILDINGS["torre_vigia"]` no define `"pilas"`, como sí excluye la línea 834 para `corral` y `mercado`).

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT: `assert_true(ResourceLoader.exists(Toolbar.BUILDING_ICONS % "torre_vigia"))` falla (`false`). En una sonda (ampliando `sonda_torre.gd`): llamar a `m.site_card.select(tower_id)` y verificar `m.site_card._portrait.texture != null`, `m.site_card._zone_text.text != ""` y `not m.site_card._pile_text.visible`: las tres fallan.

---

### 9. Al vigía arriba de la torre no se lo puede elegir con clic arriba (y su anillo y línea de trabajo aparecen en el suelo vacío)

**Ubicación y código:**

`src/people/people_view.gd:302-303`
```gdscript
	if String(cur.get("k", "")) == "vigilar" and not p.walking and cur.has("ay"):   # arriba de la torre de vigía (8-dic, Watchtower)
		return Transform3D(Basis(Vector3.UP, st.yaw).scaled(Vector3(s * p.build.y, s * p.build.x, s * p.build.y)), Vector3(float(cur.ax), float(cur.ay), float(cur.az)))
```

`src/ui/villager_card.gd:96-118`
```gdscript
func _pick_at(at: Vector2) -> int:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return -1
	var pts: Array = []
	for p in people.all():
		if p.hidden(): continue
		var chest := Vector3(p.position.x, _ground(p.position) + 0.9, p.position.z)
		if cam.is_position_behind(chest): continue
		pts.append([p.id, cam.unproject_position(chest)])
	return pick(pts, at, PICK_PX)
...
func _process(delta: float) -> void:
...
	_ring.visible = not p.hidden()
	_ring.position = Vector3(p.position.x, _ground(p.position) + 0.05, p.position.z)
```

`src/ui/site_card.gd:594-599`
```gdscript
static func worker_segments(s: Dictionary, workers: Array, ground: Callable, day: float) -> Array:
	var from := Vector3(s.pos.x, float(ground.call(s.pos.x, s.pos.z)) + LINE_FROM_Y + Sites.radius_of(s) * 0.2, s.pos.z)
	var out: Array = []
	for p in workers:
		out.append([from, Vector3(p.position.x, float(ground.call(p.position.x, p.position.z)) + p.head_height(day), p.position.z)])
	return out
```

**Qué falla (escenario concreto):**
Mientras el vigía está arriba de la torre (`"vigilar"`), su modelo se dibuja en `Watchtower.top(site)` (4 m arriba y en el centro de la plataforma), pero `p.position` permanece abajo, en `Watchtower.ladder(site)` (en el suelo, 2,4 m adelante). Cuando el jugador hace clic sobre la figura del vigía arriba de la plataforma, `VillagerCard._pick_at` proyecta `p.position` en el suelo y no lo selecciona (hay que hacer clic en el aire/suelo vacío al pie de la escalera). Si se lo selecciona (o al abrir la ficha de la torre), tanto el anillo de selección (`VillagerCard._ring`) como el arco blanco de `SiteCard.worker_segments` apuntan al suelo vacío del pie de la escalera en vez de a la plataforma donde está parado.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT pura sobre `SiteCard.worker_segments`: con una torre en `(0, 5, 0)` y el vigía con `position = Watchtower.ladder(tower)` y `plan = [Plan.watch(1, Watchtower.top(tower), 30.0, "vigila")]`, `var seg := SiteCard.worker_segments(tower, [g], func(_x, _z): return 5.0, 10.0)` devuelve el extremo `seg[0][1].y` en `~6.7 m` (al pie de la escalera) en vez de `~10.7 m` (coronilla arriba de la plataforma a 9 m).

---

### 10. Contradicción entre `Person.resting()` / `docs/AYUNTAMIENTO.md` y el código real, y un jabalí que gruñe no despierta al que duerme al raso

**Ubicación y código:**

`src/people/person.gd:159-162`
```gdscript
## ¿Está acostado o abrigándose, adentro o al raso sobre su manta? Es lo que antes era "adentro de la carpa": descansa
## como dormido y no lo llaman la alarma ni la campana (8-dic: sin carpas se lo ve, pero sigue acostado).
func resting() -> bool:
	return hidden() or (step >= 0 and step < plan.size() and plan[step].get("raso", false) == true)
```

`docs/AYUNTAMIENTO.md:107-108`
```markdown
Al raso se los ve, y los lobos también: dormir sin casa es peligroso.
Para el descanso, la alarma y la campana cuentan como antes los de la carpa (`Person.resting`).
```

`src/people/people_sim.gd:2117-2120` y `2190-2191`
```gdscript
func _alarm(at: Vector3, except: int) -> void:
	for q in people.all():
		if q.id == except or q.fallen >= 0.0 or q.out_of_reach() or q.in_cradle: continue   # el de la manta sí se despierta (8-dic: lo ven); el de la torre se queda
```
```gdscript
	for q in people.all():
		if q == ringer or q.out_of_reach() or q.fallen >= 0.0 or q.carried_by >= 0 or q.in_cradle: continue   # el vigía sigue arriba
```

`src/work/wildlife_run.gd:113-118`
```gdscript
func _folks() -> Array:
	var out: Array = []
	var day := float(Clock.day) + Clock.hour / 24.0
	for p in people_sim.people.all():
		if p.out_of_reach() or Families.is_baby(p, day): continue
		out.append(p)
	return out
```

`src/people/people_sim.gd:2451-2452`
```gdscript
func boar_grunt(p: Person, boar: int) -> void:
	if people.get_person(p.id) == null or p.fallen >= 0.0 or p.resting() or wildlife == null or not wildlife.animals.has(boar): return
```

**Qué falla (escenario concreto):**
1. **Inconsistencia doc/comentario vs código:** tanto el comentario de `Person.resting()` (`person.gd:160`) como `docs/AYUNTAMIENTO.md:108` afirman que la alarma de los lobos y la campana no llaman al que duerme al raso (`Person.resting`). Sin embargo, `_alarm` y `_bell_tick` usan `q.out_of_reach()` (no `q.resting()`), así que ambos sí despiertan y llaman al que duerme en su manta (lo cual de hecho está probado en `test_las_mantas_al_cargar_y_la_alarma`).
2. **Error real en `boar_grunt`:** mientras `WildlifeRun._folks()` usa `p.out_of_reach()` (por lo que un jabalí sí ve a alguien acostado al raso en su manta y entra en `"grune"`), `PeopleSim.boar_grunt` sigue filtrando con `p.resting()`. Si un jabalí se acerca y le gruñe a un aldeano acostado al raso, `boar_grunt` sale sin despertarlo; el aldeano se queda inmóvil toda la ventana de aviso (`Fight.GRUNT_S`) en vez de apartarse, provocando que el jabalí cargue contra él inevitablemente.

**Clasificación:** Seguro.

**Cómo comprobarlo:**
Prueba GUT: colocar un aldeano `p` acostado en su manta (`plan = [nap]` con `nap["raso"] = true`) y un jabalí vivo en `w.animals[1]`. Llamar a `sim.boar_grunt(p, 1)`: `assert_eq(String(p.current_step().get("k", "")), "ir")` falla porque `p.resting()` es `true` y `p` sigue en `"dormir"`, mientras `WildlifeRun._folks()` sí incluye a `p` (`assert_false(p.out_of_reach())`).

---

## Aspectos revisados sin hallazgos bloqueantes

Para constancia de lo que se comprobó y funcionó bien en esta revisión:
- **Saltear niveles en el ayuntamiento y las casas:** `Sites.start_town_upgrade` avanza estrictamente `level_of(s) + 1` hasta `MAX_LEVEL`; `Sites.load_state` exige `th.estado == "lista" and t_up == int(th.nivel) + 1` para restaurar una mejora en curso; `Sites.work` borra `"mejora"` al completar y el chequeo `supplied(id)` impide doble subida si dos constructores terminan en el mismo cuadro.
- **Bloqueos por nivel del ayuntamiento en menú y teclas:** `BuildTool.set_active`, `BuildTool.check` y `BuildMenu.locked_why` consultan `sites.build_locked`, incluyendo atajos de teclado (también para `mercado` y `empalizada`/`porton`, que pasan por `BuildTool.set_active`).
- **Demoler el ayuntamiento y cancelar su obra/mejora:** `Sites.demolish_why_not` bloquea demoler el ayuntamiento terminado; su obra sin terminar sí se puede cancelar (`Sites.cancel`) y su mejora en curso también (`Sites.cancel_upgrade`), devolviendo materiales.
- **Muerte a mitad de tarea:** `PeopleSim.die` llama a `_drop(p)`, que libera reservas de `Sites`/`Stocks`/`Harvest`/`Fields`/`Roads`/`Burials` y devuelve a pila el material en mano (incluyendo arcos/flechas antes de `equipar` y materiales de obra/mejora del ayuntamiento). Si el vigía muere en `"vigilar"`, `p.position` está en el suelo (`Watchtower.ladder`), por lo que el cuerpo no queda flotando a 4 m.
- **Clima al raso:** `Climate.felt` sí aplica viento (`WIND_CHILL`) y lluvia (`WET_CHILL`) a `"carpa"` (mantas al raso), bajó `SHELTER_C.carpa` de 8 a 2 °C, y `Needs.mood_parts` resta `HOMELESS_MOOD` cuando `p.home < 0`.
