# ⚔️ Fase 2 — Sistema de Combate y Defensa

> Plan detallado para implementar sin morir en el intento.
> Cada paso es independiente y probeable. **No avanzar al siguiente sin probar el anterior.**

---

## 🎯 Visión General

La Fase 2 convierte tu aldea pacífica en una que debe **defenderse**. Inspirado en Manor Lords y Farthest Frontier: enemigos atacan en oleadas, y los aldeanos pueden ser reclutados como milicia temporal.

---

## 📦 Lo que YA tenemos (Fase 1)

| Sistema | Estado | Reusable en Fase 2 |
|---------|:------:|:-------------------:|
| Lobos con IA depredadora | ✅ | Modelo para nuevos enemigos |
| `WolfCombat.gd` (detect, attack, damage) | ✅ | Patrón para combate |
| `needs.health` en aldeanos | ✅ | Sistema de daño ya funciona |
| `FleeingWolfState` (aldeanos huyen) | ✅ | Base para huir de bandidos |
| `EntityTracker` spatial hash | ✅ | Detección de enemigos O(1) |
| Lobos dejan carne al morir | ✅ | Patrón de loot |
| Pack behavior (lobos cazan juntos) | ✅ | Modelo para grupo de bandidos |

---

## 🗺️ Roadmap — 7 Pasos Ordenados

### Paso 1: 🗡️ Armas y Equipo (Fundamento) ✅ COMPLETADO
**Archivos**: `scripts/combat/CombatData.gd`, `scripts/combat/WeaponMeshes.gd`
**Esfuerzo**: 2-3h

Antes de que alguien pelee, necesitamos definir QUÉ usan para pelear.

```
CombatData.gd — Diccionario estático de armas/armaduras:
- "fists"     → damage: 3,  speed: 1.0, range: 1.5
- "club"      → damage: 6,  speed: 0.8, range: 2.0
- "spear"     → damage: 10, speed: 0.7, range: 3.0  (requiere: Barracks)
- "sword"     → damage: 14, speed: 0.9, range: 2.0  (requiere: Blacksmith)
- "bow"       → damage: 8,  speed: 0.5, range: 15.0 (requiere: Fletcher)

Armaduras:
- "none"      → defense: 0
- "leather"   → defense: 3  (requiere: Tannery)
- "chainmail" → defense: 7  (requiere: Blacksmith)
```

> **Por qué primero**: Todo lo demás depende de estos datos.

---

### Paso 2: 🛡️ Milicia — Aldeanos que pelean (Core) ✅ COMPLETADO
**Archivos**: `scripts/entities/states/MilitiaState.gd`, cambios en `Villager3D.gd`, `BuildingManager3D.gd`
**Esfuerzo**: 4-5h

Los aldeanos NO son soldados permanentes. Son **milicia temporal**: cuando suena la alarma, dejan su trabajo, agarran un palo, y van a pelear. Cuando el peligro pasa, vuelven a su trabajo.

```
Nuevo enum en Villager3D.State:
  MILITIA_RALLYING    → Corriendo al punto de reunión
  MILITIA_PATROLLING  → Patrullando perímetro
  MILITIA_ENGAGING    → Yendo a atacar enemigo
  MILITIA_FIGHTING    → En combate cuerpo a cuerpo  
  MILITIA_RETREATING  → Huyendo (salud baja)

Nuevo en Villager3D:
  var weapon: String = "fists"
  var armor: String = "none"
  var is_militia: bool = false
  var combat_target: Node = null

MilitiaState.gd (state machine):
  enter() → asignar arma, correr al rally point
  process() → 
    if salud < 25% → RETREATING
    if no hay enemigos cerca → volver a IDLE (dejar milicia)
    if enemigo a rango → FIGHTING (atacar cada attack_speed)
    else → moverse hacia enemigo más cercano
```

> **Por qué segundo**: Sin milicia, no hay defensa. Los aldeanos ya tienen `FleeingWolfState` — reemplazamos "huir" con "pelear o huir" según si son milicia.

---

### Paso 3: 🏰 Edificio de Cuartel (Barracks) ✅ COMPLETADO
**Archivos**: `BuildingData3D.gd`, `BuildingVisuals.gd`, `Villager3D.gd`
**Esfuerzo**: 2-3h

```
Catálogo:
  "barracks": {
    name: "Cuartel",
    icon: "🏰",
    cost: { wood: 30, stone: 20 },
    workers: 0,  # No usa workers, solo existe
    provides: { militia_slots: 6 },  # Hasta 6 milicianos
    work_radius: 0,
  }

Mecánica:
  - Construir cuartel DESBLOQUEA la mecánica de milicia
  - Cada cuartel permite reclutar hasta 6 aldeanos como milicia
  - Sin cuartel = aldeanos siempre huyen (comportamiento actual)
  - Rally point = posición del cuartel (reubicable como work_center)
```

> **Por qué tercero**: Da al jugador CONTROL sobre la defensa. Sin cuartel los aldeanos huyen. Con cuartel, pelean.

---

### Paso 4: 🔔 Sistema de Alarma ✅ COMPLETADO
**Archivos**: `scripts/combat/AlarmSystem.gd`, `Main.tscn`, `Main.gd`, `MilitiaState.gd`
**Esfuerzo**: 2-3h

```
AlarmSystem:
  signal alarm_raised(threat_position: Vector3, threat_level: int)
  signal alarm_cleared

  var is_alarm_active: bool = false
  var threats: Array[Node] = []

  func raise_alarm(enemy: Node):
    # Notificar a todos los aldeanos milicia → MILITIA_RALLYING
    # Notificar a todos los NO-milicia → FLEEING o HIDING
    # Mostrar notificación roja en HUD
    
  func clear_alarm():
    # Todos los milicianos → volver a trabajo
    # Quitar notificación

Triggers automáticos:
  - Enemigo detectado a < 30 unidades del campamento
  - Aldeano atacado
  - Jugador presiona tecla [B] (alarma manual)
```

> **Por qué cuarto**: Conecta los bandidos con la milicia. Sin alarma, los milicianos no saben cuándo pelear.

---

### Paso 5: 💀 Bandidos — Enemigos Humanos ✅ COMPLETADO
**Archivos**: `scripts/enemies/Bandit3D.gd`, `scripts/enemies/BanditManager3D.gd`, `Main.tscn`, `SaveManager.gd`
**Esfuerzo**: 5-6h

```
Bandit3D.gd (CharacterBody3D):
  - Copia simplificada de Wolf3D pero humanoid
  - Estados: APPROACHING → RAIDING → FIGHTING → FLEEING → DEAD
  - Objetivo: robar recursos del almacén/granero
  - Si encuentra milicia → pelear
  - Si está muy herido → huir

BanditManager3D.gd:
  - Spawn en bordes del mapa
  - Oleadas progresivas:
    Día 1-5:   Sin bandidos (periodo de gracia)
    Día 6-15:  1-2 bandidos cada 3-5 días
    Día 16-30: 3-5 bandidos cada 2-3 días
    Día 30+:   5-8 bandidos con mejor equipo
  - Previamente aviso: "🏴 ¡Bandidos avistados acercándose!" (30 seg antes)

BanditCombat.gd:
  - Reutilizar patrón de WolfCombat.gd
  - detect_target() → busca almacén o aldeano
  - do_attack() → daño con arma
  - should_flee() → salud < 30%
  - steal_resources() → si llega al almacén, roba y huye
```

> **Por qué quinto**: Ahora que tenemos milicia + alarma, podemos probar contra enemigos reales. Los bandidos son más interesantes que más lobos porque tienen objetivo (robar).

---

### Paso 6: 🏹 Torres de Vigilancia / Murallas (Defensa Pasiva) ✅ COMPLETADO
**Archivos**: `BuildingData3D.gd`, `BuildingVisuals.gd`, `Bandit3D.gd`, `BuildingManager3D.gd`
**Esfuerzo**: 3-4h

```
Catálogo:
  "watchtower": {
    name: "Torre de Vigilancia",
    icon: "🗼",
    cost: { wood: 20, stone: 15 },
    workers: 1,  # Vigía
    provides: { detection_range: 50 },
  }
  
  "palisade": {
    name: "Empalizada",
    icon: "🪵",
    cost: { wood: 5 },  # Por segmento
    workers: 0,
    provides: { wall_hp: 50 },
  }

Mecánicas:
  - Torre de vigilancia: Detecta enemigos a 50 unidades (normal es 30)
    → Da 30 segundos extra de aviso
    → Si tiene vigía: alarma AUTOMÁTICA
  - Empalizada: Los bandidos deben destruirla antes de entrar
    → Ralentiza la oleada
    → HP regenera lento con tiempo
```

> **Por qué sexto**: Defensa pasiva complementa la milicia activa. El jugador puede elegir: ¿más milicia o más murallas?

---

### Paso 7: 🎮 HUD de Combate + Save/Load ✅ COMPLETADO
**Archivos**: `HUD3D.gd`, `AlarmSystem.gd`, `SaveManager.gd`, `BuildingManager3D.gd`
**Esfuerzo**: 3-4h

```
HUD:
  - Botón [⚔️ Milicia] para reclutar/despedir aldeanos
  - Indicador de alarma (🔴 BAJO ATAQUE)
  - Lista de milicianos con salud
  - Contador de oleada actual
  - Tecla [B] para alarma manual

Save/Load:
  - Serializar: is_militia, weapon, armor por aldeano
  - Serializar: bandits activos (posición, salud, equipo)
  - Serializar: alarm_state
  - Serializar: wave_counter (día de próxima oleada)
```

---

## ⏱️ Estimación Total

| Paso | Esfuerzo | Acumulado |
|------|:--------:|:---------:|
| 1. Armas/Equipo | 2-3h | 3h |
| 2. Milicia (estados) | 4-5h | 8h |
| 3. Cuartel (edificio) | 2-3h | 11h |
| 4. Sistema de Alarma | 2-3h | 14h |
| 5. Bandidos (enemigos) | 5-6h | 20h |
| 6. Torres/Murallas | 3-4h | 24h |
| 7. HUD + Save/Load | 3-4h | 28h |
| **TOTAL** | | **~28h** |

---

## 🚦 Regla de Oro

> **Cada paso debe ser jugable antes de avanzar al siguiente.**

- Paso 2 terminado → Puedes reclutar milicia y pelear contra lobos existentes  
- Paso 3 terminado → Cuartel controla quién es milicia  
- Paso 4 terminado → Alarma coordina la defensa automáticamente  
- Paso 5 terminado → Bandidos atacan y hay combate real  
- Paso 6 terminado → Estrategia de defensa (milicia vs murallas)  
- Paso 7 terminado → Todo se guarda/carga correctamente

---

## ❌ Lo que NO hacemos en Fase 2

- ❌ Asedios con catapultas (Fase 4+)
- ❌ Formaciones militares (demasiado complejo ahora)
- ❌ Tipos de unidad militar permanente (solo milicia temporal)
- ❌ Conquista de territorios
- ❌ Comercio con otras aldeas (Fase 3)
- ❌ Sonido (lo dejamos para pulido final)
