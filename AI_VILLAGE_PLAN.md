# 🏝️ Sistema de Islas con Aldeas IA — Plan de Implementación

> Inspirado en **Manor Lords** (Duel Mode / Fractured Realm): aldeas rivales controladas por IA que crecen, recolectan, construyen, y eventualmente pueden guerrear contra el jugador.

---

## 📐 Arquitectura General

La clave es **abstraer la aldea como una entidad independiente** — tu aldea actual y las aldeas IA comparten la misma lógica base, pero la IA toma las decisiones que hoy toma el jugador.

```mermaid
graph TD
    subgraph "WorldGenerator3D (Expandido)"
        ISLAND_PLAYER["🏝️ Isla del Jugador"]
        ISLAND_AI_1["🏝️ Isla IA #1"]
        ISLAND_AI_2["🏝️ Isla IA #2"]
        OCEAN["🌊 Océano entre islas"]
    end

    subgraph "Village System (Nuevo)"
        VB["VillageBase (Clase Abstracta)"]
        VP["PlayerVillage (Tu Aldea)"]
        AV["AIVillage (Aldea IA)"]
        VB --> VP
        VB --> AV
    end

    subgraph "AI Director (Nuevo)"
        AID["AIDirector"]
        ECO["EconomyBrain"]
        MIL["MilitaryBrain"]
        BLD["BuilderBrain"]
        AID --> ECO
        AID --> MIL
        AID --> BLD
    end

    AV --> AID
    ISLAND_AI_1 --> AV
    ISLAND_PLAYER --> VP
```

---

## 🧩 Fase 0: Refactor — Abstracción de "Village" (Prerequisito)

> [!IMPORTANT]
> Antes de agregar IA, hay que desacoplar la aldea del jugador de los singletons globales.

### Problema Actual
Hoy el `GameManager3D` es un **singleton** que asume UNA sola aldea:
- `resources` → un solo diccionario global
- `population` → un solo contador  
- `VillagerManager3D` → un solo manager
- `BuildingManager3D` → un solo manager
- `ResourceManager` → un solo manager

### Solución: `VillageData` Resource
Crear una clase `VillageData` que encapsule todo lo que define una aldea:

```gdscript
# scripts/village/VillageData.gd
class_name VillageData extends Resource

@export var village_id: String = ""
@export var village_name: String = ""
@export var is_player: bool = false
@export var island_id: int = -1

# Economía
var resources: Dictionary = {"wood": 0, "stone": 0, "gold": 0, "food": 0, "berries": 0, "water": 0}
var population: int = 0
var max_population: int = 0

# Referencias a managers propios
var villager_manager: Node = null
var building_manager: Node = null
var construction_manager: Node = null

# Posición y territorio
var center_position: Vector3 = Vector3.ZERO
var territory_radius: float = 50.0
var claimed_tiles: Array[Vector2i] = []
```

### Archivos a Crear
| Archivo | Descripción |
|---------|-------------|
| `scripts/village/VillageData.gd` | Resource con datos de aldea |
| `scripts/village/VillageBase.gd` | Nodo base que coordina una aldea |
| `scripts/village/PlayerVillage.gd` | Extensión para aldea del jugador (delega a input) |
| `scripts/village/AIVillage.gd` | Extensión para aldea IA (delega a AIDirector) |

### Archivos a Refactorear
| Archivo | Cambio |
|---------|--------|
| `GameManager3D.gd` | Extraer recursos/población a `VillageData` |
| `VillagerManager3D.gd` | Recibir `VillageData` en lugar de leer singleton |
| `BuildingManager3D.gd` | Idem — vincular a su `VillageData` |
| `ConstructionManager.gd` | Idem |
| `ResourceManager.gd` | Cada aldea tiene su propia instancia |

---

## 🧩 Fase 1: Generación de Islas

### Concepto
Expandir `WorldGenerator3D` para generar **múltiples islas** separadas por océano.

### Estrategia: "Island Mask" con Voronoi + Falloff

```gdscript
# Pseudo-lógica para WorldGenerator3D expandido
var island_centers: Array[Vector2] = []  # Centros de cada isla
var island_count: int = 3  # Jugador + 2 IA

func _generate_island_mask(world_x: float, world_z: float) -> float:
    var min_dist: float = INF
    for center in island_centers:
        var d = Vector2(world_x, world_z).distance_to(center)
        min_dist = min(min_dist, d)
    
    # Falloff: más lejos del centro = más bajo (océano)
    var island_radius: float = 120.0  # Radio de cada isla
    var normalized: float = clampf(1.0 - (min_dist / island_radius), 0.0, 1.0)
    
    # Smoothstep para bordes orgánicos
    return normalized * normalized * (3.0 - 2.0 * normalized)
```

### Tamaño del Mundo
| Actual | Propuesto |
|--------|-----------|
| 500×500 (una isla) | 800×800 o 1000×1000 (archipiélago) |
| 16 chunks (4×4) | 36 chunks (6×6) o 64 (8×8) |

### Archivos a Crear/Modificar
| Archivo | Cambio |
|---------|--------|
| `scripts/world/IslandGenerator.gd` | **Nuevo** — Genera máscara de islas |
| `WorldGenerator3D.gd` | Integrar island mask en el `get_height()` |
| `NavMeshGenerator.gd` | Generar NavMesh por isla (separados) |

---

## 🧩 Fase 2: AIDirector — El Cerebro de la Aldea IA

> [!TIP]
> La clave de Manor Lords es que la IA **no hace trampas** — usa las mismas reglas que el jugador, pero toma decisiones automáticas.

### Arquitectura del AIDirector

```gdscript
# scripts/ai/AIDirector.gd
class_name AIDirector extends Node

var village: AIVillage
var economy_brain: EconomyBrain
var military_brain: MilitaryBrain
var builder_brain: BuilderBrain

# Tick rate: la IA no necesita decidir cada frame
var decision_interval: float = 5.0  # Decide cada 5 segundos
var _timer: float = 0.0

func _process(delta: float) -> void:
    _timer += delta
    if _timer >= decision_interval:
        _timer = 0.0
        _make_decisions()

func _make_decisions() -> void:
    # 1. Evaluar estado económico
    var eco_priority = economy_brain.evaluate(village.data)
    
    # 2. Evaluar amenazas militares
    var mil_priority = military_brain.evaluate(village.data)
    
    # 3. Decidir qué construir
    var build_plan = builder_brain.get_next_build(village.data, eco_priority)
    
    # 4. Asignar trabajos a villagers
    _assign_jobs(eco_priority, mil_priority)
    
    # 5. Ejecutar plan de construcción
    if build_plan:
        _execute_build(build_plan)
```

### Sub-Cerebros

#### EconomyBrain
```gdscript
# scripts/ai/brains/EconomyBrain.gd
class_name EconomyBrain extends RefCounted

enum Priority { FOOD_CRITICAL, WOOD_LOW, STONE_LOW, BALANCED, SURPLUS }

func evaluate(data: VillageData) -> Priority:
    var food_per_capita = data.resources.get("food", 0) / max(data.population, 1)
    var wood = data.resources.get("wood", 0)
    
    if food_per_capita < 5: return Priority.FOOD_CRITICAL
    if wood < 20: return Priority.WOOD_LOW
    # ...
    return Priority.BALANCED

func get_ideal_job_distribution(data: VillageData) -> Dictionary:
    # Manor Lords style: % de población por trabajo
    match evaluate(data):
        Priority.FOOD_CRITICAL:
            return {"gatherer": 0.6, "lumberjack": 0.2, "builder": 0.1, "idle": 0.1}
        Priority.BALANCED:
            return {"gatherer": 0.3, "lumberjack": 0.3, "builder": 0.2, "idle": 0.2}
    return {}
```

#### BuilderBrain
```gdscript
# scripts/ai/brains/BuilderBrain.gd  
class_name BuilderBrain extends RefCounted

# Árbol de decisión para construcción (orden de prioridad)
const BUILD_ORDER: Array = [
    {"type": "stockpile", "condition": "no_storage", "priority": 100},
    {"type": "house", "condition": "pop_at_cap", "priority": 90},
    {"type": "granary", "condition": "food_overflow", "priority": 80},
    {"type": "woodcutter", "condition": "wood_low", "priority": 70},
    {"type": "barracks", "condition": "military_needed", "priority": 60},
    {"type": "palisade", "condition": "defense_low", "priority": 50},
]

func get_next_build(data: VillageData, eco: EconomyBrain.Priority) -> Dictionary:
    for plan in BUILD_ORDER:
        if _check_condition(plan.condition, data, eco):
            if data.has_resources_for(plan.type):
                var pos = _find_build_position(data, plan.type)
                if pos != Vector3.ZERO:
                    return {"type": plan.type, "position": pos}
    return {}
```

#### MilitaryBrain (Para Fase Futura)
```gdscript
# scripts/ai/brains/MilitaryBrain.gd
class_name MilitaryBrain extends RefCounted

enum Stance { PEACEFUL, DEFENSIVE, AGGRESSIVE }

var stance: Stance = Stance.PEACEFUL
var aggression: float = 0.5  # 0.0 = pacífico, 1.0 = belicoso

func evaluate(data: VillageData) -> Dictionary:
    # Evaluar si es momento de atacar, defender, o crecer
    var military_power = _count_military_units(data)
    var economy_strength = _evaluate_economy(data)
    
    if economy_strength > 0.7 and military_power > 10:
        stance = Stance.AGGRESSIVE
    elif military_power < 3:
        stance = Stance.PEACEFUL
    else:
        stance = Stance.DEFENSIVE
    
    return {"stance": stance, "units": military_power}
```

### Archivos a Crear
| Archivo | Descripción |
|---------|-------------|
| `scripts/ai/AIDirector.gd` | Coordinador principal de IA |
| `scripts/ai/brains/EconomyBrain.gd` | Decisiones económicas |
| `scripts/ai/brains/BuilderBrain.gd` | Planificación de construcción |
| `scripts/ai/brains/MilitaryBrain.gd` | Estrategia militar |
| `scripts/ai/AIVillagerAssigner.gd` | Asignación automática de trabajos |

---

## 🧩 Fase 3: Simulación Abstracta vs. Completa

> [!WARNING]
> **Rendimiento crítico**: No podemos simular 3 aldeas completas con todos los villagers en 3D a la vez.

### Solución: Dos Modos de Simulación

| Modo | Cuándo | Cómo |
|------|--------|------|
| **Full Simulation** | Isla visible al jugador | Villagers 3D reales, pathfinding, animaciones |
| **Abstract Simulation** | Isla NO visible | Solo números: producción/consumo por tick |

```gdscript
# scripts/ai/AbstractSimulator.gd
class_name AbstractSimulator extends RefCounted

## Simula una aldea IA SIN crear nodos 3D
## Solo actualiza VillageData con números

func tick(data: VillageData, delta_hours: float) -> void:
    # Producción por hora basada en población y trabajos
    var workers = data.population
    var gatherers = int(workers * 0.3)
    var lumberjacks = int(workers * 0.3)
    
    # Producción (basada en las mismas tasas que villagers reales)
    data.resources["food"] += int(gatherers * 2.0 * delta_hours)
    data.resources["wood"] += int(lumberjacks * 1.5 * delta_hours)
    
    # Consumo
    var food_consumed = int(data.population * 0.5 * delta_hours)
    data.resources["food"] = max(0, data.resources["food"] - food_consumed)
    
    # Crecimiento poblacional (si hay comida suficiente)
    if data.resources["food"] > data.population * 10:
        if randf() < 0.1 * delta_hours:  # 10% chance por hora
            data.population += 1
    
    # Construcción abstracta
    _abstract_construction(data, delta_hours)

func _abstract_construction(data: VillageData, delta_hours: float) -> void:
    # Cada N horas, la IA "construye" un edificio si tiene recursos
    if data.resources["wood"] > 50 and data.population >= data.max_population:
        data.resources["wood"] -= 30
        data.max_population += 4  # Simula una casa
```

### Transición Full ↔ Abstract
Cuando el jugador viaja a otra isla, se "materializa" la aldea IA:

```gdscript
func materialize_village(data: VillageData) -> void:
    # Spawner villagers 3D basándose en VillageData
    for i in range(data.population):
        var v = _spawn_villager_at(data.center_position + _random_offset())
        v.village_data = data
    
    # Colocar edificios basándose en data.buildings[]
    for building_info in data.buildings:
        _place_building_from_data(building_info)

func dematerialize_village(data: VillageData) -> void:
    # Guardar estado actual de vuelta a VillageData
    # Destruir todos los nodos 3D
    # Cambiar a AbstractSimulator
```

---

## 🧩 Fase 4: Personalidad de la IA

Cada aldea IA tiene una "personalidad" que afecta sus decisiones:

```gdscript
# scripts/ai/AIPersonality.gd
class_name AIPersonality extends Resource

@export var name: String = "Baron Aldric"
@export var portrait_icon: String = "👑"

## 0.0 = pacífico, 1.0 = agresivo
@export_range(0.0, 1.0) var aggression: float = 0.5

## 0.0 = despilfarrador, 1.0 = ahorrador
@export_range(0.0, 1.0) var economy_focus: float = 0.5

## 0.0 = aislacionista, 1.0 = expansionista
@export_range(0.0, 1.0) var expansion: float = 0.5

## 0.0 = trader pasivo, 1.0 = comerciante activo
@export_range(0.0, 1.0) var trade_willingness: float = 0.5

# Nombres posibles para lords IA
const LORD_NAMES: Array = [
    "Baron Aldric", "Lady Isolde", "Count Reynard",
    "Duchess Brunhild", "Lord Theron", "Baroness Elara",
]
```

---

## 🧩 Fase 5: Sistema de Combate entre Islas (Futuro)

> [!NOTE]
> Esta fase es posterior — primero hay que tener aldeas IA funcionales.

### Conceptos Clave
1. **Reclutamiento**: Convertir villagers civiles en milicia (como Manor Lords)
2. **Unidades Militares**: Spearmen, Archers, Knights
3. **Transporte Naval**: Barcos para cruzar entre islas
4. **Defensa**: Palisadas, torres, puertas (ya tienes `PalisadePlacement.gd` ✅)
5. **Asedio**: Sistema de sitio a aldeas enemigas

---

## 📋 Orden de Implementación Sugerido

```mermaid
gantt
    title Plan de Implementación - Aldeas IA
    dateFormat  YYYY-MM-DD
    section Fase 0 - Refactor
    VillageData Resource           :f0a, 2026-03-25, 3d
    Desacoplar de Singletons       :f0b, after f0a, 5d
    
    section Fase 1 - Islas
    Island Mask Generator          :f1a, after f0b, 3d
    Multi-Island Terrain           :f1b, after f1a, 4d
    NavMesh por Isla               :f1c, after f1b, 2d
    
    section Fase 2 - AI Director
    EconomyBrain                   :f2a, after f1c, 3d
    BuilderBrain                   :f2b, after f2a, 4d
    AIVillagerAssigner             :f2c, after f2b, 3d
    AIDirector Integration         :f2d, after f2c, 3d
    
    section Fase 3 - Simulación
    AbstractSimulator              :f3a, after f2d, 4d
    Materialize/Dematerialize      :f3b, after f3a, 5d
    
    section Fase 4 - Personalidad
    AIPersonality Resource         :f4a, after f3b, 2d
    UI: Diplomacia básica          :f4b, after f4a, 3d
    
    section Fase 5 - Combate
    Sistema Militar                :f5a, after f4b, 7d
    Transporte Naval               :f5b, after f5a, 5d
    Asedio y Batallas              :f5c, after f5b, 7d
```

---

## 🗂️ Estructura de Carpetas Final

```
scripts/
├── ai/                          # 🆕 TODO NUEVO
│   ├── AIDirector.gd            # Coordinador de IA
│   ├── AIPersonality.gd         # Personalidad del lord IA
│   ├── AbstractSimulator.gd     # Simulación sin 3D
│   ├── AIVillagerAssigner.gd    # Asignación de trabajos
│   └── brains/
│       ├── EconomyBrain.gd      # Decisiones económicas
│       ├── BuilderBrain.gd      # Planificación de construcción
│       └── MilitaryBrain.gd     # Estrategia militar
├── village/                     # 🆕 TODO NUEVO
│   ├── VillageData.gd           # Datos de una aldea
│   ├── VillageBase.gd           # Nodo coordinador base
│   ├── PlayerVillage.gd         # Aldea del jugador
│   └── AIVillage.gd             # Aldea controlada por IA
├── world/
│   ├── IslandGenerator.gd       # 🆕 Generador de islas
│   └── WorldGenerator3D.gd      # Modificado: usa island mask
└── ... (existentes sin cambio)
```

---

## ⚡ Tips de Performance

| Técnica | Para qué |
|---------|----------|
| **Abstract Simulation** | Aldeas no visibles solo son números, 0 costo GPU |
| **Staggered AI Ticks** | El AIDirector decide cada 5s, no cada frame |
| **LOD por Distancia** | Islas lejanas: solo silueta, sin villagers |
| **Materialize on Visit** | Solo spawner 3D cuando el jugador viaja a la isla |
| **Shared MultiMesh** | Los resources de cada isla usan su propio MultiMesh pool |

---

## 🎯 Resumen: ¿Qué hace que la IA "tenga vida propia"?

1. **EconomyBrain** → Decide qué recursos priorizar según escasez
2. **BuilderBrain** → Construye en orden lógico (almacén → casas → granero → defensas)
3. **AIVillagerAssigner** → Redistribuye trabajadores según necesidad
4. **AbstractSimulator** → La aldea crece aunque el jugador no la vea
5. **AIPersonality** → Cada lord IA tiene estrategia diferente (agresivo vs pacífico)
6. **MilitaryBrain** → Decide cuándo atacar basado en fuerza y economía

> La aldea IA usa **las mismas reglas** que el jugador — no hace trampas. Solo automatiza las decisiones.
