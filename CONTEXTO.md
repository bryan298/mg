# 🏰 Medieval Village 3D — Contexto Completo del Proyecto

> **Última actualización**: 26 de Marzo 2026
> **Leer este documento PRIMERO** antes de hacer cualquier cambio en el proyecto.

---

## 📌 Resumen Ejecutivo

Medieval Village 3D es un **simulador medieval de supervivencia y gestión** inspirado en *Manor Lords* y *Farthest Frontier*, desarrollado en **Godot 4.6** con **GDScript**. El jugador administra una aldea con aldeanos 3D autónomos que recolectan recursos, construyen edificios, cultivan alimentos, cazan animales y se defienden de lobos y bandidos. El mundo es un **archipiélago de 5 islas** generado proceduralmente con terreno de 1000×1000 celdas (cell_size 1.5 = ~1500m de mundo), biomas, ríos, lagos, arrecifes costeros, un océano dinámico con olas Gerstner y **Fog of War**.

### Escala del Proyecto (Marzo 2026)
| Métrica | Valor |
|:---|:---|
| Scripts GDScript (`.gd`) | ~120 archivos |
| Líneas de código | ~35,300 LOC |
| Modelos 3D (`.glb`) | ~54 assets |
| Shaders (`.gdshader`) | 4 (grass_blade, lake_water, ocean_water, stylized_foliage) |
| Tests unitarios | 9 archivos en `test/unit/` |
| Tests integración | `test/integration/` (directorio preparado) |
| GDExtension C++ | 3 módulos (villager_needs, world_gen, register_types) |

---

## 🗂️ Estructura del Proyecto

```
medieval_village3d/
├── project.godot                  # Config principal (Godot 4.6)
├── CONTEXTO.md                    # ⭐ ESTE ARCHIVO — contexto completo
├── CHANGELOG.md                   # Historial de cambios
├── AI_ISLANDS_ROADMAP.md          # Roadmap futuro: islas con aldeas IA
├── AI_VILLAGE_PLAN.md             # Plan detallado de aldeas IA
├── .gutconfig.json                # Config de GUT test framework
│
├── scenes/
│   ├── Main.tscn                  # Escena principal del juego
│   ├── MainMenu.tscn              # Menú principal
│   └── HUD.tscn                   # Interfaz de usuario
│
├── scripts/
│   ├── autoload/                  # ⭐ Singletons globales (8 archivos)
│   ├── core/                      # Lógica central (Main, Camera, EntityTracker, LordMode, MovementUtils)
│   ├── buildings/                 # Sistema de construcción (16 scripts)
│   ├── entities/
│   │   ├── villagers/             # Aldeanos: Villager3D + Manager + MultiMesh
│   │   │   ├── helpers/           # ⭐ Helpers delegados (6 archivos)
│   │   │   └── states/            # ⭐ Estados de IA (27 archivos)
│   │   └── wildlife/              # Ciervos (Deer3D, DeerManager3D)
│   ├── enemies/                   # Lobos y Bandidos
│   │   └── helpers/               # WolfCombat helper
│   ├── combat/                    # Sistema de combate (AlarmSystem, Flechas, Armas, ThreatManager, CombatData)
│   ├── farming/                   # Sistema agrícola (5 scripts)
│   ├── food/                      # Base de datos de comida + FoodManager
│   ├── village/                   # VillageData (abstracción multi-aldea)
│   ├── data/                      # JobRegistry (catálogo de trabajos)
│   ├── ui/                        # HUD, Minimap, SelectionManager, MainMenu
│   │   ├── helpers/               # ⭐ 8 helpers: BuildMenu, CombatPanel, FarmPanel,
│   │   │                          #    Notifications, PanelHelper, PauseMenu,
│   │   │                          #    SelectionVisuals, SpeedControls
│   │   └── animations/            # (vacío - animaciones procedurales en código)
│   ├── world/                     # Generación del mundo
│   │   ├── IslandGenerator.gd     # ⭐ NUEVO: Generador de archipiélago 5 islas
│   │   ├── terrain/               # Decoraciones: beach, cloud, grass, lake, tree, seabed
│   │   ├── resources/             # Managers: BerryPatch, Rock, Tree, ResourceMarker3D
│   │   ├── helpers/               # WorldMapFog (Fog of War)
│   │   └── Atmosfera/             # DayNightCycle3D, WeatherSystem, SeasonVisuals
│   ├── ocean/                     # ⭐ Sistema de océano completo
│   │   ├── OceanManager.gd        # Coordinador: mesh, máscara, SeaState, API
│   │   ├── OceanWaves.gd          # Cálculos Gerstner CPU (sync con shader)
│   │   └── IslandWaveManager.gd   # ⭐ NUEVO: 120 olas individuales con física real
│   └── tools/                     # Scripts utilitarios + generadores Python
│
├── assets/
│   ├── buildings/                 # Modelos .glb de edificios (12 modelos)
│   ├── characters/                # Modelos .glb (villager male/female, deer, wolf×3)
│   ├── resources/                 # Modelos .glb de pilas y árboles (~19 modelos)
│   ├── structures/                # Modelos .glb de estructuras (wolf_den)
│   ├── kenney/                    # Assets de Kenney (library externa)
│   ├── fonts/                     # Fuentes
│   ├── shaders/                   # 4 shaders: grass_blade, lake_water, ocean_water, stylized_foliage
│   └── ui/                        # Assets de UI
│
├── gdextension/                   # ⭐ Extensiones C++ nativas
│   └── src/
│       ├── villager_needs.cpp/h   # Sistema de necesidades en C++ (performance)
│       ├── world_gen.cpp/h        # Generación de terreno en C++ (performance)
│       └── register_types.cpp/h   # Registro de tipos GDExtension
│
├── test/
│   ├── unit/                      # Tests unitarios GUT (9 archivos)
│   └── integration/               # Tests de integración (preparado)
│
├── addons/
│   └── gut/                       # GUT Test Framework (addon)
│
└── .agents/
    └── workflows/                 # Workflows de IA
        ├── add-feature.md         # Cómo agregar features nuevas
        ├── fix-bug.md             # Cómo corregir bugs
        ├── run-tests.md           # Cómo ejecutar tests
        ├── reglas.md              # Reglas del proyecto
        ├── contexto.md            # Puntero a este archivo
        ├── auditoria.md           # Auditoría módulo (Parte 1)
        ├── auditoria-parte2.md    # Auditoría módulo (Parte 2)
        ├── auditoria-parte3.md    # Auditoría módulo (Parte 3)
        └── godot-buenas-practicas.md  # Convenciones GDScript
```

---

## 🏷️ Groups de Godot (Importantes para buscar nodos)

| Group | Quién lo usa | Para qué |
|:---|:---|:---|
| `"villagers"` | `Villager3D` | EntityTracker, detección, conteo de población |
| `"wolves"` | `Wolf3D` | EntityTracker, detección de amenazas |
| `"deer"` | `Deer3D` | EntityTracker, caza |
| `"bandits"` | `Bandit3D` | EntityTracker, sistema de alarma |
| `"world"` | `WorldGenerator3D` | Localizar el generador del mundo |
| `"resource_piles"` | Pilas de recursos (Node3D) | Aldeanos buscan pilas para recoger |
| `"lake_water"` | Decoración de lagos | Shader de agua |
| `"ocean_water"` | OceanManager meshes | Shader de océano |
| `"berry_markers"` | Markers de arbustos | HUD/minimap |
| `"deposit_markers"` | Markers de depósitos | HUD/minimap |

---

## 📡 Señales Principales (GameManager3D)

El `GameManager3D` es el bus de eventos central. Estas señales son escuchadas por todo el juego:

```gdscript
signal resources_changed(resources: Dictionary)  # Cada vez que cambian los recursos globales
signal population_changed(count: int)             # Cambio de población
signal day_changed(day: int)                      # Nuevo día
signal hour_changed(hour: float)                  # Cada hora de juego
signal villager_died(villager_name: String)        # Muerte de un aldeano
signal game_notification(message: String, type: String)  # Notificaciones UI ("info", "warning", "danger")
signal season_changed(new_season: int, old_season: int)  # Cambio de estación
signal game_over                                  # Todos los aldeanos murieron
```

---

## ⚙️ Autoloads (Singletons Globales)

Los autoloads se cargan automáticamente al iniciar el juego. Están definidos en `project.godot`:

| Autoload | Script | Responsabilidad |
|:---|:---|:---|
| **GameManager3D** | `scripts/autoload/GameManager3D.gd` | Reloj del juego (día/hora/estación), recursos globales, población, game over |
| **EntityTracker** | `scripts/core/EntityTracker.gd` | Spatial Hash Grid O(1) para detección de entidades cercanas |
| **EventLog** | `scripts/autoload/EventLog.gd` | Registro de eventos del juego |
| **SaveManager** | `scripts/autoload/SaveManager.gd` | Save/Load de partidas (serialización completa) |
| **LoadingOverlay** | `scripts/autoload/LoadingOverlay.gd` | Pantalla de carga con progreso |
| **Services** | `scripts/autoload/Services.gd` | ⭐ **Service Locator** — inyección de dependencias central |
| **UITheme** | `scripts/autoload/UITheme.gd` | Tema visual del juego |
| **GraphicsConfig** | `scripts/autoload/GraphicsConfig.gd` | Configuración gráfica (calidad, sombras) |

### Services — Patrón de Inyección de Dependencias

`Services` es el **patrón más importante** del proyecto. Cachea referencias a todos los managers y las inyecta en los nodos:

```gdscript
# En cualquier script de entidad:
func _ready() -> void:
    var svc = get_node_or_null("/root/Services")
    if svc:
        svc.inject(self)  # Auto-inyecta: _gm, _vm, _bm, fm, tm, rm, bpm, etc.
```

**Mapeo de inyección estándar:**
| Variable inyectada | Servicio | Nodo fuente |
|:---|:---|:---|
| `_gm` | `game_manager` | `/root/GameManager3D` |
| `_vm` | `villager_manager` | `/root/Main/VillagerManager` |
| `_bm` | `building_manager` | `/root/Main/BuildingManager` |
| `fm` | `food_manager` | `/root/Main/FoodManager` |
| `tm` | `tree_manager` | `/root/Main/TreeManager` |
| `rm` | `rock_manager` | `/root/Main/RockManager` |
| `bpm` | `berry_patch_manager` | `/root/Main/BerryPatchManager` |
| `_ws` | `weather_system` | `/root/Main/WeatherSystem` |
| `_world` | `world_generator` | Group `"world"` o `/root/Main/WorldGenerator` |
| `_tracker` | `entity_tracker` | `/root/EntityTracker` |
| `road_placer` | `road_placement` | `/root/Main/RoadPlacement` |
| `_ocean` | `ocean_manager` | `/root/Main/OceanManager` |

**Servicios adicionales registrados (sin mapeo default):**
| Servicio | Nodo fuente |
|:---|:---|
| `deer_manager` | `/root/Main/DeerManager` |
| `wolf_manager` | `/root/Main/WolfManager` |
| `bandit_manager` | `/root/Main/BanditManager` |
| `alarm_system` | `/root/Main/AlarmSystem` |
| `farm_manager` | `/root/Main/FarmManager` |
| `build_placement` | `/root/Main/BuildPlacement` |
| `plot_placement` | `/root/Main/PlotPlacement` |
| `construction_manager` | Extraído de `BuildingManager._construction` |
| `player_village` | `GameManager3D.player_village` |

---

## 🧠 Arquitectura de IA de Aldeanos

### Composición Helper-Based

`Villager3D.gd` (~645 líneas) delega a 6 helpers instanciados en `_ready()`:

```
Villager3D (CharacterBody3D)
├── VillagerDecision   → Lógica de decisión (prioridad de necesidades)
├── VillagerFood       → Consumo, raciones, interacción con almacenes
├── VillagerWork       → Recolección, tala, depósito de inventario
├── VillagerVisual     → Modelos GLB, animaciones, labels 3D
├── VillagerCombat     → Detección de lobos, milicia, muerte
└── VillagerMovement   → Navegación, rutas por caminos, detección de agua
```

### State Machine (27 estados)

Todos los estados heredan de `VillagerState` (RefCounted):

```
VillagerState (base)
│  get_bm()  get_alarm()  get_efficiency()  notify()  walk_toward()
│
├── WorkerState (extracción de recursos del mundo)
│   ├── LumberjackState    (leñador → wood)
│   ├── MinerState         (minero → stone / iron_ore)
│   └── ForagerState       (recolector → berries)
│
├── CrafterState (transformación en edificios — GENÉRICO)
│   └── handles: sawmill, charcoal_kiln, smokehouse, smelter, blacksmith
│
├── HunterState           (caza → raw_meat)
├── FarmerState            (agricultura — lógica propia)
├── ConstructionState      (construcción — hauling + building)
├── WatchmanState          (vigilancia — torres)
├── MilitiaState           (combate — rally/patrol/engage/fight/retreat)
├── WalkingHomeState       (retorno a casa por la noche)
├── SleepingState          (dormir — regeneración de energía)
├── EatingState            (comer — consume food del almacén)
├── WaterState             (beber agua — va a fuente/río)
├── FetchingFoodState      (ir a buscar comida)
├── FetchingHomeState      (llevar recursos a la casa)
├── GatheringState         (recoger pilas del suelo)
├── FleeingWolfState       (huir de lobos)
├── HomelessRestingState   (descansar sin casa)
├── ExhaustedState         (agotamiento extremo)
├── IdleState              (esperando decisión)
├── WanderingState         (caminando sin rumbo)
├── DepositingState        (depositando recursos)
├── RestingSitState        (descanso sentado)
├── SocializingState       (socializar con otros)
└── OrderedTaskState       (tarea ordenada por el jugador)
```

### LOD System (Niveles de Detalle)

Los aldeanos tienen 3 niveles de LOD basados en distancia a la cámara:
- **LOD 0**: Full simulation — move_and_slide, animaciones completas, AI cada 4 frames
- **LOD 1**: Simplified — movimiento manual, animación procedural simplificada, AI cada 4 frames
- **LOD 2**: Minimal — AI cada 8 frames, delta×8, sin animación, movimiento manual

### Staggered AI Updates

La IA pesada se ejecuta **cada 4 frames** (LOD 0/1) o **cada 8 frames** (LOD 2). Cada aldeano tiene un offset basado en su `instance_id` para distribuir la carga:

```gdscript
var frame: int = Engine.get_physics_frames()
var my_offset: int = get_instance_id() % 4
var is_ai_frame: bool = (frame % 4) == my_offset
```

### Traits de Aldeanos

Cada aldeano nace con un trait aleatorio (definido en `VillagerNeedsCpp::Trait`):

| Trait | Efecto |
|:---|:---|
| `NORMAL` | Sin modificadores |
| `EARLY_BIRD` | Duerme 18:00→5:00, trabaja más temprano |
| `NIGHT_OWL` | Duerme 22:00→9:00, trabaja más tarde |
| `GLUTTON` | Consume más comida |
| `SOCIABLE` | Bonus de felicidad por población |
| `HARD_WORKER` | Colapsa por energía a 12 (no 20), trabaja más |

### VillagerNeedsCpp — Interface C++ (GDExtension)

Las necesidades de cada aldeano son calculadas en C++ nativo para rendimiento. Propiedades expuestas a GDScript:

```
Propiedades principales:
  health, energy, happiness, hunger, thirst, warmth (double, 0-100)
  is_alive (bool)
  age (double), age_category (String)
  is_sick, sickness_type, sickness_timer, is_contagious
  villager_trait (enum Trait)
  days_without_food (int)
  cause_of_death (String)
  food_variety_bonus (double)
  is_pregnant, pregnancy_timer, gave_birth

Métodos principales:
  tick(state, delta, is_night, season, has_home, has_job, home_has_firewood, home_quality, population, is_raining)
  feed(amount), drink(amount)
  register_meal(food_type)
  get_speed_multiplier() -> double
  age_one_day() -> String
  try_pregnancy(), advance_pregnancy()
  add_mood_buff(name, amount, duration)
```

---

## 🏗️ Sistema de Construcción

### Catálogo Central: `BuildingData3D.gd`

Todos los edificios están definidos en el diccionario `CATALOG` con esta estructura:

```gdscript
"building_type": {
    "name": "Nombre en Español",
    "icon": "🏠",
    "description": "...",
    "cost": {"wood": 20, "stone": 10},
    "build_time": 30.0,
    "workers": 2,           # Máximo de trabajadores
    "max_count": -1,        # -1 = ilimitado
    "housing": 0,           # Capacidad de vivienda
    "storage": {"wood": 100, "stone": 100},
    "job_type": "lumberjack",
    # Para edificios de producción:
    "input": {"wood": 3},
    "output": {"charcoal": 1},
    "craft_time": 8.0,
    "skill": "smelting",
}
```

### Edificios existentes (principales)
- **camp** — Campamento base, almacenamiento inicial
- **hut** — Choza (housing 2)
- **house** — Casa (housing 4)
- **stone_house** — Casa de piedra (housing 6)
- **storehouse** — Almacén grande
- **granary** — Granero (almacena comida)
- **woodcutter_lodge** — Cabaña del leñador
- **stone_mason** — Cantera
- **forager_hut** — Cabaña del recolector
- **sawmill** — Aserradero (wood → planks)
- **charcoal_kiln** — Horno de carbón (wood → charcoal)
- **smokehouse** — Ahumadero (raw_meat → smoked_meat)
- **smelter** — Fundición (iron_ore + charcoal → iron_ingot)
- **blacksmith** — Herrería (iron_ingot + charcoal → tools)
- **watchtower** — Torre de vigilancia
- **well** — Pozo
- **farm** — Granja (usa FarmManager, no CrafterState)
- **palisade** — Empalizada defensiva
- **gate** — Puerta de empalizada

### Arquitectura de Construcción

El sistema de construcción está **descompuesto** en scripts especializados:

| Script | Líneas | Responsabilidad |
|:---|:---|:---|
| `BuildingManager3D.gd` | ~500 | Coordinador central de edificios |
| `ConstructionManager.gd` | ~512 | ⭐ Lógica de construcción extraída (hauling, fases) |
| `BuildPlacement.gd` | ~400 | Colocación de edificios (ghost, snap, validación) |
| `BuildingVisuals.gd` | ~1050 | Modelos procedurales de edificios |
| `BuildingSerializer.gd` | ~240 | Serialización de edificios (Save/Load) |
| `BuildingQueries.gd` | ~106 | Consultas sobre edificios (búsqueda de almacenes) |
| `BuildingProgressUI.gd` | ~160 | Barras de progreso de construcción |
| `PlotPlacement.gd` | ~450 | Sistema de plots (lotes Manor Lords) |
| `PlotVisuals.gd` | ~250 | Visuales de plots |
| `RoadPlacement.gd` | ~1060 | Sistema de caminos |
| `PalisadePlacement.gd` | ~710 | Sistema de empalizadas |
| `GateController.gd` | ~120 | Controlador de puertas |
| `ConstructionSite.gd` | ~70 | Datos de sitio de construcción |
| `BuildingInstance.gd` | ~60 | Datos de instancia de edificio |

### Fases de Construcción
1. **Blueprint** → Fantasma transparente (25% opacidad)
2. **Delivering** → Aldeanos llevan materiales al sitio
3. **Building** → Constructores trabajan (hasta 3)
4. **Complete** → Edificio funcional con visuales finales

### Visuales Procedurales
**No hay modelos GLB para edificios.** Todos se generan proceduralmente en `BuildingVisuals.gd` (~1050 líneas) usando BoxMesh, CylinderMesh, etc. con materiales como `StandardMaterial3D`.

---

## 🌍 Generación del Mundo

### Archipiélago de 5 Islas

El mundo es un **archipiélago** con 5 islas generadas proceduralmente por `IslandGenerator.gd`:

| Isla | Tipo | Bioma | Lord IA | Personalidad |
|:---|:---|:---|:---|:---|
| 0 | Jugador | Temperate | — | — |
| 1 | IA | Forest | Lord Aldric | Agresivo, expansionista |
| 2 | IA | Arid | Lady Isolde | Pacífica, económica |
| 3 | IA | Highland | Count Reynard | Equilibrado |
| 4 | IA | Swamp | Duchess Brunhild | Muy agresiva |

**IslandGenerator** (RefCounted):
- Coordenadas normalizadas (0.0–1.0) con posiciones preset
- Variación aleatoria por seed para cada isla
- `get_island_mask()` — máscara smoothstep con noise costero
- `get_nearest_island_id()` — isla más cercana a un punto
- `get_biome_at()` — bioma de la isla

### WorldGenerator3D.gd (~1035 líneas — archivo más grande)

- **Terreno**: grid_size=1000 × cell_size=1.5 = ~1500m de mundo real
- **Altura**: Domain-warped noise con peaks, erosión, plateaus
- **Biomas**: Meadow, Forest, Pine Forest, Highlands, Wetland (por isla)
- **Agua**: Ríos con curvas sinusoidales + lagos lobulados (flood-fill clasificación)
- **Decoraciones**: Árboles, césped, nubes, playa, arrecife — todo con MultiMesh batching

### Perfil Costero (Beach → Reef → Drop-off)

Cada isla tiene un perfil costero realista con 3 zonas:
```
island_mask > 0.35  → Tierra normal
island_mask 0.25-0.35 → Transición playa → arrecife (lerpf suave)
island_mask 0.12-0.25 → ⭐ SHELF: Plataforma de arrecife poco profunda (-1.2m)
island_mask 0.10-0.12 → Pared vertical (drop-off) → abismo (-14m)
island_mask < 0.10  → Fondo oceánico (-14m)
```

### Terrain Chunks y Optimización de Colisión

- **6×6 chunks** de terreno con SurfaceTool
- Celdas bajo `sea_level - 3.0` se omiten del mesh (ocultas por OceanManager)
- **Solo chunks dentro de 350u del jugador** generan trimesh collision (ahorra ~400ms)
- NavMesh horneado con `cell_size=1.5`, `agent_height=1.8`, `max_slope=45°`

### GDExtension Nativa (C++)

Los cálculos pesados están en C++ para máximo rendimiento:
- `VillagerNeedsCpp` — Tick de necesidades (hambre, sed, energía, salud, felicidad)
- `WorldGenCpp` — Cálculos de altura del terreno y noise

### Sistemas del Mundo
| Sistema | Script | Función |
|:---|:---|:---|
| **Fog of War** | `WorldMapFog.gd` | Niebla opaca que se revela con movimiento de unidades |
| **Day/Night** | `DayNightCycle3D.gd` | Ciclo día/noche con iluminación dinámica |
| **Weather** | `WeatherSystem.gd` | Lluvia, nieve, efectos climáticos |
| **Seasons** | GameManager3D | 4 estaciones, 7 días cada una (28 días = 1 año) |
| **SeasonVisuals** | `SeasonVisuals.gd` | ⭐ Transiciones visuales estacionales (follaje, nieve, iluminación) |
| **NavMesh** | `NavMeshGenerator.gd` | Navegación para AI |
| **SeabedDecoration** | `seabed_decoration.gd` | ⭐ Corales, rocas y algas en arrecife |

### Tiempo del Juego
```
1 hora de día = 20 segundos reales
1 hora de noche = 9 segundos reales
Amanecer: 6:00  |  Anochecer: 20:00
1 estación = 7 días  |  1 año = 28 días
```

---

## 🌿 Sistema de Estaciones Visuales (SeasonVisuals)

`SeasonVisuals.gd` (~360 líneas) maneja transiciones graduales entre estaciones:

**Efectos por estación:**
| Estación | Follaje | Pinos | Pasto | Sol | Niebla | Nieve |
|:---|:---|:---|:---|:---|:---|:---|
| 🌸 Primavera | Verde claro | Verde | Verde brillante | Cálido | Suave | Derritiéndose |
| ☀️ Verano | Verde oscuro | Verde oscuro | Verde | Intenso | Mínima | No |
| 🍂 Otoño | Naranja/Marrón | Verde oscuro | Marrón | Atardecer | Media | Inicio tardío |
| ❄️ Invierno | Marrón/Gris | Verde nevado | Blanco | Frío/Azulado | Densa | Cobertura total |

**Mecánicas:**
- **Transiciones suaves**: Los colores de follaje, iluminación y niebla interpolan gradualmente (no salto instantáneo)
- **Shader `stylized_foliage.gdshader`**: Permite tintear follaje + caída de hojas vía dithering
- **Nieve acumulada**: Se acumula gradualmente sobre pinos en invierno, se derrite en primavera
- **Caída de hojas**: En otoño tardío, las hojas de roble se dithean hasta desaparecer
- **Serializable**: `serialize()`/`deserialize()` para Save/Load

---

## 🪸 Sistema de Arrecife Costero (SeabedDecoration)

`seabed_decoration.gd` (~474 líneas) genera decoración submarina en la zona del shelf:

**Elementos procedurales:**
| Tipo | Cantidad | Meshes | Colores |
|:---|:---|:---|:---|
| Corales | ~600 | 4 tipos (tubular, abanico, pirámide, esférico) | Naranja, amarillo, fucsia, amarillo vivo |
| Rocas submarinas | ~350 | 3 tamaños (S/M/L) | Gris variado |
| Algas/Plantas | ~500 | 2 tipos (corta, larga) | Verde mar, oscuro, brillante, teal |

**Mecánicas:**
- **Heightmap-based placement**: Solo se colocan en zona shelf (profundidad 0.1–1.8m bajo sea_level)
- **Verificación de tierra cercana**: Solo coloca objetos que tengan tierra a ≤8 celdas (shelf real, no mar abierto)
- **MultiMesh batching**: Cada tipo de mesh tiene su MultiMeshInstance3D
- **Streaming por isla**: Las islas lejanas (>250u) se descargan para ahorrar memoria
- **Thread para generación**: Islas remotas se generan en background thread

---

## 🌊 Sistema de Océano

### OceanManager.gd (~405 líneas)

El océano usa **Gerstner waves sincronizadas CPU/GPU**: la misma fórmula de olas corre en GDScript (para barcos) y en el shader (para visuales). Esto garantiza que los barcos floten exactamente donde se ve el agua.

**Arquitectura:**
- `OceanWaves.gd` (RefCounted, ~152 líneas) — Cálculos de olas Gerstner en CPU
- `OceanManager.gd` (Node3D, ~405 líneas) — Coordinador: mesh planar, máscara, SeaState, API
- `IslandWaveManager.gd` (RefCounted, ~340 líneas) — ⭐ Olas individuales con física real
- `ocean_water.gdshader` — Shader con Gerstner, SSS, whitecaps, shore waves, horizon fog

**Meshes del Océano:**
| Mesh | Tamaño | Subdivisiones | Uso |
|:---|:---|:---|:---|
| OceanWorld | grid × 1.15 | ~290×290 | Océano visible (con máscara) |
| OceanHorizon | grid × 12 | 80×80 | Horizonte infinito |

**Máscara RGBA (Chamfer Distance + Blur):**
- **R**: Distancia normalizada a tierra (0=tierra, 1=mar abierto, max 60u)
- **G**: 0=lago, 1=océano (excluir agua interior)
- **B**: Altura del terreno normalizada (para foam en costa)
- Blur 3×3 para suavizar escalones del chamfer distance

### IslandWaveManager — Olas Individuales con Física Real

Gestiona **120 olas individuales** por archipiélago con física oceanográfica realista:

**Física de olas:**
- **Shoaling**: Las olas crecen al acercarse a la costa (×1.8 max)
- **Breaking**: Solo cuando H > 0.8 × depth y distance < 12m
- **Wave Sets**: Grupos de 3-7 olas con ángulos similares (40% de probabilidad)
- **Distribución de tamaño**: 70% pequeñas (0.3-1.2m), 20% medianas (1.2-2.5m), 10% grandes (2.5-4.0m)

**Wave Field Texture** (256×256 RG8):
- **R**: Altura del oleaje (0.5 = neutral, >0.5 = cresta)
- **G**: Espuma (breaking waves + crest foam)
- Actualizada cada 3 physics frames

**SeaState (6 niveles):**
| Estado | wave_scale | Foam | Uso |
|:---|:---|:---|:---|
| CALM | 0.25 | 2% | Mar tranquilo |
| LIGHT_CHOP | 0.5 | 10% | Brisa suave |
| MODERATE | 1.0 | 25% | Normal |
| ROUGH | 1.6 | 50% | Lluvia fuerte |
| STORM | 2.5 | 80% | Tormenta |
| HURRICANE | 3.5 | 100% | Huracán |

**Integración con WeatherSystem**: `_on_weather_changed()` ajusta automáticamente el sea_state según intensidad de lluvia.

**API pública (para barcos futuros):**
```gdscript
_ocean.get_wave_height(x, z) → float   # Altura Y absoluta
_ocean.get_wave_normal(x, z) → Vector3 # Normal de superficie (pitch/roll)
_ocean.get_wave_displacement(x, z) → Vector3 # Desp. Gerstner 3D completo
_ocean.get_wave_steepness(x, z) → float # Steepness en un punto
_ocean.is_ocean_at(x, z) → bool        # ¿Hay océano aquí?
_ocean.set_sea_state(SeaState)          # Cambiar estado del mar
```

---

## 🍖 Sistema de Recursos

### Tipos de Recursos
| Recurso | Fuente | Almacenamiento |
|:---|:---|:---|
| `wood` | Leñadores / pilas iniciales | Camp, Storehouse |
| `stone` | Mineros / pilas iniciales | Camp, Storehouse |
| `berries` | Recolectores / arbustos | Camp, Granary |
| `raw_meat` | Cazadores (ciervos) | Camp, Granary |
| `smoked_meat` | Ahumadero (raw_meat) | Camp, Granary |
| `bread` | Panadería futura | Camp, Granary |
| `apple` | Recolectores | Camp, Granary |
| `vegetable` | Granjas | Camp, Granary |
| `wheat_grain` | Granjas | Camp, Granary |
| `charcoal` | Horno (wood) | Storehouse |
| `planks` | Aserradero (wood) | Storehouse |
| `iron_ore` | Mineros | Storehouse |
| `iron_ingot` | Fundición (iron_ore + charcoal) | Storehouse |
| `tools` | Herrería (iron_ingot + charcoal) | Storehouse |
| `water` | Pozos / ríos | Concepto, no físico |

### Cadena de Producción Completa
```
🌲 Leñador     → wood
🪵 wood        → 🪚 Aserradero  → planks
🪵 wood        → 🔥 Horno carbón → charcoal
⛏️ Minero      → iron_ore / stone
iron_ore + charcoal → 🫕 Fundición → iron_ingot
iron_ingot + charcoal → ⚒️ Herrería → tools
🫐 Recolector  → berries
🌾 Granja      → wheat_grain / vegetable / pumpkin
🦌 Cazador     → raw_meat
raw_meat       → 🏚️ Ahumadero → smoked_meat
```

### ResourceManager — Lógica de Almacenamiento

Los recursos **NO** existen como número global suelto. Todo se almacena **dentro de edificios** (`building.stored`). `ResourceManager` recalcula los totales sumando el stored de todos los edificios activos.

```gdscript
# Los recursos globales son la SUMA de todos los edificios
func recalc_resources() -> void:
    var totals = {}
    for b in bm.placed_buildings:
        for key in b.stored:
            totals[key] += b.stored[key]
    _gm.resources = totals
```

---

## 🦌 Fauna Silvestre

### Ciervos (Deer3D / DeerManager3D)
- **DeerManager3D** (~451 líneas): Spawning en `deer_zones`, object pooling, ciclo de vida
- **Deer3D** (~400 líneas): Pastoreo, huida de lobos/aldeanos, caza por HunterState
- Modelos: `deer.glb` con animaciones
- Spawning: Zonas definidas por WorldGenerator3D cerca de bosques

### Lobos (Wolf3D / WolfManager3D)
- **WolfManager3D** (~340 líneas): Spawning periódico, object pooling
- **Wolf3D** (~678 líneas): Caza ciervos, ataca aldeanos, guarida
- **WolfCombat** helper: Lógica de combat
- Modelos: `wolf_normal.glb`, `wolf_alpha.glb`, `wolf_pup.glb`, `wolf_den.glb`

### Bandidos (Bandit3D / BanditManager3D)
- Spawning: Oleadas controladas por BanditManager3D
- Comportamiento: Atacan la aldea
- Combate: Más peligrosos que lobos, requieren milicia

---

## ⚔️ Sistema de Combate

| Script | Líneas | Función |
|:---|:---|:---|
| `AlarmSystem.gd` | ~210 | Detecta amenazas, recluta milicia automáticamente |
| `CombatData.gd` | ~173 | Datos de combate (daño, rango, velocidad ataque) |
| `ThreatManager.gd` | ~120 | Gestión de amenazas activas |
| `ArrowProjectile.gd` | ~200 | Proyectiles de flechas |
| `WeaponMeshes.gd` | ~170 | Meshes procedurales de armas |
| `BanditArrowIndicator.gd` | ~110 | Flechas indicadoras en el HUD |

---

## 🎮 Controles, Cámara y Selección

### Input Mapping (project.godot)
| Acción | Tecla |
|:---|:---|
| `camera_forward` | W |
| `camera_back` | S |
| `camera_left` | A |
| `camera_right` | D |
| `camera_zoom_in` | Mouse Wheel Up |
| `camera_zoom_out` | Mouse Wheel Down |
| `camera_rotate` | Mouse Middle Button |
| `select` | Mouse Left Click |

### RTSCamera.gd
Cámara estilo RTS con pan (WASD), zoom (scroll), y rotación orbital (botón medio).

### SelectionManager.gd — Selección y Órdenes

Permite seleccionar aldeanos con **box select** (arrastrar click izquierdo) y darles órdenes con **click derecho**:
- **Mover**: Click derecho en terreno vacío → aldeanos caminan allá
- **Talar**: Click derecho cerca de un árbol → `OrderedTaskState("chop")`
- **Minar**: Click derecho cerca de un depósito → `OrderedTaskState("mine")`
- **Recolectar**: Click derecho cerca de arbustos → `OrderedTaskState("gather")`
- Estados protegidos (milicia, vigía, huida) **no** reciben órdenes

### LordMode.gd — Vista en Tercera Persona

Permite al jugador caminar el mundo en **tercera persona** como un "Lord":
- **Activar/Desactivar**: Toggle desde HUD (tecla o botón)
- **Controles**: WASD para caminar, mouse para rotar cámara, Shift para correr, ESC para salir
- Crea un `CharacterBody3D` temporal con el modelo del aldeano
- Desactiva RTSCamera y activa cámara orbital en tercera persona

---

## 🌾 Sistema de Agricultura

| Script | Líneas | Función |
|:---|:---|:---|
| `FarmManager.gd` | ~817 | Manager central de granjas |
| `FarmInstance.gd` | ~20 | Instancia individual de granja |
| `FarmPlot.gd` | ~30 | Parcela de cultivo |
| `FarmVisuals.gd` | ~300 | Visuales de cultivos |
| `CropDatabase.gd` | ~150 | Catálogo de cultivos |

### Cultivos Disponibles (CropDatabase.CROPS)
| Cultivo | Icono | Estaciones | Días | Produce | Rotación |
|:---|:---|:---|:---|:---|:---|
| `wheat` | 🌾 | Spring, Summer | 3 | `wheat_grain` (3-5) | grain |
| `carrot` | 🥕 | Spring, Summer, Autumn | 2 | `vegetable` (2-4) | root |
| `cabbage` | 🥬 | Spring, Autumn | 2 | `vegetable` (2-4) | leafy |
| `pumpkin` | 🎃 | Summer, Autumn | 4 | `pumpkin_food` (1-2) | fruit |

**Mecánicas de agricultura:**
- **Rotación de cultivos**: Rotar categoría da +15% yield, monocultivo da -20% acumulativo
- **Estaciones**: Solo se puede plantar en estaciones válidas
- **Fertilidad**: Cada cultivo consume fertilidad del suelo
- **Plagas**: Probabilidad diaria de plaga (4-8%)
- **Riego**: Necesidad de agua variable por cultivo
- **Semillas iniciales**: wheat×12, carrot×12, cabbage×8, pumpkin×4

---

## 📦 Sistema de Pilas de Recursos (Resource Piles)

Los recursos físicos en el mundo son **pilas 3D** con metadatos:

```gdscript
# Metadatos de cada pila (Node3D con set_meta):
pile.set_meta("resource_pile", true)       # Identificador
pile.set_meta("resource_type", "wood")     # Tipo de recurso
pile.set_meta("resource_amount", 50)       # Cantidad
pile.set_meta("pile_icon", "🪵")           # Icono para UI
pile.set_meta("spawn_time", timestamp)     # Tiempo de creación
pile.add_to_group("resource_piles")        # Group para búsqueda
```

- Los aldeanos en `GatheringState` buscan pilas cercanas y las recogen
- Al inicio del juego se crean pilas: wood×150, stone×150, smoked_meat×50, bread×50
- Las pilas tienen modelos `.glb` específicos (wood_pile, stone_pile, meat_pile, etc.)
- Label3D flotante muestra icono y cantidad
- `VillagerWork._pickup_ground_resources()` recoge las pilas

---

## 🖥️ Interfaz de Usuario (HUD)

El HUD está descompuesto en **8 helpers** para mantener el código organizado:

| Script | Líneas | Responsabilidad |
|:---|:---|:---|
| `HUD3D.gd` | ~1757 | Coordinador central del HUD |
| `HUDPanelHelper.gd` | ~1388 | Panels de aldeanos y edificios (inspección) |
| `HUDFarmPanel.gd` | ~668 | Panel de granja y cultivos |
| `HUDBuildMenu.gd` | ~352 | Menú de construcción |
| `HUDCombatPanel.gd` | ~158 | Panel de combate y alarma |
| `HUDPauseMenu.gd` | ~261 | Menú de pausa |
| `HUDSpeedControls.gd` | ~155 | Controles de velocidad del juego |
| `HUDSelectionVisuals.gd` | ~351 | Visuales de selección de unidades |
| `HUDNotifications.gd` | ~83 | Sistema de notificaciones |

---

## 🖼️ Escena Principal (Main.tscn — Árbol de Nodos)

```
Main (Node3D) — scripts/core/Main.gd
├── WorldGenerator (Node3D)
├── RTSCamera (Node3D)
├── BuildingManager (Node)
├── VillagerManager (Node)
├── FoodManager (Node)
├── FarmManager (Node)
├── WolfManager (Node)
├── DeerManager (Node)
├── BanditManager (Node)
├── AlarmSystem (Node)
├── BerryPatchManager (Node)
├── TreeManager (Node)
├── RockManager (Node)
├── BuildPlacement (Node)
├── PlotPlacement (Node)
├── RoadPlacement (Node)
├── HUD (Control) — scenes/HUD.tscn
├── OceanManager (Node3D) — ⭐ creado dinámicamente si no existe
├── SeasonVisuals (Node) — ⭐ NUEVO — creado dinámicamente si no existe
├── WeatherSystem (Node3D) — creado dinámicamente si no existe
├── CloudDecoration (Node3D) — decoraciones de nubes
├── LordMode (Node3D) — creado dinámicamente
├── NavMeshGenerator (Node3D) — creado dinámicamente
└── GateController (Node) — creado dinámicamente
```

---

## 🎨 Optimización y Rendimiento

### Patrones de Performance
| Técnica | Dónde | Impacto |
|:---|:---|:---|
| **Spatial Hash Grid** | `EntityTracker.gd` | O(1) detección de entidades cercanas |
| **MultiMesh Batching** | terrain/decorations | Minimiza draw calls (árboles, césped, rocas, corales) |
| **Staggered AI** | `Villager3D._physics_process` | AI cada 4-8 frames, no cada frame |
| **LOD System** | `Villager3D` | 3 niveles según distancia a cámara |
| **GDExtension C++** | villager_needs, world_gen | Cálculos pesados nativos |
| **Object Pooling** | WolfManager, DeerManager | Reutilización de instancias |
| **GPU Vertex Shaders** | grass_blade, stylized_foliage | Animación de viento y estaciones en GPU |
| **Frustum Culling** | WorldGenerator3D chunks | Solo renderiza chunks visibles |
| **Selective Collision** | WorldGenerator3D | Solo chunks ≤350u del jugador crean trimesh collision |
| **Chunk Skip** | Terrain mesh | Celdas <sea_level-3.0 omitidas del mesh |
| **Streaming** | SeabedDecoration | Carga/descarga decoración por distancia de cámara |
| **Wave Field Texture** | IslandWaveManager | Actualiza cada 3 physics frames, no cada frame |
| **Chamfer Distance** | OceanManager mask | O(2n) distance field vs flood-fill |
| **Thread Generation** | SeabedDecoration | Generación de datos en background thread |

---

## 💾 Save/Load System

`SaveManager.gd` (~384 líneas) maneja serialización completa:
- **GameManager**: día, hora, estación, recursos
- **Aldeanos**: posición, job, inventario, needs, skills
- **Edificios**: tipo, posición, stored, workers, occupants
- **Mundo**: seed del terreno, centro del mundo
- **Pilas de recursos**: tipo, cantidad, posición
- **OceanManager**: sea_state, intensity, shore params
- **SeasonVisuals**: season, visual_mix, snow_coverage

Cada entidad implementa `serialize() -> Dictionary` y `deserialize(data: Dictionary)`.

---

## 🧪 Testing

### Framework: GUT (Godot Unit Test)
### Comando para correr tests:
```bash
godot --path /Users/programador/Documents/React/medieval_village3d --headless -s addons/gut/gut_cmdln.gd -gexit -glog=1
```

### Tests existentes (9 archivos unitarios):
- `test_building_data.gd` — Verifica catálogo de edificios
- `test_building_instance.gd` — Verifica instancias de edificios
- `test_construction_site.gd` — Verifica sitio de construcción
- `test_game_manager.gd` — Verifica reloj, recursos, game over
- `test_job_registry.gd` — Verifica registro de trabajos
- `test_resource_manager.gd` — Verifica almacenamiento
- `test_village_data.gd` — Verifica datos de aldea
- `test_villager3d.gd` — Verifica aldeano
- `test_villager_needs.gd` — Verifica necesidades

### Regla: NUNCA romper tests existentes.

---

## 📐 Convenciones de Código

### Idioma
- **UI y notificaciones**: Español (ej: "Ha llegado Primavera")
- **Código**: Inglés (variables, funciones, class_name)

### Estilo GDScript
- `snake_case` para archivos, variables, funciones
- `PascalCase` para class_name y nodos
- `CONSTANT_CASE` para constantes y enums
- Prefijo `_` para variables/funciones privadas
- Tipado estático siempre: `var speed: float = 5.0`, `func foo() -> void:`

### Orden en scripts
1. `class_name` + `extends`
2. `signal`
3. `enum`
4. `const`
5. `@export` vars
6. `var` públicas
7. `var` privadas (`_`)
8. `@onready var`
9. `_init()`, `_ready()`, `_process()`, `_physics_process()`
10. Funciones públicas
11. Funciones privadas (`_`)

### Patrón para nuevos edificios de producción
1. Agregar a `BuildingData3D.CATALOG` con `input`, `output`, `craft_time`, `job_type`
2. Agregar job a `JobRegistry.JOBS` y al match → `CrafterState`
3. Agregar `make_*()` en `BuildingVisuals`
4. **No se necesita crear un State nuevo** (CrafterState es genérico)

### Patrón para nuevos estados de IA
1. Crear script en `scripts/entities/villagers/states/NuevoState.gd`
2. Heredar de `VillagerState` (o `WorkerState` si es recolección)
3. Implementar `enter()`, `physics_update(delta)`, `exit()`, `get_state_name()`, `get_state_enum()`
4. Agregar enum en `Villager3D.State`
5. Registrar en `JobRegistry.create_work_state()` si es un job

---

## 🔄 Orden de Inicialización (Main.gd)

```
 1. Load save seed (si es carga de partida)
 2. WorldGenerator3D.generate_world()     ← genera terreno + islas
 3. Camera → posicionar en centro
 4. Services.refresh()                    ← cachea todas las refs
 5. BerryPatchManager.initialize()
 6. DeerManager.initialize()              ← NUEVO
 7. RockManager.initialize()
 8. FarmManager.initialize()
 9. WeatherSystem (crear si no existe)
10. OceanManager (crear si no existe → initialize(world_generator))
11. SeasonVisuals (crear si no existe)    ← NUEVO
12. Si carga: BuildingManager.initialize_world_ref() → load_game()
    Si nuevo: BuildingManager.initialize() → VillagerManager.initialize()
13. _spawn_starting_piles()              ← pilas iniciales de recursos
14. NavMeshGenerator.initialize()        ← bake NavMesh
15. AlarmSystem.initialize()
16. GateController (crear si no existe)
17. LoadingOverlay.hide()
18. GraphicsConfig.apply_to_environment()
19. CloudDecoration.initialize()          ← NUEVO
20. WorldGenerator3D.generate_deferred_flora() ← stub (flora en nodos separados)
21. TreeManager.initialize()              ← DESPUÉS de flora
```

---

## 📋 Roadmap Futuro

### Fase 0 (COMPLETADA): VillageData Abstraction
- `VillageData.gd` ya abstrae datos de una aldea individual

### Próximas Features Planificadas:
- [ ] Molino (Mill): grain → flour (CrafterState)
- [ ] Panadería (Bakery): flour + water → bread (CrafterState)
- [ ] Destilería (Brewery): grain/berries → ale (CrafterState)
- [ ] Ladrillera (Brickworks): clay + wood → bricks (CrafterState)

### Roadmap a Largo Plazo: Sistema de Islas
- Múltiples islas con aldeas IA independientes
- AIDirector con EconomyBrain, BuilderBrain, MilitaryBrain
- AbstractSimulator para islas no visibles
- Diplomacia y comercio inter-islas
- Sistema militar con transporte naval

---

## 🛠️ Workflows Disponibles

| Referencia | Uso |
|:---|:---|
| `CONTEXTO.md` (raíz) | **Este archivo** — leer PRIMERO |
| `/add-feature` | Agregar contenido nuevo (edificios, mecánicas, recursos) |
| `/fix-bug` | Corregir bugs con verificación |
| `/run-tests` | Ejecutar suite de tests GUT |
| `/reglas` | Reglas y convenciones del proyecto |
| `/godot-buenas-practicas` | Mejores prácticas GDScript |
| `/auditoria` | Auditoría de cualquier módulo (Parte 1) |
| `/auditoria-parte2` | Auditoría (Parte 2: Performance, UI, A11y) |
| `/auditoria-parte3` | Auditoría (Parte 3: Robustez, Integridad, Reporte) |

---

## 📍 Rutas Absolutas Importantes

```
Proyecto:     /Users/programador/Documents/React/medieval_village3d
Godot:        /opt/homebrew/bin/godot  (o /Applications/Godot.app/Contents/MacOS/Godot)
Tests:        /Users/programador/Documents/React/medieval_village3d/test/unit/
Workflows:    /Users/programador/Documents/React/medieval_village3d/.agents/workflows/
GUT results:  /Users/programador/Documents/React/medieval_village3d/gut_result.txt
```

---

## ⚡ Quick Reference — Archivos Más Importantes

| Archivo | Líneas | Rol |
|:---|:---|:---|
| `WorldGenerator3D.gd` | ~1035 | Generación procedural completa del mundo (archipiélago) |
| `HUD3D.gd` | ~1757 | Coordinador central del HUD |
| `HUDPanelHelper.gd` | ~1388 | Panels del HUD (aldeanos, edificios) |
| `BuildingVisuals.gd` | ~1047 | Modelos procedurales de edificios |
| `RoadPlacement.gd` | ~1061 | Sistema de caminos |
| `FarmManager.gd` | ~817 | Sistema agrícola completo |
| `PalisadePlacement.gd` | ~710 | Sistema de empalizadas |
| `Wolf3D.gd` | ~678 | Entidad lobo |
| `CrafterState.gd` | ~670 | Estado genérico de producción |
| `HUDFarmPanel.gd` | ~668 | Panel de granja |
| `MainMenu.gd` | ~651 | Menú principal con settings |
| `Villager3D.gd` | ~645 | Entidad aldeano principal |
| `WeatherSystem.gd` | ~557 | Sistema climático |
| `VillagerManager3D.gd` | ~548 | Manager de aldeanos |
| `ConstructionManager.gd` | ~512 | Lógica de construcción (extraída) |
| `BuildingManager3D.gd` | ~498 | Coordinador central de edificios |
| `FarmerState.gd` | ~494 | Estado de agricultura |
| `seabed_decoration.gd` | ~474 | Decoración submarina (corales, algas) |
| `DeerManager3D.gd` | ~451 | Manager de ciervos |
| `WorkerState.gd` | ~412 | Estado base de recolección |
| `OceanManager.gd` | ~405 | Sistema de océano con máscara y SeaState |
| `SaveManager.gd` | ~384 | Serialización de partidas |
| `SeasonVisuals.gd` | ~359 | Transiciones visuales estacionales |
| `ConstructionState.gd` | ~355 | Estado de construcción |
| `HUDBuildMenu.gd` | ~352 | Menú de construcción |
| `HUDSelectionVisuals.gd` | ~351 | Visuales de selección |
| `IslandWaveManager.gd` | ~340 | Olas individuales con física real |
| `VillagerDecision.gd` | ~310 | Lógica de decisiones IA |
| `Main.gd` | ~281 | Inicialización del juego |
| `HUDPauseMenu.gd` | ~261 | Menú de pausa |
| `OceanWaves.gd` | ~152 | Cálculos Gerstner CPU (sync con shader) |
| `IslandGenerator.gd` | ~97 | Generador de archipiélago 5 islas |
