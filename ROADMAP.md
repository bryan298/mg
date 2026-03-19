# 🗺️ ROADMAP COMPLETO — Medieval Village 3D

> **Última actualización**: 2026-03-18
> **Escala actual**: ~32,500 líneas · 104 scripts GDScript · 130 modelos 3D · 34 archivos de test
> **Suite de tests**: 414 tests, 1432 asserts — todo verde ✅

---

## 📐 Visión del Proyecto

Medieval Village 3D es un simulador de supervivencia y gestión medieval en **Godot 4.6**, inspirado en _Farthest Frontier_, _Manor Lords_ y _Banished_. El jugador comienza con un pequeño campamento en un mundo procedural y debe gestionar una población de aldeanos 3D, recolectar recursos estacionales, sobrevivir a la naturaleza y a las amenazas, y eventualmente expandirse a islas y combate avanzado.

### ¿Por qué cada sistema existe?

Cada sistema del juego cumple un rol en la cadena de supervivencia. La lógica es:

```
MUNDO (terreno + biomas + agua + niebla)
  └→ genera RECURSOS (árboles, piedra, bayas, hierro)
       └→ los ALDEANOS (IA + necesidades + oficios) los recolectan
            └→ los llevan a EDIFICIOS (almacenes, procesamiento)
                 └→ que producen CADENAS (madera→tablas→herramientas)
                      └→ que sostienen la ECONOMÍA (comida, calor, felicidad)
                           └→ que permite CRECIMIENTO (población + tech tree)
                                └→ que requiere DEFENSA (combate, murallas)
                                     └→ y eventualmente EXPANSIÓN (mar, islas, conquista)
```

---

## Visión General de Fases

```
FASE 1 — Cimientos (Simulación de Aldea)          ████████████████████▒▒▒▒ ~80%
FASE 2 — Combate y Defensa                        ████████████▒▒▒▒▒▒▒▒▒▒ ~50%
FASE 3 — Mar y Navegación                         ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   0%
FASE 4 — Multi-isla y Conquista                    ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   0%
FASE 5 — Fantasía y Magia                         ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   0%
FASE 6 — Pulido y Contenido                       ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒   0%
```

---

# ═══════════════════════════════════════════════════
# FASE 1 — CIMIENTOS (Simulación de Aldea Completa)
# ═══════════════════════════════════════════════════

---

## 1.1 🌍 Generación de Mundo Procedural

### 🎯 ¿Por qué existe este sistema?

El mundo procedural es la **base de todo**. Sin un terreno con variedad (colinas, ríos, lagos, biomas), el juego sería un plano muerto sin interés visual ni estratégico. Cada partida debe sentirse única — el jugador NO sabe dónde están los recursos, y la niebla de guerra lo obliga a explorar.

### 🧠 Lógica del sistema

El mundo de 500×500 unidades se genera en capas, como un pastel:

1. **Capa de terreno** — 5 noise maps superpuestas (height, ridge, micro, biome, moisture) que producen colinas orgánicas, crestas afiladas y valles planos
2. **Capa de agua** — Ríos con 4 capas de noise para meandros realistas + lagos con lóbulos elípticos irregulares
3. **Capa de biomas** — El ruido de bioma + humedad determina: Pradera, Bosque, Bosque de Pinos, Tierras Altas, Humedal
4. **Capa de vegetación** — Árboles, arbustos y pasto se distribuyen por bioma con viento GPU via vertex shaders
5. **Capa de niebla** — Shader volumétrico opaco que cubre todo hasta que las unidades exploran

### 📊 Estado del sistema

| Componente | Script | Estado | Lógica implementada |
|---|---|---|---|
| Terreno procedural | `WorldTerrain.gd` | ✅ | Noise multi-capa (height+ridge+micro), chunks 4×4, smoothstep para valles planos y picos empinados |
| Biomas | `WorldNoise.gd` | ✅ | 5 biomas basados en height + moisture + biome noise |
| Ríos | `WorldRiver.gd` | ✅ | 4 capas de 1D noise: Big Curve (±110u), Medium (±50u), Wiggle (±20u), Micro (±7.5u). Ancho variable 0.8-4.5u. 3-6 tributarios |
| Lagos | `WorldWater.gd` | ✅ | Unión de 2-4 elipses con rotación aleatoria. Binary search (12 pasos) para costas irregulares. 5-12 lirios/rocas por lago |
| Chunks de terreno | `WorldTerrain.gd` | ✅ | 500×500 → 16 chunks, cada uno 30×30 quads. Frustum culling automático. Sin LOD para evitar "seams" en ríos |
| Vegetación + viento | `WorldVegetation.gd` | ✅ | Árboles/arbustos como MultiMesh. Viento GPU via vertex shader con sin() waves |
| Fog of War | `WorldMapFog.gd` | ✅ | Image 200×200 (negro=oculto, blanco=revelado). Discovery movement-triggered (>3u). Flush batch al GPU. Shader 4-octave FBM con wind drift |
| Caché de agua O(1) | `WorldWater.gd` | ✅ | PackedByteArray 250×250 (2u/celda). `is_water_at()` es un array lookup instantáneo para pathfinding |
| Caché de mundo | `WorldCache.gd` | ✅ | Save/load de grids ya generados para no recalcular todo al cargar |
| Assets 3D | `WorldAssets.gd` | ✅ | 130 modelos .glb con caché de carga |
| NavMesh | `NavMeshGenerator.gd` | ✅ | NavigationMesh con `agent_max_slope=70°` para montañas empinadas |

### ❌ Pendiente — Qué falta y por qué

#### 1.1-A Cuevas y Minas 🟡 2-3 días

**¿Por qué?** Actualmente los únicos minerales están en la superficie. Para crear progresión económica (Fase 1.3-E tech tree), necesitamos recursos ESCASOS que justifiquen la exploración interior y decisiones de riesgo.

**Lógica de implementación:**
- Al generar el mapa, identificar zonas de montaña alta (height > 75%) como candidatas
- Crear un "portal" en la ladera de la montaña (mesh de cueva pre-diseñado)
- Interior de la cueva: mini-escena separada con depósitos ricos (hierro ⭐⭐⭐, gemas)
- Los aldeanos deben caminar AL portal y entonces "entrar" (desaparecer) y salir con recursos después de X tiempo
- **Peligro**: Las cuevas pueden tener lobos o derrumbes — esto conecta con el sistema de combate
- **Dependencia**: Útil ANTES del tech tree (1.3-E) para que haya razón de progresar

**Archivos a crear/modificar:**
- Nuevo: `CaveManager.gd` — Gestión de cuevas y sus recursos internos
- Modificar: `WorldGenerator3D.gd` — Agregar lógica de placement de portales
- Nuevo: `MinerCaveState.gd` — Estado específico para minero en cueva
- Nuevo: Mesh `cave_entrance.glb`

#### 1.1-B Puntos de Interés 🟡 2-3 días

**¿Por qué?** El mapa actualmente solo tiene recursos naturales. Los POIs (ruinas, aldeas abandonadas, campamentos enemigos) dan MOTIVACIÓN para explorar el mapa y recompensan al jugador con loot, lore o peligros.

**Lógica de implementación:**
- Pool de tipos: Ruinas (dan piedra gratis), Aldea abandonada (cofre con recursos mixtos), Campamento bandido (spawn point de raids)
- Al generar mundo, colocar 3-5 POIs en zonas lejanas del campamento (distancia > 100u)
- Evitar agua, pendientes fuertes y otros POIs (distancia mínima 60u entre ellos)
- Cada POI tiene un "discovery event" al revelarlo con fog of war → notificación al jugador
- Los campamentos bandido conectan con Fase 2 (raids): se convierten en spawn points

**Archivos a crear:**
- Nuevo: `POIManager.gd` — Placement y gestión de puntos de interés
- Nuevo: `POIInstance.gd` — Datos individuales de cada POI
- Meshes: `ruins.glb`, `abandoned_village.glb`, `bandit_camp.glb`

---

## 1.2 🧑 IA de Aldeanos

### 🎯 ¿Por qué existe este sistema?

Los aldeanos SON el juego. Sin ellos solo hay un paisaje bonito. La IA es lo que convierte recursos pasivos en una economía viva. Cada aldeano es una **entidad autónoma** con necesidades, personalidad y oficio — no es un "bot sin alma", es un individuo simulado que toma decisiones basadas en su estado.

### 🧠 Lógica del sistema (Cómo piensa un aldeano)

El cerebro del aldeano funciona con una **máquina de estados** (State Machine) de 37 estados posibles. Pero la decisión de QUÉ estado entrar se rige por **7 niveles de prioridad**:

```
PRIORIDAD 1 (EMERGENCIA): ¿Estoy muriendo de hambre? → EatingState
PRIORIDAD 2 (EMERGENCIA): ¿Estoy por morir de sed? → WaterState
PRIORIDAD 3 (EMERGENCIA): ¿Lobo cerca? → FleeingWolfState
PRIORIDAD 4 (URGENTE):    ¿Energía < 5? → ExhaustedState
PRIORIDAD 5 (NORMAL):     ¿Tengo hambre/sed moderada? → EatingState/WaterState
PRIORIDAD 6 (TRABAJO):    ¿Tengo oficio asignado? → [LumberjackState, MinerState, etc.]
PRIORIDAD 7 (OCIO):       ¿Nada que hacer? → SocializingState / WanderingState
```

### 📐 Arquitectura: Helper Pattern

El `Villager3D.gd` principal NO contiene toda la lógica. Está descompuesto en **6 helpers especializados** (cada uno < 500 líneas):

| Helper | Responsabilidad | Decisiones clave |
|---|---|---|
| `VillagerDecision.gd` | Prioridad + qué hacer | Los 7 niveles de arriba. Umbrales de hambre/sed |
| `VillagerFood.gd` | Comer + bolsillos | Almacena 2 raciones en bolsillo. Busca comida en almacenes/suelo |
| `VillagerWork.gd` | Recolectar + inventario | Carga hasta 5 recursos. Busca el árbol/roca más cercano |
| `VillagerVisual.gd` | Modelo 3D + animación | GLB masculino/femenino. Emojis flotantes (🍖💧💤) |
| `VillagerCombat.gd` | Combate + huida | Lógica de ataque, arma equipada, HP |
| `VillagerMovement.gd` | Pathfinding + navegación | NavMesh, anti-stuck (30s timeout), bonus +30% en caminos |

### 📊 28 State Classes implementados

Todos heredan de `VillagerState.gd` base:

| Categoría | States | Lógica |
|---|---|---|
| **Supervivencia** | IdleState, WanderingState, WalkingHomeState, SleepingState, EatingState, WaterState, ExhaustedState, RestingSitState, HomelessRestingState | Ciclo vital: trabajar → comer → dormir → repetir |
| **Social** | SocializingState, FleeingWolfState | Interacciones con otros aldeanos y lobos |
| **Trabajo General** | GatheringState, DepositingState, FetchingFoodState, FetchingHomeState | Recoger del suelo, depositar en almacén, buscar comida/casa |
| **Oficios** | LumberjackState, ForagerState, FarmerState, MinerState, CharcoalBurnerState, SawyerState, SmelterState | Cada oficio tiene su propio state con lógica específica |
| **Construcción** | ConstructionState | Llevar materiales → construir → completar |
| **Militar** | WatchmanState, MilitiaState | Patrullaje nocturno, reclutamiento ante alarma |
| **Especial** | OrderedTaskState, WorkerState | Tareas manuales del jugador |

### 🔧 Sistema de Necesidades (VillagerNeeds3D — C++ extension)

Las necesidades son la "gasolina" que mueve toda la IA:

| Necesidad | Tasa de caída | Consecuencia si llega a 0 | Cómo se restaura |
|---|---|---|---|
| **Hunger** | -0.13/s idle, -0.18/s trabajo | Health baja a -0.14/s (~1.5 días de gracia) | Comer: +30-60 según comida |
| **Thirst** | -0.18/s constante | Health baja a -0.10/s (~2 días de gracia) | Beber en pozo/río: +50-80 |
| **Energy** | -0.5/s caminar, -1.0/s trabajar | Colapso (ExhaustedState) | Dormir: +8.0/s, Sentarse: +5.0/s |
| **Health** | Solo baja por hambre/sed/combate | MUERTE del aldeano | Se regenera lento cuando todas las necesidades > 50% |
| **Happiness** | Multimodal (población, comida, casa) | Aldeanos trabajan más lento | Variedad de comida (+5/tipo), buena casa, vecinos |
| **Warmth** | Solo en invierno | Se enferma → health baja | Chimenea en casa, leña |

### 🎭 Traits de Personalidad

Cada aldeano nace con un trait que modifica su comportamiento:

| Trait | Efecto | Por qué existe |
|---|---|---|
| **GLUTTON** 🍖 | Come más seguido, reserva comida personal | Crea variabilidad — no todos los aldeanos son iguales |
| **HARD_WORKER** | Menos gasto de energía (-15%) | Recompensa: aldeanos valiosos que NO quieres perder |
| **EARLY_BIRD** | Se levanta 1h antes, duerme 1h antes | Turnos naturales — alguien siempre trabaja |
| **NIGHT_OWL** | Se levanta 1h después, trabaja de noche | Complementa EARLY_BIRD, cobertura 24h |
| **SOCIABLE** | Más probabilidad de socializar | Felicidad por interacción social |
| **NORMAL** | Sin modificadores | Balance base |

### ⚡ Optimización: Staggered AI

Con 500+ aldeanos, NO puedes calcular IA para todos cada frame. Solución:
- Cada aldeano se actualiza cada **4 frames** (movement/animation siempre cada frame)
- El offset es único por aldeano: `hash(name) % 4`
- Delta se multiplica ×4 para compensar → simulación consistente, CPU dividida por 4

### ❌ Pendiente — Qué falta y por qué

#### 1.2-A Balance de Umbrales de IA 🟢 15 min

**¿Por qué?** Actualmente los aldeanos NO comen/beben lo suficiente. Se mueren de hambre teniendo comida en el almacén porque los umbrales de "necesito comer" son demasiado bajos.

**Lógica del cambio (4 números en `VillagerDecision.gd`):**
```
Umbral comer normal:   <50% → cambiar a <60%   (comen antes de tener mucha hambre)
Probabilidad de comer: 50%  → cambiar a 80%     (más probable que decidan comer)
Umbral beber normal:   <20% → cambiar a <35%    (beben antes de deshidratarse)
Umbral beber urgente:  <10% → cambiar a <15%    (emergencia activa antes)
```

**Por qué estos valores:** La tasa de caída de hunger es -0.13/s. Con umbral en 50%, el aldeano tiene que estar MEDIO MUERTO para decidir comer. Subir a 60% le da margen — intenta comer cuando aún tiene energía para caminar al almacén.

#### 1.2-B Nacimiento de Aldeanos 🟡 2-3 días

**¿Por qué?** Sin nacimientos, la aldea está condenada. Empiezas con 5 aldeanos y si muere uno, no lo recuperas. Los nacimientos son el motor de CRECIMIENTO ORGÁNICO y la razón para construir más casas.

**Lógica de implementación:**
1. **Detección de parejas** — Dos aldeanos adultos (age > 18) asignados a la MISMA casa
2. **Timer de embarazo** — Cada 8-12 días de juego (con pareja), hay 15% probabilidad de embarazo
3. **Gestación** — 3 días de juego. La madre trabaja más lento (-30% eficiencia)
4. **Nacimiento** — Se instancia un nuevo `Villager3D` con age=0 en la casa
5. **Niñez (age 0-14)** — El niño NO trabaja. Solo come/bebe/juega (WanderingState). Consume recursos SIN producir
6. **Adultez (age 15+)** — Se "gradúa". Puede recibir oficios y trabajar
7. **Implicación económica** — Los niños son una INVERSIÓN. El jugador debe tener suficiente comida para mantenerlos hasta que sean productivos

**Por qué esta lógica:** Crea una curva económica. Al principio los niños son un peso (consumen sin producir). Después de ~5 min de juego real, se vuelven trabajadores. El jugador PLANIFICA viviendas y comida anticipadamente.

**Archivos:**
- Modificar: `VillagerManager3D.gd` — Lógica de spawn de hijos
- Modificar: `Villager3D.gd` — Agregar `age`, `is_child`, `growth_timer`
- Nuevo: `ChildState.gd` — State para niños (jugar, seguir a padres)

#### 1.2-C Muerte Natural 🟢 1 día

**¿Por qué?** Sin muerte, la población solo crece infinitamente. La muerte natural crea TENSIÓN — el jugador sabe que sus aldeanos expertos eventualmente morirán, y necesita reemplazarlos.

**Lógica de implementación:**
1. **Envejecimiento** — Ya existe `age` en Villager3D. Cada día de juego sube la edad
2. **Esperanza de vida** — Entre 55-70 años (aleatorio por aldeano)
3. **Riesgo progresivo** — A partir de 50 años, cada día hay 1-5% chance de morir (sube con la edad)
4. **Enfermedad terminal** — Ya existe `is_sick`. Si sick + age > 50 → riesgo de muerte ×3
5. **Evento de muerte** — Notificación especial (📿 "Aldric ha fallecido a los 63 años")
6. **Funeral** — El cuerpo queda 10 segundos, se desvanece. Los aldeanos cercanos pierden happiness temporalmente
7. **Impacto gameplay** — El jugador pierde un aldeano con skills altos (+20% eficiencia de XP acumulado). Duele perder un leñador experto.

**Por qué importa:** Sin muerte, la dificultad desaparece a los 10 min de juego cuando tienes 20+ aldeanos. La muerte mantiene la PRESIÓN constante.
## 1.3 🏗️ Construcción y Edificios

### 🎯 ¿Por qué existe este sistema?

Los edificios son la **interfaz entre los recursos y la civilización**. Sin ellos, los aldeanos solo recolectan y comen del suelo. Los edificios convierten materias primas en productos procesados, dan vivienda (warmth + happiness + sleep), y definen el progreso visual de la aldea.

### 🧠 Lógica del sistema — Cómo funciona la construcción

La construcción NO es instantánea. Sigue un pipeline físico de 4 fases que crea tensión y planificación:

```
1. BLUEPRINT    → El jugador coloca un fantasma transparente (25% opacidad)
                  No consume recursos aún. Solo "marca" el terreno.

2. DELIVERING   → Los aldeanos haulers buscan recursos en almacenes
                  y los llevan FÍSICAMENTE a la obra.
                  La opacidad sube gradualmente (25% → 50% → 75%).

3. BUILDING     → Con todos los materiales en sitio, hasta 3 constructores
                  trabajan simultáneamente. Se agregan ANDAMIOS visuales.
                  Barra de progreso flotante 3D.

4. COMPLETE     → El fantasma se reemplaza con el edificio final.
                  Se aplican bonuses globales (housing, storage capacity).
                  Los andamios se remueven con animación.
```

**¿Por qué 4 fases?** Porque una construcción instantánea no tiene gameplay. Con fases, el jugador debe:
- Asegurarse de tener recursos EN ALMACÉN antes de colocar
- Tener suficientes aldeanos libres para deliverar rápido
- Proteger la construcción (en Fase 2, los bandidos atacan obras)

### 📐 Arquitectura técnica

| Script | Responsabilidad |
|---|---|
| `BuildPlacement.gd` | Ghost preview con validación (slope <3u, no agua, distancia mín 4u) |
| `BuildingManager3D.gd` | Coordinador central. Delega visuales y UI |
| `ConstructionManager.gd` | Transiciones delivering→building→complete + reserva de recursos |
| `BuildingVisuals.gd` | Genera andamios, opacidad, meshes finales |
| `BuildingProgressUI.gd` | Barras 3D flotantes con requerimientos y % |
| `PlotPlacement.gd` | Sistema Manor Lords — 4 puntos para parcelas residenciales |
| `PlotVisuals.gd` | Genera cercas perimetrales, portón en frente |
| `BuildingData3D.gd` | Catálogo de costos, HP, capacidad de cada tipo |
| `BuildingQueries.gd` | Consultas como "almacén más cercano con espacio" |
| `BuildingSerializer.gd` | Serialización para save/load |
| `RoadPlacement.gd` | Colocación de caminos con snap |

### 📊 18 Tipos de Edificio + Road implementados

| Edificio | Recursos | Función | Lógica específica |
|---|---|---|---|
| **Camp** 🏕️ | Inicial (gratis) | Punto de spawn, almacén básico | Temporal — debería degradarse (conceptual) |
| **Hut** 🛖 | 5 wood | Vivienda básica (2 pers) | Baja warmth protection |
| **House** 🏠 | 8 wood, 3 stone | Vivienda media (4 pers) | Warmth +30%, happiness +2 |
| **Stone House** 🏰 | 15 stone, 5 planks | Vivienda premium (6 pers) | Warmth +60%, happiness +5, requiere tech level 3 |
| **Lumberjack** 🪓 | 5 wood | Asignación de leñadores | Worker camina a árboles, corta, regresa a depositar |
| **Miner Hut** ⛏️ | 5 wood, 3 stone | Asignación de mineros | Worker busca depósitos de piedra/hierro más cercanos |
| **Well** 💧 | 5 stone | Fuente de agua | Aldeanos vienen a beber aquí. Elimina viajes al río |
| **Storehouse** 📦 | 10 wood, 5 stone | Almacén general (cap: 200) | Donde los aldeanos depositan TODOS los recursos |
| **Granary** 🌾 | 8 wood, 3 stone | Almacén de comida (cap: 100) | Solo comida. Preserva frescura (less spoilage) |
| **Forager** 🫐 | 5 wood | Recolección de bayas | Worker busca berry patches, recolecta, deposita |
| **Farm** 🌱 | 8 wood | Agricultura (4 cultivos) | wheat, carrot, cabbage, pumpkin. Rotación + fertilidad + spoilage |
| **Sawmill** 🪚 | 10 wood, 5 stone | wood → planks | Cadena: 2 wood = 1 planks. SawyerState |
| **Charcoal Kiln** 🛢️ | 8 wood, 3 stone | wood → charcoal | Cadena: 3 wood = 2 charcoal. CharcoalBurnerState |
| **Smelter** 🔥 | 10 stone, 5 wood | iron_ore + charcoal → iron_ingot | Cadena: 1 ore + 1 charcoal = 1 ingot. SmelterState |
| **Road** 🛤️ | 1 stone/tramo | Caminos (+30% velocidad) | Los aldeanos planifican waypoints por caminos |
| **Palisade** 🧱 | 3 wood/tramo | Muralla de madera (80 HP) | Defensa básica. Los bandidos la atacan |
| **Barracks** ⚔️ | 15 wood, 10 stone | Cuartel (6 slots militar) | Recluta aldeanos → MilitiaState |
| **Watchtower** 🗼 | 8 wood, 5 stone | Torre vigía (detección) | WatchmanState — vigía nocturno detecta amenazas |

### 📐 Parcelas Manor Lords (PlotPlacement)

**Lógica:**
1. El jugador marca 2 puntos: FRENTE de la parcela (donde va la puerta y la casa)
2. Luego marca 2 puntos: FONDO de la parcela (puede ser irregular)
3. La casa se coloca SIEMPRE cerca del frente. El resto es patio con cerca
4. Costo de cerca: `perímetro × 0.33` wood/metro
5. Bonus housing: parcelas más grandes dan +1 a +3 capacidad extra

**¿Por qué este sistema?** Porque en Manor Lords las parcelas son una de las mejores mecánicas. El jugador DECIDE cuánto terreno dedicar a cada casa. Parcela grande = más costo pero más familias. Crea decisiones interesantes.

### ❌ Pendiente — Qué falta y por qué

#### 1.3-A Herrería (Blacksmith) 🟡 1 día

**¿Por qué es CRÍTICO?** La herrería cierra la cadena de recursos más importante del juego:
```
iron_ore (minero) + charcoal (horno) → iron_ingot (fundición) → tools (HERRERÍA)
planks (aserradero) ─────────────────────────────────────────┘
```
Sin herramientas, el juego no tiene progresión de eficiencia. Los aldeanos trabajan siempre igual de lento.

**Lógica:**
- Nuevo edificio. Costo: 12 wood, 8 stone, 4 iron_ingot
- Receta: 1 iron_ingot + 2 planks → 1 tools
- Nuevo state: `BlacksmithState.gd` (mismo patrón que SmelterState → buscar input → procesar → output)
- Nuevo job en `JobRegistry.gd`: "blacksmith"

#### 1.3-B Sistema de Herramientas 🟡 2 días

**¿Por qué?** Las herramientas dan SIGNIFICADO a la herrería. Sin consumo de tools, la herrería no tiene propósito.

**Lógica:**
- Sin tools → 50% eficiencia en todo: cortar madera, minar, construir, cosechar
- Con tools → 100% eficiencia (velocidad base)
- Las herramientas tienen DURABILIDAD — se gastan (100 usos por herramienta)
- El aldeano automáticamente busca tools nuevas en el almacén cuando se le gastan
- **Implicación:** El jugador NECESITA producción constante de herramientas o su aldea se vuelve lenta

#### 1.3-C Panadería 🟢 1 día

**¿Por qué?** El trigo del granjero actualmente NO TIENE USO. La panadería cierra esa cadena:
```
wheat (farm) → bread (bakery) → comida de alta calidad (+40 hunger, +happiness)
```
- Pan da más hunger recovery que bayas (+40 vs +15) y más happiness
- Crea incentivo para construir farms (actualmente sub-utilizadas)

#### 1.3-D Mercado 🟡 2 días

**¿Por qué?** Sin mercado, los aldeanos caminan directamente al almacén más cercano para comer. Con 20+ aldeanos y almacenes lejanos, pierden tiempo caminando = baja productividad.

**Lógica:**
- El mercado es un PUNTO CENTRAL de distribución de comida
- Un "vendedor" (job: merchant) toma comida del granary y la lleva al mercado
- Los aldeanos buscan comida en el mercado PRIMERO (más cerca que el almacén)
- **Beneficio:** Reduce distancias de viaje del aldeano promedio en ~40%
- Inspira en _Farthest Frontier_: el mercado es el corazón de la aldea

#### 1.3-E Progresión de Aldea (Tech Tree) 🟡 2-3 días

**¿Por qué es el PENDIENTE MÁS IMPORTANTE de Fase 1?** Sin tech tree, el jugador puede construir TODO desde el inicio. No hay sensación de progresión, descubrimiento ni logros. El tech tree convierte la aldea de un sandbox plano en una experiencia con ARCOS narrativos.

**Lógica de niveles:**

```
NIVEL 1 — Supervivencia Básica (Al inicio del juego)
├── Camp (gratis)
├── Hut (vivienda mínima)
├── Lumberjack (producción de madera)
├── Miner Hut (producción de piedra/hierro)
├── Forager (recolección de bayas)
├── Well (agua)
└── Road (caminos)
    ↓ REQUISITO: Tener Storehouse + Farm + Well construidos

NIVEL 2 — Procesamiento (Desbloquea cadenas de producción)
├── Storehouse (almacén general)
├── Granary (almacén comida)
├── Farm (agricultura)
├── Sawmill (wood → planks)
├── Charcoal Kiln (wood → charcoal)
├── Smelter (iron_ore → iron_ingot)
└── Palisade (defensa básica)
    ↓ REQUISITO: Tener Blacksmith + Barracks construidos

NIVEL 3 — Civilización (Estructuras avanzadas)
├── Blacksmith (→ tools)
├── Stone House (vivienda premium)
├── Barracks (cuartel)
├── Watchtower (detección)
├── Bakery (pan)
├── Market (distribución)
└── Stone Walls (muros avanzados)
```

**Archivos:**
- Nuevo: `VillageProgression.gd` — Singleton que trackea el nivel actual
- Modificar: `BuildPlacement.gd` — Filtrar catálogo según nivel actual
- Modificar: UI del menú de construcción — Mostrar edificios bloqueados con candado + requisitos

---

## 1.4 📦 Recursos y Economía

### 🎯 ¿Por qué existe este sistema?

Los recursos son la SANGRE del juego. Todo se reduce a: "¿tengo suficiente X para hacer Y?" Sin recursos, los aldeanos no comen, no construyen, no sobreviven.

### 🧠 Lógica del sistema

Hay 3 categorías de recursos:

**1. Materiales de construcción:**
| Recurso | Fuente | Uso |
|---|---|---|
| `wood` | Leñador corta árboles | Construcción, combustible, entrada para cadenas |
| `stone` | Minero pica rocas | Construcción, caminos |
| `iron_ore` | Minero pica depósitos de hierro | Entrada para fundición |
| `charcoal` | Horno de carbón (wood→charcoal) | Combustible para fundición |
| `planks` | Aserradero (wood→planks) | Construcción avanzada, herrería |
| `iron_ingot` | Fundición (iron_ore+charcoal) | Herrería, armas |
| `water` | Pozos y ríos | Beber |

**2. Comida (10 tipos con calidad ⭐-⭐⭐⭐):**
| Comida | Fuente | Hunger restore | Especial |
|---|---|---|---|
| `berries` | Forager → berry patches | +15 | Estacional (0 en invierno) |
| `apple` | Forager → árboles frutales | +20 | Estacional |
| `raw_meat` | Caza de deer | +10 (raw) | Necesita cocinar para +30 |
| `cooked_meat` | Cocinar raw_meat | +30 | Mejor comida temprana |
| `vegetable` | Farm (carrot, cabbage, pumpkin) | +20 | Todo el año excepto invierno |
| `bread` | ❌ Pendiente (bakery) | +40 | Mejor comida del juego |
| `stew` | ❌ Conceptual | +50 | Mezcla de ingredientes |
| `smoked_meat` | ❌ Conceptual | +35 | Longevidad, no se pudre |
| `raw_wolf_meat` | Matar lobos | +5 | Baja calidad, emergencia |
| `fish` | ❌ Pendiente (fishing_hut) | +25 | Requiere río/lago cercano |

**3. Cultivos (Farm — 4 + rotación):**
- wheat, carrot, cabbage, pumpkin
- **Rotación:** Cada temporada el granjero puede cambiar cultivo. La fertilidad baja con uso continuo del mismo tipo
- **Spoilage:** La comida se PUDRE con el tiempo. El granary reduce la velocidad de spoilage

### 📊 Cadena de Producción completa (actual vs meta)

```
Estado actual vs Meta:

🪵 wood (leñador)
   ├→ 🪚 planks (aserradero)           ✅ LISTO
   ├→ 🛢️ charcoal (horno)              ✅ LISTO
   └→ 🔥 combustible directo            ✅ LISTO

⛏️ iron_ore (minero)
   └→ 🔩 iron_ingot (fundición)         ✅ LISTO
       └→ 🔨 tools (herrería)           ❌ SPRINT 1

🪚 planks + 🔩 iron_ingot
   └→ 🔨 tools (herrería)              ❌ SPRINT 1

🌾 wheat (farm)
   └→ 🍞 bread (panadería)             ❌ SPRINT 2

🐟 río/lago
   └→ 🐟 fish (fishing_hut)            ❌ SPRINT 2

🦌 deer (caza)
   └→ 🥩 raw_meat → cooked_meat        ✅ PARCIAL (sin hunter_lodge formal)
```

### ❌ Pendiente

#### 1.4-A Herramientas (tools) — Incluido en 1.3-A/B

#### 1.4-B Pesca 🟡 2 días

**¿Por qué?** Con 10+ aldeanos, las bayas y la carne de deer no son suficientes. La pesca abre una fuente de comida RENOVABLE e INFINITE junto a cualquier río o lago.

**Lógica:**
- Nuevo edificio: `fishing_hut` (5 wood, 2 stone). Debe colocarse JUNTO a agua (validación con `is_water_at`)
- Nuevo job: `fisherman`. El aldeano va a la orilla, "pesca" por 8-12 segundos, produce 1-2 `fish`
- Nuevo state: `FishermanState.gd` — caminar a orilla → pescar (animación idle+bobbing) → depositar en almacén
- Los peces NO se agotan (a diferencia de berry patches o rocks) — esto es intencional para dar comida estable late-game

#### 1.4-C Caza Mejorada 🟡 2 días

**¿Por qué?** Actualmente la caza es "pasiva" — solo obtienes carne si un deer muere (por lobos o combate). El hunter lodge formaliza la caza como un OFICIO con producción constante.

**Lógica:**
- Nuevo edificio: `hunter_lodge` (6 wood, 3 stone)
- Nuevo job: `hunter`. El aldeano BUSCA deer activamente, los persigue y mata
- Nuevo state: `HunterState.gd` — buscar deer (EntityTracker query) → perseguir → atacar → recoger raw_meat → depositar
- Drop: Buck=3 meat, Doe=2, Fawn=1 (ya existe en `Deer3D.gd`)
- **Balance:** El hunter es más eficiente que esperar a que mueran deers, pero requiere arma (si tools existe)

---

## 1.5 🌦️ Clima y Ciclo de Día/Noche

### 🎯 ¿Por qué existe?

El clima crea CICLOS TEMPORALES. Sin estaciones, el juego sería monótono — siempre la misma producción, misma velocidad, sin urgencia. Las estaciones crean planificación: "debo guardar comida antes del invierno" y "debo tener leña para sobrevivir el frío".

### 🧠 Lógica implementada

- **Ciclo día/noche** — Aldeanos trabajan de día, duermen de noche. Vigías trabajan de noche
- **4 estaciones** (2 min de juego real cada una = 8 min un año completo)
  - **Primavera** — Producción alta, árboles rebrotan, bayas empiezan
  - **Verano** — Producción normal, riesgo de sequía (-50% cosechas)
  - **Otoño** — Pico de cosecha, últimas bayas
  - **Invierno** — Farms producen 0, bayas producen 0, leña consumida ×2, warmth importa
- **Lluvia determinística** — Calculada por seed, afecta visual + mood
- **Warmth** — En invierno, aldeanos sin casa o sin leña se enfrían → se enferman → health baja

### ❌ Pendiente

#### 1.5-A Nieve Visual 🟡 1-2 días

**¿Por qué?** El invierno se SIENTE pero no se VE. Actualmente el terreno es verde todo el año. La nieve da feedback visual inmediato de que la estación cambió.

**Lógica:**
- Shader uniform `snow_amount` (0.0 a 1.0) en el material de terreno
- En invierno: lerp gradual de vertex color hacia blanco en zonas planas (no en laderas empinadas, donde la nieve no se acumula)
- Los techos de los edificios también se blanquean (material override temporal)
- Partículas de nieve cayendo (GPUParticles3D con gravity + wind)

#### 1.5-B Congelación de Ríos 🟡 1 día

**¿Por qué?** Complementa la nieve y crea gameplay: si el río se congela, los aldeanos no pueden pescar ni beber del río. Deben usar pozos.

**Lógica:**
- En invierno, cambiar el material del agua a semi-transparente blanco con roughness 0.9 (hielo)
- `is_water_frozen()` retorna true en las zonas de río/lago
- Pescadores reciben estado `WAITING` hasta primavera
- Aldeanos sedientos priorizan pozos sobre ríos congelados

---

## 1.6 💾 Save/Load

### 🎯 ¿Por qué existe?

Obvio: nadie quiere perder 2 horas de progreso. Pero la implementación NO es trivial en un juego con 500+ entidades con estado.

### 🧠 Lógica implementada

`SaveManager.gd` serializa TODO:
- Posición, estado, necesidades, inventario, oficio de cada aldeano
- Cada edificio con su fase de construcción, resources pendientes, workers asignados
- Estado del terreno (qué árboles están cortados, qué rocas agotadas)
- Fog of war (Image de 200×200)
- Estación actual, hora del día, seed del mundo
- Posición de cámara

### ❌ Pendiente

#### 1.6-A Múltiples Saves 🟢 medio día
**¿Por qué?** Actualmente solo hay 1 slot. El jugador no puede tener una partida "segura" y una "experimental".
**Lógica:** 3-5 slots con nombre. UI de selección al cargar. Cada save es un archivo JSON separado.

#### 1.6-B Thumbnails de Guardado 🟢 medio día
**¿Por qué?** Para identificar visualmente qué save es cuál.
**Lógica:** Al guardar, capturar screenshot de la viewport, redimensionar a 256×144, guardar como .png junto al save JSON.

---

## 1.7 📱 UI y HUD

### 🎯 ¿Por qué existe?

La UI es la INTERFAZ entre el jugador y la simulación. Sin buena UI, el jugador no sabe cuántos recursos tiene, no puede dar órdenes, no entiende qué pasa.

### 🧠 Lógica implementada

- **HUD superior** — Muestra recursos (wood, stone, food, iron, etc.), población, estación
- **Menú de construcción** — Categorías (viviendas, producción, militar, etc.) con costos
- **Control de velocidad** — ×1, ×2, ×3, ×5 y pausa
- **Minimapa** — Integrado con fog of war, muestra aldeanos/lobos/edificios en tiempo real
- **Notificaciones** — EventLog con historial de eventos importantes
- **Cámara RTS** — WASD + zoom + rotación + selection box
- **Tooltips** — Hover sobre edificios/aldeanos muestra info
- **UITheme** — Sistema de theming para consistencia visual

### ❌ Pendiente

#### 1.7-A Panel de Recursos Mejorado 🟡 1-2 días
**¿Por qué?** Con 8+ recursos, el HUD actual se queda corto. No muestra tendencias (subiendo/bajando).
**Lógica:** Mostrar ↑↓ iconos junto a cada recurso con rate de producción vs consumo. Color verde si positivo, rojo si negativo.

#### 1.7-B Tutorial/Guía 🟡 2 días
**¿Por qué?** Sin tutorial, el jugador nuevo no sabe qué hacer primero. Necesita guía: "construye una choza → asigna un leñador → construye un pozo".
**Lógica:** `TutorialSystem.gd` con steps secuenciales, highlight de botones, flechas direccionales.

#### 1.7-C Estadísticas 🟡 1-2 días
**¿Por qué?** El jugador quiere saber: ¿cuánta madera produje hoy? ¿cuántos aldeanos murieron? ¿cuánto food consumí?
**Lógica:** `StatsPanel.gd` con historial por estación. Gráficos simples (barras).

#### 1.7-D Panel de Aldeano Detallado 🟡 1 día
**¿Por qué?** Al seleccionar un aldeano, actualmente solo ves nombre y estado. Falta: barras de necesidades, skills con XP, trait, historial.
**Lógica:** Panel lateral con barras hunger/thirst/energy/health/happiness + skill levels + trait icon + "último trabajo".

---

## 1.8 🔊 Audio

### 🎯 ¿Por qué es importante?

Un juego sin sonido se siente MUERTO. El audio da vida:
- **Inmersión**: Pájaros en el bosque, agua del río, viento en las montañas
- **Feedback**: El "clank" del hacha confirma que el leñador trabaja
- **Emoción**: Música suave en paz, intensa en combate

### ❌ Todo Pendiente

#### 1.8-A Sonidos Ambiente 🟡 2 días
**Lógica:** AudioStreamPlayer3D colocados en zonas: pájaros en bosques, grillos de noche, agua en ríos, viento en montañas. Volumen basado en distancia de cámara.

#### 1.8-B Efectos de Acción 🟡 1-2 días
**Lógica:** Hacha al cortar, martillo al construir, campana de alarma, sonido de combate. Triggered por estados de IA.

#### 1.8-C Música 🟡 2-3 días
**Lógica:** 3-4 tracks ambientales que rotan. Tema suave para paz, tema tenso para combate, tema melancólico para invierno. Crossfade entre tracks según GameState.
# ═══════════════════════════════════════════════════
# FASE 2 — COMBATE Y DEFENSA ⏳ ~2-3 meses
# ═══════════════════════════════════════════════════

## 🎯 ¿Por qué existe esta fase?

Sin amenazas, el juego es un sandbox sin tensión. El combate convierte la aldea de un "pueblo bonito" en una **fortaleza que NECESITA ser defendida**. Da propósito a las murallas, al cuartel, a la producción de armas, y crea momentos de adrenalina cuando suena la alarma.

### 🧠 Cómo funciona el combate actual

El sistema de combate tiene 3 capas:

```
AMENAZAS NATURALES (Lobos)
  └→ Lobos individuales y manadas atacan aldeanos/deer
  └→ El jugador NO puede evitarlos — son parte de la ecología

AMENAZAS HUMANAS (Bandidos)
  └→ Raids organizados que atacan edificios y roban recursos
  └→ El jugador DEBE prepararse con defensas y milicia

SISTEMA DE DEFENSA (Alarma + Milicia + Estructuras)
  └→ Detección automática → reclutamiento → combate → resolución
```

---

## ✅ Lo que ya tenemos implementado

### Sistema de Combate (CombatData.gd)

5 armas disponibles con stats diferenciados:

| Arma | Daño base | Velocidad de ataque | Rango | Cómo se obtiene |
|---|---|---|---|---|
| Fists (puños) | 3 | 1.0s | 1.5u | Siempre disponible |
| Knife (cuchillo) | 8 | 0.8s | 2.0u | 1 iron_ingot |
| Spear (lanza) | 12 | 1.2s | 3.5u | 1 iron_ingot + 1 wood |
| Sword (espada) | 18 | 1.0s | 2.5u | 2 iron_ingot + 1 planks |
| Bow (arco) | 10 | 1.5s | 15.0u | 1 wood + 1 iron_ingot |

3 armaduras:

| Armadura | Reducción de daño | Cómo se obtiene |
|---|---|---|
| Clothes (ropa) | 0% | Default |
| Leather | 20% | 3 raw_meat (pieles) |
| Iron | 40% | 3 iron_ingot |

**Cálculo de daño:** `daño_final = daño_arma × (1 - reducción_armadura) × factor_aleatorio(0.8-1.2)`

### Sistema de Alarma (AlarmSystem.gd)

**Lógica de la alarma:**
1. **Detección automática** — Vigía en watchtower detecta amenaza en radio 30u → alarma automática
2. **Alarma manual** — Jugador presiona **B** para alarma general
3. **Reclutamiento** — Al sonar alarma, aldeanos asignados a barracks cambian a `MilitiaState`
4. **Fase de Rally** — Milicia se agrupa en el barracks (punto de rally)
5. **Patrullaje** — Buscan amenazas. Si encuentran enemigo → combat

### Lobos (Wolf3D + WolfManager3D)

**¿Por qué lobos?** Son la amenaza CONSTANTE del juego. No atacan edificios, pero cazan aldeanos solitarios. El jugador aprende rápido a no enviar aldeanos solos al bosque.

**IA del lobo — 8 estados:**
| Estado | Comportamiento | Detalles |
|---|---|---|
| IDLE | Descanso en guarida | Pack se queda en zona base |
| WANDERING | Merodeo territorial | Radio 50u de la guarida |
| STALKING | Acecho sigiloso | 35% velocidad, acercamiento lento |
| CHASING | Persecución | Velocidad máxima, fatiga progresiva |
| ATTACKING | Combate | Muerde, retrocede, muerde |
| EATING | Devorando presa | Después de matar deer/aldeano |
| FLEEING | Huyendo | Health < 30%, corre a guarida |
| HOWLING | Llamada de manada | Alpha convoca pack en 35u radius |

**Tipos de lobo:** Pup (30 HP), Normal (60 HP), Alpha (100 HP)

**Pack hunting:** Cuando el Alpha detecta presa → howl → todos los lobos en 35u se unen. Esto crea RAIDS de lobos que son peligrosos para aldeanos sin milicia.

### Bandidos (Bandit3D + BanditManager3D)

**¿Por qué bandidos?** Son amenaza que escala con el jugador. Los lobos son peligro temprano, los bandidos son peligro MID/LATE game.

**Comportamiento:** Raids organizados. Los bandidos:
1. Aparecen en el borde del mapa (spawn basado en día de juego)
2. Marchan hacia la aldea
3. Atacan murallas primero (las empalizadas tienen 80 HP)
4. Si rompen muralla → atacan edificios y roban recursos
5. Si milicia responde → combate directo

### Otros sistemas implementados

| Sistema | Script | Función |
|---|---|---|
| ArrowProjectile | `ArrowProjectile.gd` | Proyectiles de arco con velocidad y gravedad |
| WeaponMeshes | `WeaponMeshes.gd` | Visuales de armas en manos de aldeanos |
| ThreatManager | `ThreatManager.gd` | Centraliza todas las amenazas activas |
| EntityTracker | `EntityTracker.gd` | Hash espacial O(1) para detección de proximidad |
| Empalizada | `BuildingData3D.gd` | 80 HP, defensa básica (3 wood/tramo) |
| Cuartel | idem | 6 slots de milicia (15 wood, 10 stone) |
| Torre vigía | idem | Detección 30u, 1 watchman nocturno |

---

## ❌ Pendiente de Fase 2 — Qué falta y por qué

### 2-A Raids Escalados 🟡 2 días

**¿Por qué?** Actualmente los raids son de dificultad fija. Con 50 aldeanos y muros de piedra, los bandidos son triviales. Sin escalado, el combate pierde relevancia después de 20 min.

**Lógica:**
```
raid_difficulty = (population × 0.5) + (day × 0.3) + (building_count × 0.1)

Nivel 1 (diff 1-5):    2-3 bandidos con cuchillo
Nivel 2 (diff 6-12):   4-6 bandidos con lanza + 1 arquero
Nivel 3 (diff 13-20):  6-8 bandidos con espada + 2 arqueros + 1 líder con armadura
Nivel 4 (diff 21+):    10+ bandidos + ariete (ASEDIO — conecta con 2-E)
```
- **Timer entre raids:** `120 + random(60)` segundos de juego (el jugador tiene tiempo para prepararse)
- **Warning:** 30 segundos antes del raid, notificación "¡Bandidos avistados al norte!"

### 2-B Muros de Piedra 🟡 1-2 días

**¿Por qué?** La empalizada (80 HP) no aguanta raids Nivel 3+. Los muros de piedra son la progresión natural de defensa.

**Lógica:**
- Costo: 5 stone/tramo + 1 iron_ingot/tramo
- HP: 300 (3.75× más que empalizada)
- **Upgrade in-place:** El jugador puede "mejorar" empalizada existente → muro de piedra sin demoler
- Requiere: Village Level 3 (tech tree)
- Los bandidos necesitan más tiempo para romperla → da tiempo a milicia para responder

### 2-C Puertas 🟡 1-2 días

**¿Por qué?** Sin puertas, los muros son inútiles. Los aldeanos no pueden pasar su propia muralla. Las puertas permiten tráfico controlado.

**Lógica:**
- Se colocan SOBRE un segmento de muro
- Estado: ABIERTA (aldeanos pasan libremente) / CERRADA (bloquea todo)
- El jugador puede cerrar manualmente (hotkey) o auto-cerrar en alarma
- HP de puerta: 60% del HP del muro (punto débil — los bandidos atacan puertas primero)
- NavMesh se actualiza al abrir/cerrar

### 2-D Balista/Catapulta 🟡 2-3 días

**¿Por qué?** La milicia cuerpo a cuerpo no escala contra raids Nivel 4+. Se necesita artillería para damage de área.

**Lógica:**
- **Balista:** 1 operador. Daño alto single target (25 dmg). Rate 1 tiro/3s. Rango 20u. Costo: 5 planks + 3 iron_ingot
- **Catapulta:** 2 operadores. Daño de área (15 dmg en 4u radio). Rate 1 tiro/5s. Rango 25u. Requiere piedra como ammo (1 stone/tiro). Costo: 8 planks + 5 iron_ingot
- Se colocan SOBRE muros o en posiciones elevadas
- Nuevo state: `ArtilleryState.gd`

### 2-E Asedio 🟡 3-4 días

**¿Por qué?** Sin asedio, los bandidos solo golpean muros. Con ariete, los raids son un EVENTO serio que requiere estrategia.

**Lógica:**
- **Ariete:** Los bandidos traen un ariete (log grande entre 4 bandidos). Hace ×3 daño a puertas/muros
- **Escaleras:** Bandidos con escaleras bypasean muros → combate cuerpo a cuerpo adentro
- **Defensa activa:** Los aldeanos en muros pueden empujar escaleras. La balista puede destruir ariete
- Esto solo aparece en Raid Nivel 4+ (late game)

---

# ═══════════════════════════════════════════════════
# FASE 3 — MAR Y NAVEGACIÓN ⏳ ~2-3 meses (0% completado)
# ═══════════════════════════════════════════════════

## 🎯 ¿Por qué esta fase?

Hasta ahora el juego ocurre en una isla. El mar abre el juego a EXPANSIÓN, COMERCIO y EXPLORACIÓN marino. Cambia completamente la escala del juego.

### 3-A Océano Dinámico 🔴 1-2 semanas

**¿Por qué?** El borde del mapa actual es vacío. Un océano con olas y espuma remplaza ese vacío por un horizonte real.

**Lógica:**
- Shader de agua con vertex displacement (waves via sin/cos con fase variable)
- Espuma en costas (distance-based alpha de partículas blancas)
- Reflejos del cielo (SSR o cubemap simple)
- Profundidad visual (color más oscuro lejos de la costa)
- Se genera ALREDEDOR de la isla actual

### 3-B Puerto/Muelle 🟡 2-3 días

**Lógica:** Edificio costero. Requisito: debe estar en la costa (borde de isla + agua adyacente). Sirve como punto de embarque/desembarque. Workers cargan/descargan barcos.

### 3-C Astillero 🟡 3-4 días

**Lógica:**
- Construcción de barcos: planks + iron_ingot + tela → barco
- Tipos: Bote pesquero (pequeño, 2 crew), Barco mercante (mediano, 6 crew + cargo), Barco de guerra (grande, 10 crew + armas)
- Tiempo de construcción proporcional al tamaño

### 3-D Navegación 🔴 1-2 semanas

**Lógica:**
- IA de barcos: pathfinding 2D sobre el agua (separado del NavMesh terrestre)
- Rutas entre islas (puntos cardinales + evasión de rocas)
- Velocidad afectada por viento (estacional)

### 3-E Pesca Avanzada 🟡 2-3 días

**Lógica:** Barcos pesqueros van mar adentro, producen más fish que el fishing_hut terrestre. "Caladeros" visibles en el mapa marino con abundancia variable.

### 3-F Combate Naval 🔴 2-3 semanas

**Lógica:** Barcos de guerra con cañones/ballestas montadas. Boarding (abordar barco enemigo para combate cuerpo a cuerpo). Hundimiento con animación de sink.

---

# ═══════════════════════════════════════════════════
# FASE 4 — MULTI-ISLA Y CONQUISTA ⏳ ~2-3 meses (0%)
# ═══════════════════════════════════════════════════

## 🎯 ¿Por qué?

Multi-isla convierte el juego de un city builder en un EMPIRE BUILDER. Ya no gestionas una aldea, gestionas un archipiélago.

### 4-A Mapa Mundial 🔴 1-2 semanas

**Lógica:** Vista zoom-out que muestra todas las islas generadas. Cada isla se genera con el mismo WorldGenerator pero con seed diferente. El jugador puede explorar con barcos para revelar islas.

### 4-B Colonización 🔴 1 semana

**Lógica:** Enviar un barco con 5+ aldeanos + recursos a isla vacía. Se establece un campamento. El jugador puede alternar control entre islas.

### 4-C Comercio Marítimo 🟡 3-4 días

**Lógica:** Rutas comerciales automáticas entre islas propias. Barco mercante va entre puertos X↔Y con carga específica (enviar madera, traer piedra). Balance de "quién produce qué".

### 4-D Diplomacia 🟡 3-4 días

**Lógica:** Islas con NPCs (aldeas IA). Relaciones: Hostil → Neutral → Amistoso → Aliado. Comercio con aldeas aliadas. Tribute a aldeas hostiles para evitar guerra.

### 4-E Guerras entre Islas 🔴 2-3 semanas

**Lógica:** Invasión naval. Enviar flotilla + tropas. Desembarco en playa. Combate terrestre con la IA defendiendo. Conquistar = controlar esa isla.

---

# ═══════════════════════════════════════════════════
# FASE 5 — FANTASÍA Y MAGIA ⏳ ~2-3 meses (0%)
# ═══════════════════════════════════════════════════

## 🎯 ¿Por qué?

La fantasía es el "twist" que diferencia este juego de _Farthest Frontier_ o _Banished_. Agrega la capa de ASOMBRO que el medieval realista no puede dar.

### 5-A Sistema de Magia 🔴 1-2 semanas

**Lógica:**
- Nuevo recurso: `mana` — se genera en "fuentes de magia" (nodos del mapa, descubribles via fog of war)
- Pool global de mana (como recursos)
- Hechizos: curación masiva (sana todos los aldeanos), tormenta (daña enemigos), cosecha acelerada (duplica producción 1 temporada)
- Cooldowns por hechizo

### 5-B Torre de Mago 🟡 3-4 días

**Lógica:** Edificio especial. Requiere rare materials (gemas de cueva). Un aldeano asignado como "mage" investiga hechizos nuevos con el tiempo. Tech tree mágico paralelo al tech tree normal.

### 5-C Criaturas Fantásticas 🔴 2-3 semanas

**Lógica:**
- **Dragones:** Boss volador. Aparece cada X días. Ataca edificios con fuego. Se puede derrotar con balistas + magia
- **Trolls:** Mini-boss terrestre. Más fuerte que bandidos. Puede ser derrotado por milicia fuerte
- **Elementales:** Neutrales. Protegen fuentes de magia. Se vuelven hostiles si el jugador recolecta demasiado mana

### 5-D Bosses 🔴 1-2 semanas

**Lógica:** Enemigos únicos con mecánicas especiales (fases de combate, ataques AoE, debuffs). Rewards: artefactos legendarios.

### 5-E Árbol de Investigación Mágico 🟡 3-4 días

**Lógica:** Paralelo al tech tree de aldea. Nivel 1: hechizos básicos. Nivel 2: encantamientos de armas. Nivel 3: invocaciones.

### 5-F Artefactos 🟡 2-3 días

**Lógica:** Items legendarios equipables: Espada de Fuego (+50% daño + DoT), Escudo Rúnico (bloqueo mágico), Anillo de Cosecha (producción +30%).

---

# ═══════════════════════════════════════════════════
# FASE 6 — PULIDO Y CONTENIDO ⏳ ~1-2 meses (0%)
# ═══════════════════════════════════════════════════

## 🎯 ¿Por qué?

Antes de release, todo necesita PULIDO. Las mecánicas pueden funcionar, pero si los números no están balanceados, la UI no es responsiva, o no hay sonido, el juego no se siente completo.

### 6-A Balanceo General 🟡 1 semana
Ajustar: costos de edificios, yields de recursos, velocidades de producción, rates de combate. Playtesting extensivo.

### 6-B Efectos Visuales Premium 🟡 1 semana
Partículas (fuego, humo, polvo), post-process (bloom sutil, vignette), mejorar materiales de edificios.

### 6-C Soundtrack Completo 🟡 1 semana
Música dinámica: tema de paz, tema de combate, tema de invierno, tema de descubrimiento. Crossfade automático.

### 6-D Tutorial Completo 🟡 3-4 días
Expandir el tutorial básico de 1.7-B a una campaña tutorial de 15-20 min.

### 6-E UX Polish 🟡 1 semana
Animaciones de UI (fade in, slide), feedback háptico, sonidos de click, transiciones suaves.

### 6-F Localización 🟡 1 semana
ES/EN mínimo. Sistema de claves de traducción. Archivos `.po` o `.csv`.

### 6-G Ganadería 🟡 1-2 semanas
**¿Por qué?** Diversifica la economía de comida y añade un sistema de gestión de animales domésticos.
- Ovejas: producen lana (para ropa de invierno)
- Vacas: producen leche + carne
- Pastor: job dedicado, pastorea animales en áreas designadas
- Corral: edificio que protege animales de lobos

### 6-H Comercio Terrestre 🟡 1-2 semanas
**¿Por qué?** Antes de la navegación marítima, el comercio terrestre da un sabor de intercambio.
- Caravanas NPC que visitan la aldea periódicamente
- El jugador compra/vende recursos con ellos
- Precios variables basados en oferta/demanda
# ═══════════════════════════════════════════════════
# SPRINTS DE EJECUCIÓN FASE 1 + ARQUITECTURA TÉCNICA
# ═══════════════════════════════════════════════════

---

## 📋 Orden de Ejecución por Sprints (Fase 1)

### Sprint 1 — Calidad de Vida (1 semana)

**Objetivo:** Resolver los problemas más críticos de gameplay actual y abrir la cadena de herramientas.

| #   | Tarea                                | ID    | Esfuerzo    | Depende de | ¿Por qué ahora? |
| --- | ------------------------------------ | ----- | ----------- | ---------- | --- |
| 1   | Balance de IA (umbrales comer/beber) | 1.2-A | 🟢 15 min   | —          | Los aldeanos se mueren de hambre con comida al lado. Es EL bug #1 |
| 2   | Herrería (blacksmith)                | 1.3-A | 🟡 1 día    | —          | Cierra la cadena iron_ingot → tools. Sin esto, no hay progresión |
| 3   | Sistema de herramientas              | 1.3-B | 🟡 2 días   | 1.3-A      | Da PROPÓSITO a la herrería. Sin consumo de tools, la herrería sobra |
| 4   | Panel de recursos mejorado           | 1.7-A | 🟡 1-2 días | —          | El jugador necesita ver tendencias para tomar decisiones informadas |

### Sprint 2 — Cadenas y Progresión (1-2 semanas)

**Objetivo:** Completar todas las cadenas de producción y dar estructura al crecimiento.

| #   | Tarea               | ID    | Esfuerzo    | Depende de | ¿Por qué ahora? |
| --- | ------------------- | ----- | ----------- | ---------- | --- |
| 5   | Panadería           | 1.3-C | 🟢 1 día    | —          | wheat no tiene uso. Pan es la mejor comida, incentiva farms |
| 6   | Progresión de aldea | 1.3-E | 🟡 2-3 días | 1.3-A      | Sin tech tree, todo está desbloqueado desde el inicio. Sin arco de progresión |
| 7   | Pesca               | 1.4-B | 🟡 2 días   | —          | Comida renovable infinita. Estabiliza economía de comida |
| 8   | Caza mejorada       | 1.4-C | 🟡 2 días   | —          | Los deers existen pero no son aprovechados como cadena formal |

### Sprint 3 — Experiencia del Jugador (1-2 semanas)

**Objetivo:** Hacer el juego accesible y dar feedback al jugador.

| #   | Tarea                        | ID      | Esfuerzo    | Depende de | ¿Por qué ahora? |
| --- | ---------------------------- | ------- | ----------- | ---------- | --- |
| 9   | Tutorial/Guía                | 1.7-B   | 🟡 2 días   | —          | Jugador nuevo no sabe qué hacer. Tutorial es la puerta de entrada |
| 10  | Panel de aldeano detallado   | 1.7-D   | 🟡 1 día    | —          | Seleccionar aldeano no dice nada útil. Necesitas barras y skills |
| 11  | Estadísticas acumuladas      | 1.7-C   | 🟡 1-2 días | —          | "¿Cuánta madera produje esta temporada?" — Feedback de gestión |
| 12  | Múltiples saves + thumbnails | 1.6-A/B | 🟢 1 día    | —          | QoL básico. Un solo slot de save es inaceptable |

### Sprint 4 — Inmersión (1-2 semanas)

**Objetivo:** Darle VIDA al mundo con audio, visuales estacionales y demografía.

| #   | Tarea                  | ID    | Esfuerzo    | Depende de | ¿Por qué ahora? |
| --- | ---------------------- | ----- | ----------- | ---------- | --- |
| 13  | Sonidos ambiente       | 1.8-A | 🟡 2 días   | —          | Juego silencioso = juego muerto. Audio es 50% de la inmersión |
| 14  | Efectos de acción      | 1.8-B | 🟡 1-2 días | —          | Confirma acciones visualmente: hacha, martillo, campana |
| 15  | Nieve visual           | 1.5-A | 🟡 1-2 días | —          | El invierno se siente pero no se ve. Nieve es impacto visual inmediato |
| 16  | Nacimiento de aldeanos | 1.2-B | 🟡 2-3 días | —          | Sin nacimientos, la aldea no crece orgánicamente |
| 17  | Muerte natural         | 1.2-C | 🟢 1 día    | —          | Sin muerte, no hay presión ni tensión a largo plazo |

---

## 🏗️ Arquitectura Técnica del Proyecto

### Estructura de Carpetas (104 scripts)

```
scripts/
├── autoload/              ← 7 Singletons globales
│   ├── EventLog.gd        ← Historial de eventos
│   ├── GameManager3D.gd   ← Coordinador maestro
│   ├── LoadingOverlay.gd  ← UI de carga
│   ├── ResourceManager.gd ← Pool global de recursos
│   ├── SaveManager.gd     ← Serialización completa
│   ├── Services.gd        ← Locator de servicios
│   └── UITheme.gd         ← Tema visual unificado
│
├── buildings/             ← 11 scripts de construcción
│   ├── BuildPlacement.gd  ← Ghost + validación + collision test
│   ├── BuildingData3D.gd  ← Catálogo de tipos y costos
│   ├── BuildingInstance.gd← Instancia individual de edificio
│   ├── BuildingManager3D.gd ← Coordinador central
│   ├── BuildingProgressUI.gd ← Barras 3D flotantes
│   ├── BuildingQueries.gd ← "Almacén más cercano con espacio"
│   ├── BuildingSerializer.gd ← Save/load de edificios
│   ├── BuildingVisuals.gd ← Meshes, andamios, opacidad
│   ├── ConstructionManager.gd ← delivering→building→complete
│   ├── ConstructionSite.gd ← Datos de un sitio de construcción
│   ├── PlotPlacement.gd   ← 4 puntos Manor Lords
│   ├── PlotVisuals.gd     ← Cercas perimetrales
│   └── RoadPlacement.gd   ← Colocación de caminos
│
├── combat/                ← 4 scripts de combate
│   ├── AlarmSystem.gd     ← Detección + reclutamiento
│   ├── ArrowProjectile.gd ← Proyectiles de arco
│   ├── CombatData.gd      ← Stats de armas y armaduras
│   └── WeaponMeshes.gd    ← Visuales de armas
│
├── core/                  ← 4 scripts centrales
│   ├── EntityTracker.gd   ← Hash espacial O(1)
│   ├── Main.gd            ← Entry point del juego
│   ├── MovementUtils.gd   ← Utilidades de movimiento
│   └── RTSCamera.gd       ← Cámara RTS completa
│
├── enemies/               ← 5 scripts de enemigos
│   ├── Bandit3D.gd        ← IA de bandido individual
│   ├── BanditManager3D.gd ← Spawn + raids
│   ├── Wolf3D.gd          ← IA de lobo (8 estados)
│   ├── WolfManager3D.gd   ← Pools + manadas
│   └── helpers/WolfCombat.gd ← Lógica de combate lobo
│
├── entities/              ← 40+ scripts de entidades (aldeanos + fauna)
│   ├── Villager3D.gd      ← Aldeano principal
│   ├── VillagerManager3D.gd ← Lifecycle de población
│   ├── VillagerNeeds3D.gd ← Necesidades (C++ extension)
│   ├── Deer3D.gd          ← IA de ciervo
│   ├── DeerManager3D.gd   ← Pool + manejo de ciervos
│   ├── ThreatManager.gd   ← Centralización de amenazas
│   ├── helpers/           ← 6 helpers del aldeano
│   │   ├── VillagerCombat.gd
│   │   ├── VillagerDecision.gd
│   │   ├── VillagerFood.gd
│   │   ├── VillagerMovement.gd
│   │   ├── VillagerVisual.gd
│   │   └── VillagerWork.gd
│   └── states/            ← 28 state classes
│       ├── VillagerState.gd (base)
│       ├── IdleState.gd, WanderingState.gd, ...
│       └── (28 total — ver detalle en Parte 1)
│
├── world/                 ← Scripts de generación de mundo
│   ├── WorldGenerator3D.gd
│   ├── WorldTerrain.gd
│   ├── WorldNoise.gd
│   ├── WorldRiver.gd
│   ├── WorldWater.gd
│   ├── WorldVegetation.gd
│   ├── WorldAssets.gd
│   ├── WorldCache.gd
│   └── WorldMapFog.gd
│
└── ui/                    ← Scripts de interfaz
    ├── HUD, Minimap, BuildMenu, etc.
```

### ⚡ Optimizaciones Implementadas (Por qué el juego corre a 60-120 FPS)

| Capa | Optimización | Impacto | Cómo funciona |
|---|---|---|---|
| **GPU** | MultiMesh Batching | 600 draw calls → 1 | Todos los árboles del mismo tipo en un solo MultiMesh |
| **GPU** | Vertex Shader Wind | 0 CPU para viento | Sin() wave en vertex shader, no script |
| **GPU** | Shadow Culling | ~40% GPU savings | Sombras solo en edificios/personajes, no en naturaleza |
| **GPU** | Fog Shader 4-octave FBM | ~60% menos noise | Reducido de 6 a 4 octaves, sin domain warping |
| **GPU** | Frustum Culling (4×4 chunks) | Solo renderiza lo visible | 16 chunks independientes con culling automático |
| **CPU** | Staggered AI (3 frames) | CPU ÷ 3 para IA | Solo 1/3 de aldeanos procesan lógica pesada por frame |
| **CPU** | EntityTracker (Hash Espacial) | O(1) detección | Grid-based hash en vez de O(N²) distance checks |
| **CPU** | Object Pooling (Wolves/Deer) | 0 allocations | Reciclar entidades en vez de queue_free() |
| **CPU** | Water Grid Cache O(1) | Pathfinding sin costo | PackedByteArray 250×250 precomputado |
| **CPU** | Fog batch flush | 1 texture update | Acumular cambios y enviar al GPU en un solo flush |

---

## 📊 Resumen Final: Estado Actual vs Meta

### Fase 1 — Cimientos (~80% completo)

| Área | Completado | Pendiente clave |
|---|---|---|
| 🌍 Mundo Procedural | 10/10 sistemas | Cuevas, POIs |
| 🧑 IA Aldeanos | 28 states, 6 helpers, necesidades, traits | Balance umbrales, nacimiento, muerte |
| 🏗️ Construcción | 18 edificios, 4 fases, parcelas | Herrería, herramientas, panadería, mercado, tech tree |
| 📦 Recursos | 7 materiales, 10 comidas, 4 cultivos | tools, pesca, caza formal |
| 🌦️ Clima | Día/noche, 4 estaciones, warmth | Nieve visual, ríos congelados |
| 💾 Save/Load | Completo (1 slot) | Multi-save, thumbnails |
| 📱 UI | HUD, minimapa, build menu, cámara RTS | Recursos mejorado, tutorial, stats, panel aldeano |
| 🔊 Audio | 0% | Todo pendiente (ambiente, efectos, música) |

### Fase 2 — Combate (~50% completo)

| Completado | Pendiente |
|---|---|
| 5 armas, 3 armaduras, ArrowProjectile | Raids escalados |
| AlarmSystem, MilitiaState, WatchmanState | Muros de piedra |
| Wolf3D (8 estados, pack hunting) | Puertas |
| Bandit3D (raids, destrucción) | Balista/Catapulta |
| EntityTracker O(1) | Asedio (ariete, escaleras) |
| Empalizada 80 HP, Cuartel, Torre vigía | — |

### Fases 3-6 — 0% completo

Todo por implementar. Orden estricto: Fase 3 (Mar) → Fase 4 (Multi-isla, depende de tener barcos) → Fase 5 (Fantasía, depende de tener combate maduro) → Fase 6 (Pulido, siempre al final).

---

## 🕐 Estimación Total de Tiempo

| Fase | Estimación | Prerequisitos |
|---|---|---|
| Fase 1 (completar) | ~4-6 semanas (4 sprints) | — |
| Fase 2 (completar) | ~3-4 semanas | Fase 1 completa |
| Fase 3 | ~8-12 semanas | Fase 2 completa |
| Fase 4 | ~8-12 semanas | Fase 3 completa |
| Fase 5 | ~8-12 semanas | Fase 2 completa (mín) |
| Fase 6 | ~4-8 semanas | Todo lo demás |
| **TOTAL ESTIMADO** | **~8-12 meses** | — |
