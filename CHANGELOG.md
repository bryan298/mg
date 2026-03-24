# Changelog — Medieval Village 3D

---

## [2026-03-24] — Refactorización Mayor de IA + Herrería

### 🔧 Refactorización: Arquitectura Data-Driven para Edificios de Producción

#### `scripts/entities/villagers/states/VillagerState.gd`
- **Añadido** helper `get_efficiency()` — centraliza el cálculo de velocidad de trabajo basado en necesidades del aldeano (antes duplicado en cada estado)
- **Añadido** helper `notify(msg, type)` — interfaz segura para emitir notificaciones al `GameManager` sin null-checks repetidos
- **Añadido** helper `walk_toward(delta, timer, timeout, on_arrive, on_timeout)` — maneja movimiento, incremento de timer, timeout y callbacks de llegada en una sola llamada (reemplaza 10-15 líneas en cada estado)

#### `scripts/entities/villagers/states/CrafterState.gd` *(nuevo)*
- **Creado** estado genérico de producción que **reemplaza** a los 4 estados específicos eliminados
- Lee dinámicamente recetas (`inputs`, `outputs`, `craft_time`, `skill`) desde `BuildingData3D`
- Fases: SEARCH → WALK_TO_SOURCE → PICKUP → WALK_TO_BUILDING → DEPOSIT_INPUT → CRAFTING → PICKUP_OUTPUT → WALK_TO_DELIVER → DELIVER → SEARCH
- Usa `get_bm()`, `get_efficiency()`, `notify()` y `walk_toward()` de la base
- Maneja correctamente la falta de materiales: IDLE 15s + notificación al jugador (una sola vez, sin spam)

#### Estados eliminados (reemplazados por `CrafterState`)
- ~~`SawyerState.gd`~~ (~320 líneas)
- ~~`CharcoalBurnerState.gd`~~ (~350 líneas)
- ~~`SmelterState.gd`~~ (~280 líneas)
- ~~`SmokerState.gd`~~ (~459 líneas)
- **Total eliminado:** ~1,400 líneas de código duplicado

#### `scripts/entities/villagers/states/WorkerState.gd`
- `_send_alert()` ahora usa `notify()` de la base (elimina 3 líneas duplicadas)
- `_phase_walk()` ahora usa `walk_toward()` de la base (elimina ~15 líneas)

#### `scripts/entities/villagers/states/FarmerState.gd`
- `_send_alert()` ahora usa `notify()` de la base
- `_phase_walk_to_plot()` refactorizado con `walk_toward()` + helper `_on_arrive_at_plot()`
- `_phase_walk_to_water()` refactorizado con `walk_toward()`
- `_phase_walk_to_plot_water()` refactorizado con `walk_toward()`

---

### 🏗️ Nuevo Edificio: Herrería (`blacksmith`)

#### `scripts/buildings/BuildingData3D.gd`
- **Añadido** edificio `"blacksmith"`:
  - Costo: `stone×25 + wood×15 + planks×10`
  - Inputs: `iron_ingot×2 + charcoal×1`
  - Output: `tools×1`
  - Craft time: 12 segundos
  - Capacidad: `iron_ingot:15, charcoal:10, tools:20`
  - Workers: 1–2, máx 2 edificios
- **Actualizado** almacén (`storehouse`) — añadida capacidad `tools:200`

#### `scripts/data/JobRegistry.gd`
- **Añadido** job `"blacksmith"` al diccionario `JOBS`
- **Añadido** `"blacksmith"` al match de `create_work_state()` → retorna `CrafterState` (genérico)

#### `scripts/buildings/BuildingVisuals.gd`
- **Añadido** case `"blacksmith"` en `create_building_visual()`
- **Añadida** función `make_blacksmith()` — modelo procedural con:
  - Cuerpo de piedra oscura y ancha
  - Techo bajo de madera oscura
  - Chimenea de piedra característica
  - Yunque de hierro decorativo frente al edificio
  - Puerta negra de hierro

---

### 🔗 Cadena de Producción Completa Disponible

```
🌲 Leñador     → wood
🪵 wood        →  🪚 Aserradero  →  planks
🪵 wood        →  🔥 Horno carbón →  charcoal
⛏️ Minero     →  iron_ore
iron_ore + charcoal → 🫕 Fundición  →  iron_ingot
iron_ingot + charcoal → ⚒️ Herrería  →  tools
🌾 Granja      →  food
🫐 Recolector  →  berries
```

---

### 📐 Arquitectura Final de IA de Aldeanos

```
VillagerState (base)
│  get_bm()  get_efficiency()  notify()  walk_toward()
│
├── WorkerState  (extracción de recursos del mundo)
│   ├── LumberjackState  (leñador → wood)
│   ├── MinerState       (minero → stone / iron_ore)
│   └── ForagerState     (recolector → berries)
│
├── CrafterState  (transformación en edificios — GENÉRICO)
│   └── handles: sawmill, charcoal_kiln, smokehouse, smelter, blacksmith
│       (cualquier `job_type` con recipe en BuildingData3D)
│
├── FarmerState        (agricultura — lógica propia)
├── ConstructionState  (construcción — lógica propia)
├── WatchmanState      (vigilancia — lógica propia)
└── ... (idle, sleep, water, combat, etc.)
```

### ✅ Patrón para agregar nuevos edificios de producción
Para cualquier edificio nuevo tipo Panadería, Molino, Destilería, etc.:
1. Añadir entrada en `BuildingData3D.CATALOG` con `input`, `output`, `craft_time`, `job_type`
2. Añadir `job_type` a `JobRegistry.JOBS` y al match de `create_work_state()` → `CrafterState`
3. Añadir `make_*()` en `BuildingVisuals` para el modelo procedural
4. **No se requiere ningún archivo de estado nuevo**

---

### 🐛 Bugs / Warnings pendientes (no críticos)
- Varios warnings de variables declaradas sin usar en `ConstructionState`, `FarmerState`, `WorkerState` (residuos del cleanup de comentarios anterior)
- `WorkerState` — "Integer used when enum expected" en asignaciones de `villager.state`

---

### 📋 Próximos pasos planificados
- [ ] **Cazador (Hunter)** — extrae `raw_meat` de ciervos (desbloquea Ahumadero) — `WorkerState`
- [ ] **Molino (Mill)** — `grain → flour` — `CrafterState`
- [ ] **Panadería (Bakery)** — `flour + water → bread` — `CrafterState`
- [ ] **Destilería (Brewery)** — `grain/berries → ale` (bonus moral) — `CrafterState`
- [ ] **Ladrillera (Brickworks)** — `clay + wood → bricks` — `CrafterState`
