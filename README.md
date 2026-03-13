# 🏰 Medieval Village 3D

Un juego de simulación y supervivencia medieval en 3D inspirado en **Farthest Frontier** y **Manor Lords**, desarrollado en **Godot 4.6**.

![Godot](https://img.shields.io/badge/Godot-4.6-blue) ![Status](https://img.shields.io/badge/Status-En%20Desarrollo-yellow) ![FPS](https://img.shields.io/badge/FPS-120+-green)

---

## 🎮 Concepto

Comenzás con un pequeño campamento y 5 aldeanos en un mundo de 500×500 generado proceduralmente. Debés recolectar recursos, construir tu aldea, alimentar a tu pueblo y sobrevivir a los lobos y las estaciones mientras explorás un mapa cubierto por nubes de niebla de guerra.

---

## ✅ Features Implementadas

### 🌍 Generación Procedural del Mundo

- **Mapa de 500×500** unidades (world_size = 250)
- **5 biomas** distintos: Pradera, Bosque, Bosque de Pinos, Tierras Altas, Humedal
- **Terreno realista** con múltiples capas de noise (altura, crestas, micro-detalle)
- **Colinas pronunciadas** con relieve natural
- **Ríos serpenteantes** con meandros y ramificaciones naturales
- **Lagos orgánicos** con formas irregulares (multi-lóbulo) y lirios acuáticos
- **Mapa único** cada partida (seed basado en tiempo real)
- **Terreno dividido en 16 chunks** (4×4) para frustum culling eficiente

### 🧑 Sistema de Aldeanos (IA completa)

- **5 aldeanos iniciales** con nombres únicos y personalidades
- **Sistema de necesidades**: Hambre, Energía, Sed, Felicidad, Calor
- **Máquina de estados**: Idle, Caminando, Recolectando, Comiendo, Durmiendo, Huyendo
- **Rasgos de personalidad**: Madrugador, Noctámbulo, Glotón, etc.
- **Ciclo día/noche**: Trabajan de día, duermen de noche
- **Pathfinding**: NavigationMesh con soporte para pendientes de 70°
- **IA escalonada**: Lógica pesada cada 3 frames para optimización
- **Muerte por inanición** con período de gracia de 1.5 días

### 🐺 Sistema de Lobos (Depredadores)

- **Guaridas** distribuidas por el mapa con manadas
- **3 tipos**: Cachorro, Normal, Alfa (con estadísticas diferentes)
- **IA de caza**: Merodear → Acechar → Perseguir → Atacar → Comer
- **Comportamiento de manada**: El alfa aúlla para llamar a los demás
- **Cansancio progresivo**: Velocidad decae con la persecución
- **Agresividad estacional**: Más peligrosos en invierno
- **Huyen de grupos** de 3+ aldeanos
- **Object pooling**: Lobos muertos se reciclan en vez de destruirse

### 🦌 Sistema de Ciervos (Fauna)

- **3 tipos**: Cervatillo (30%), Cierva (45%), Ciervo macho (25%)
- **IA natural**: Pastar, Merodear, Huir de lobos y aldeanos
- **Zigzag al huir** para despistar depredadores
- **Detección de amenazas** con spatial hash O(1)
- **Population estacional**: Más en verano, menos en invierno
- **Object pooling**: Reciclaje de entidades muertas

### 🏕️ Campamento y Construcción

- **Fogata** con luz cálida omnidireccional (ilumina de noche)
- **Tienda** con animación sutil
- **5 tipos de edificios**: Casa, Leñador, Pozo, Almacén, Granero
- **Sistema de costos**: Madera + Piedra por edificio

### 🫐 Sistema de Recursos

- **Bayas**: 5-9 parches por mapa con regeneración automática
- **Producción estacional**: 25% primavera → 100% verano → 60% otoño → 0% invierno
- **Madera y Piedra**: Recolectables del mapa
- **Carne**: Drop de ciervos cazados

### ☁️ Fog of War (Nubes estilo Farthest Frontier)

- **Nubes blancas volumétricas** cubren el mapa al inicio
- **Shader procedural** con FBM noise + viento animado
- **Completamente opaco**: El jugador NO puede ver lo que hay debajo
- **Revelación reactiva**: Solo actualiza cuando aldeanos se mueven >3 unidades
- **Batch GPU updates**: Un solo flush cada 0.3 segundos
- **Bordes orgánicos**: Las nubes se disuelven suavemente al explorar
- **Minimapa con fog**: Nubes gris claro cubren zonas no exploradas

### 🗺️ Minimapa

- **180×180 px** en la esquina superior derecha
- **Terreno con colores de bioma** reales
- **Fog of war** con shader de nubes (zonas no exploradas)
- **Aldeanos** como puntos cyan
- **Lobos** como puntos rojos (solo en zonas reveladas)
- **Ciervos** como puntos verdes (solo en zonas reveladas)
- **Indicador blanco** que sigue la cámara
- **Actualización optimizada**: Entidades cada 0.5s, no cada frame

### 📷 Cámara RTS

- Vista **top-down** a ~50° de inclinación
- Movimiento con **WASD** (velocidad escalada al mapa grande)
- **Zoom** con scroll del mouse (rango amplio)
- **Rotación** con click medio del mouse
- **Límites dinámicos** basados en el tamaño del mundo
- **Centrada en el campamento** al iniciar automáticamente

### 🎨 HUD e Interfaz

- **Barra superior**: Estación, Día/Hora, Recursos, Población
- **Panel de aldeano**: Click para ver estadísticas, estado, inventario
- **Panel de construcción**: Lista de edificios con costos
- **Controles de velocidad**: Pausa, ×1, ×2, ×3
- **Notificaciones**: Eventos del juego (muertes, ataques, etc.)

---

## 🚀 Optimizaciones de Rendimiento

### GPU (Rendering)

| Optimización                                              | Impacto                            |
| --------------------------------------------------------- | ---------------------------------- |
| **MultiMesh** para árboles (~600)                         | ~600 → ~15 draw calls              |
| **MultiMesh** para rocas (~120)                           | ~120 → ~10 draw calls              |
| **MultiMesh** para arbustos de bayas                      | ~36 → ~3 draw calls                |
| **Sombras OFF** en flora, rocas, arbustos                 | ~30% menos GPU                     |
| **Visibility Range** en vegetación                        | Objetos desaparecen a distancia    |
| **Shadow distance** 120u (antes 200u)                     | ~40% menos shadow map              |
| **Far plane** 350u (antes 500u)                           | No renderiza lo invisible          |
| **Fog shader optimizado** (4 octavas, sin domain warping) | ~60% menos cálculos/pixel          |
| **Label3D solo en debug**                                 | ~22 draw calls menos en producción |
| **Frustum culling** con 16 chunks de terreno              | Solo renderiza chunks visibles     |

### CPU (Lógica)

| Optimización                                | Impacto                               |
| ------------------------------------------- | ------------------------------------- |
| **Staggered AI aldeanos** (cada 3 frames)   | ~66% menos CPU por aldeano            |
| **Staggered AI lobos** (cada 2 frames)      | ~50% menos CPU por lobo               |
| **Staggered AI ciervos** (cada 2 frames)    | ~50% menos CPU por ciervo             |
| **EntityTracker** (spatial hash grid 20×20) | Detección O(1) vs O(n²)               |
| **Cache de groups** (cada 0.25s)            | Evita `get_nodes_in_group()` repetido |
| **Object pooling** lobos y ciervos          | 0ms spawn vs ~3ms creación            |
| **Water grid cache** O(1)                   | `is_water_at()` instantáneo           |
| **Fog reactiva** (batch cada 0.3s)          | 1 GPU update vs 20/frame              |
| **Limpieza de muertos** throttled (cada 1s) | Reduce iteraciones innecesarias       |
| **Lerp suave de altura** en entidades       | Evita jitter en pendientes            |

**Resultado: ~120 FPS** estable en mapa de 500×500.

---

## 📁 Estructura del Proyecto

```
medieval_village3d/
├── assets/
│   ├── kenney/                  # Modelos 3D low-poly (GLB)
│   │   ├── tree_*.glb           # Árboles (18 variantes)
│   │   ├── tree_pine*.glb       # Pinos (19 variantes)
│   │   ├── rock_*.glb           # Rocas (15 variantes)
│   │   └── plant_bush*.glb      # Arbustos (6 variantes)
│   └── characters/              # Modelos de entidades
│       ├── wolf_*.glb           # Lobos (pup, normal, alpha)
│       └── deer.glb             # Ciervos
├── scenes/
│   └── Main.tscn                # Escena principal
└── scripts/
    ├── autoload/
    │   └── GameManager3D.gd     # Estado global, estaciones, día/noche
    ├── core/
    │   ├── Main.gd              # Script principal
    │   ├── RTSCamera.gd         # Cámara RTS con límites dinámicos
    │   └── EntityTracker.gd     # Spatial hash + cache de entidades
    ├── world/
    │   ├── WorldGenerator3D.gd  # Generación procedural + fog reactiva
    │   └── helpers/
    │       ├── WorldTerrain.gd  # Terreno en 16 chunks
    │       ├── WorldWater.gd    # Ríos y lagos orgánicos
    │       ├── WorldVegetation.gd # Árboles, rocas, flora, bayas (MultiMesh)
    │       ├── WorldNoise.gd    # Configuración de noise
    │       └── WorldMapFog.gd   # Fog of war (shader de nubes)
    ├── entities/
    │   ├── Villager3D.gd        # IA del aldeano
    │   ├── VillagerManager3D.gd # Spawn y gestión de aldeanos
    │   ├── Deer3D.gd            # IA del ciervo
    │   ├── DeerManager3D.gd     # Spawn con object pooling
    │   └── helpers/
    │       ├── VillagerNeeds.gd  # Sistema de necesidades
    │       ├── VillagerFood.gd   # Lógica de alimentación
    │       └── VillagerWork.gd   # Lógica de trabajo
    ├── enemies/
    │   ├── Wolf3D.gd            # IA del lobo (8 estados)
    │   ├── WolfManager3D.gd     # Spawn con object pooling
    │   └── WolfCombat.gd        # Sistema de combate
    └── ui/
        ├── Minimap.gd           # Minimapa con fog + entidades
        └── HUD3D.gd             # Interfaz del juego
```

---

## 🛠️ Tecnologías

- **Motor**: Godot 4.6
- **Lenguaje**: GDScript
- **Assets**: Kenney Nature Kit (low-poly GLB)
- **Noise**: FastNoiseLite (Simplex, Simplex Smooth)
- **Rendering**: Forward+, Vertex Colors, MultiMesh, Frustum Culling
- **Shaders**: Custom GLSL (nubes volumétricas con FBM)
- **Pathfinding**: NavigationMesh con bake automático
- **Optimización**: Spatial Hash, Object Pooling, Staggered AI

---

## 🔮 Roadmap

### Completado recientemente

- [x] Agricultura y granjas (4 cultivos, rotación, parcelas 4×4)
- [x] Sistema de clima (lluvia con GPUParticles3D)
- [x] Caminos estilo Manor Lords (curvas Catmull-Rom)
- [x] Minería (choza de minero + MinerState)
- [x] Recolección (choza de recolector + ForagerState)
- [x] Nuevos edificios (Choza, Casa de Piedra, Granja, Recolector, Minero)

### En Progreso

- [ ] Mejores modelos 3D (Blender → GLB)
- [ ] Césped procedural con animación de viento
- [ ] Sistema de comercio

### Futuro

- [ ] Bandidos y raids
- [ ] Enfermedades y curandero
- [ ] Diplomacia y otros asentamientos
- [ ] Minas y recursos subterráneos
- [ ] Muro defensivo y torres

---

## 🎯 Cómo Ejecutar

1. Abrir el proyecto en **Godot 4.6+**
2. Abrir la escena `scenes/Main.tscn`
3. Presionar **F5** o el botón de Play
4. Usar **WASD** para mover la cámara, **scroll** para zoom, **click medio** para rotar

---

## 📝 Notas de Desarrollo

- Cada partida genera un **mapa completamente nuevo** (seed en consola)
- El fog of war se revela **reactivamente** — solo cuando aldeanos se mueven
- **EntityTracker** (autoload) maneja detección espacial O(1) para todas las entidades
- Los lobos y ciervos muertos se **reciclan** del object pool, no se destruyen
- Label3D (emojis 🐺🦌) solo aparecen en modo **debug**
- **120 FPS** estable con mapa 500×500, 5 aldeanos, 9 lobos, 8 ciervos

---

## 📋 Fases del Proyecto

```
FASE 1 — Cimientos ✅ COMPLETA
├── Generación de isla procedural
├── Aldeanos con IA (20 estados)
├── Construcción básica (12 edificios + caminos)
├── Recursos y comida (bayas, árboles, rocas, agricultura)
├── Sistema de clima (lluvia determinística)
└── Save/Load

FASE 2 — Combate y Defensa ⏳ ~2-3 meses
├── Sistema de combate terrestre
├── Bandidos y raids
├── Defensas (murallas, torres)
└── Ejército y reclutamiento

FASE 3 — Mar y Navegación ⏳ ~2-3 meses
├── Océano dinámico
├── Construcción de barcos
├── Navegación entre islas
└── Combate naval

FASE 4 — Multi-isla y Conquista ⏳ ~2-3 meses
├── Mapa mundial con múltiples islas
├── Colonización
├── Comercio marítimo
├── Diplomacia/Guerra

FASE 5 — Fantasía y Magia ⏳ ~2-3 meses
├── Sistema de magia
├── Criaturas fantásticas
├── Bosses
└── Árbol de investigación mágico

FASE 6 — Pulido y Contenido ⏳ ~1-2 meses
├── Balanceo
├── Efectos visuales premium
├── Sonido y música
└── Tutorial y UX
```
