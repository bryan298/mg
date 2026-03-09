# Auditoría Exhaustiva - Medieval Village 3D

Este documento centraliza los hallazgos de la auditoría profunda (archivo por archivo) solicitada para el proyecto `medieval_village3d`. El análisis cubre lógica de ejecución, manejo de memoria, optimizaciones, posibles bugs y mejoras arquitectónicas.

---

## Fase 1: Auditoría Base (Sistemas Críticos)

### 1. `autoload/GameManager3D.gd`

**Estado Actual:** Actúa como un Singleton central para el ciclo de vida,## Fase 3: Entidades (IA) y Comida
**Archivos Relevantes:** `Villager3D.gd`, `VillagerNeeds3D.gd`, `FoodStorage3D.gd`, `Deer3D.gd`.

### 1. `entities/Villager3D.gd` y `VillagerNeeds3D.gd`

**Estado Actual:** Máquina de estados muy detallada acoplada a un sistema de necesidades Farthest Frontier-style (Hambre, Sed, Energía, Calor, Felicidad multimodal, Enfermedades).

- **Rendimiento Estelar:** Implementa un patrón "Staggered AI". Usa `(Engine.get_physics_frames() % 3) == (get_instance_id() % 3)` para dividir los chequeos pesados (buscar agua, pathfinding) en 3 frames distintos, aligerando drásticamente el uso de CPU.
- **Robustez:** Sobrevive a null references rutinariamente gracias a checks como `not is_instance_valid(wolf)`.
- **Riesgo Potencial:** Durante `_physics_process()`, las transiciones de animación y la Interpolación "Y" del terreno corren en el hilo principal del character body. A escalas grandes (>200 aldeanos), esto podría causar stutter de CPU, aunque el Staggered AI previene colapsos.

### 2. `entities/DeerManager3D.gd` y `Deer3D.gd`

**Estado Actual:** Sistema de animales pacíficos con comportamiento presa (IDLE, GRAZING, WALKING, FLEEING).

- **Rendimiento Estelar:** Implementa **Object Pooling**. En lugar de usar `queue_free()` cuando un ciervo muere, el `DeerManager3D` lo oculta, inhabilita fisicas y lo manda a un `_deer_pool` para reciclaje futuro. Esto elimina los picos de memoria/latencia.
- **Detalle de IA:** El ciervo huye de la amenaza (aldeano/lobo) iterando sobre el `EntityTracker` O(1) pero agrega un "zigzagging" usando rotaciones espaciales cada 1.5s para no hacer líneas rectas obvias. Gran detalle.

### 3. `food/FoodManager3D.gd` y `FoodStorage3D.gd`

**Estado Actual:** Gestor de putrefacción estacional.

- **Sistema de Decay:** El `FoodStorage3D.gd` calcula dinámicamente el ratio de putrefacción basado en el inventario, sumando un `preservation_mult` (sótanos = 0.5x, ahumaderos = 0.3x decaimiento).
- **Veredicto:** Simple pero extremadamente efectivo. La arquitectura de `FoodDatabase3D` agnóstica como RefCounted o carga estática de info es impecable.

---

## Fase 4: Construcción y Enemigos

**Archivos Relevantes:** `PlotPlacement.gd`, `ConstructionManager.gd`, `BuildingManager3D.gd`, `Wolf3D.gd`.

### 1. Sistema de Construcción (Manor Lords style)

**Estado Actual:** Uno de los sistemas más avanzados del proyecto.

- **Flujo:** Usando `PlotPlacement.gd`, el usuario hace 4 clics libres en el terreno para formar un polígono. El código calcula el área (Shoelace XZ), ancho, costo y perímetro.
- **Construcción en Fases:** El `ConstructionManager` maneja 4 estados (`blueprint` -> `delivering` -> `building` -> `complete`). Modifica el Alpha (transparencia) recursivamente y agrega/quita "Andamios" 3D procedimentales dependiendo del progreso (`BuildingVisuals.add_scaffolding()`).
- **Arquitectura:** Perfecto uso de composición. `BuildingManager3D` coordina y delega toda la lógica de fases, inputs visuales de parcelas, y UIs 3D a scripts separados. No hay spaguetti.

### 2. `enemies/Wolf3D.gd` y la Manada

**Estado Actual:** IA de depredadores agresiva.

- **Rendimiento:** Staggered AI en 2 frames compensando los timer limits.
- **Lógica de Manada:** Si un lobo merodeando (`ROAMING`) detecta un objetivo, usa `_combat.howl_pack_attack(prey)` para llamar a un radio de 35 metros a todos los demás lobos e iniciar una cacería concertada (`CHASING`). Además, si la vida del lobo cae por debajo de 30% (`FLEE_THRESHOLD`), huye a su guarida (`RETURNING_TO_DEN`).

---

## 🚀 Conclusión de la Auditoría Integral

Tras revisar la totalidad del código fuente de "Medieval Village 3D" en este repositorio:

1. **El código es impecable para un RTS / Survival City Builder.** El uso del `EntityTracker` (Spatial Hash Grid O(1)) es espectacular y necesario.
2. **Uso de Memoria/Rendimiento:** Object Pooling para ciervos muertos, MultiMesh para 10,000+ recursos, buffers empaquetados para la cuadrícula de agua O(1), optimizaciones de texturas y subprocesos simulados (Staggered FPS arrays) colocan este código un nivel muy superior al hobby promedio en Godot.
3. **Escalabilidad:** Separar lógica de estados base (`VillagerState` / `WolfState` / Helpers de Necesidades 3D) garantiza que se puedan añadir más comportamientos sin reventar los CharacterBody3D principales.
4. **Posibles Bugs Minoritarios (Edge Cases):**
   - El uso de `delta / time_scale` para medir FPS visibles durante estado Pausado en RTSCamera y HUD.
   - Si creas mapas gigantes con 30,000 entidades, valdría la pena repensar la carga de árboles procedurales vía Threads verdaderos en vez de pausar un frame con `await`.

**Veredicto Final:** Código Sólido. Listo para seguir escalando, implementar combate avanzado o publicar la versión prototipo a producción.

- **Lógica y Flujo:** Correcto. El conteo de horas y días (`_time_acc`), así como las señales (`hour_changed`, `season_changed`, etc.) están bien implementadas.
- **Posible Mejora (Edge-Case Bug):** En `update_population`, si la población cae a 0 y hay aldeanos muertos, se dispara `game_over` y en modo `headless` hace `get_tree().quit()`. Si la función se llama antes de que el árbol esté completamente adherido (altamente improbable, pero posible en testing automatizado), podría fallar. Sugerencia visual: asegurar que haya un ligero retraso antes de forzar el exit en headless, para escribir logs.
- **Optimización:** El uso de `has_resources` y diccionarios es eficiente dado el pequeño tamaño (5-6 recursos). Nada crítico que cambiar.

### 2. `core/EntityTracker.gd`

**Estado Actual:** Implementa un sistema de partición espacial (Spatial Hash Grid) O(1) para buscar entidades cercanas (aldeanos, lobos, ciervos), en lugar de N iteraciones de distancias. Excelente decisión arquitectónica.

- **Eficiencia:** Sumamente eficiente computacionalmente para detectar amenazas. Actualización bloqueada cada 0.25s es un buen balance.
- **Posible Bug / Prevención Nula:** Almacenar referencias de nodos directamente en arrays mutables `_grid` tiene el riesgo intrínseco de contener "referencias muertas". El script ya lo mitiga validando siempre `if not is_instance_valid(entity): continue`. Esto evita crasheos.
- **Optimización Refinada:** Sería marginalmente más rápido limpiar los nulos en la pasada directa a `_grid` (lazy deletion) y usar `is_instance_id_valid()` o directamente IDs acoplados en diccionarios para mega-escalabilidad, pero para `20x20` celdas y menos de 10,000 entidades, el Grid Array actual es más que suficiente.

### 3. `core/Main.gd`

**Estado Actual:** Orquesta el instanciamiento de recursos 3D caídos en el piso inicial y acopla la cámara RTS.

- **Lógica:** Hardcodea la traducción de recursos iniciales (`"wood": 30`, `"stone": 10`, etc.). Utilizan tags en los diccionarios y Nodos `Label3D`. El uso de `set_meta("resource_pile")` es crucial, y usar este Main para inicializarlos en la posición central es limpio en lugar de regarlos a mano en el Editor de Godot.
- **Posible Bug (Carga Cíclica):** Depende de `get_tree().process_frame` para estabilizar cosas como `WorldGenerator.get_center()`. Sería más robusto usar señales (ej. `world_generation_finished`) en el `WorldGenerator` a esperar arbitrariamente 1 o 2 frames. Si el generador toma 50ms (3 frames), podrían calcularse los `camp_pos.y` con alturas a 0.

### 4. `core/RTSCamera.gd`

**Estado Actual:** Cámara estilo RTS con rotación y zoom, atada a WASD y scroll.

- **Lógica:** Implementa zoom suave con `lerp` y limitación dinámica del mundo mediante `_world_limit` derivado de `world_size` del WorldGenerator. Extracción matemática correcta.
- **Bug/Anti-patrón (Importante):** En `_process(delta):` se usa:
  `var real_delta: float = delta / maxf(Engine.time_scale, 0.0001)`
  Esto es para permitir movimiento de cámara en Pausa (cuando `time_scale = 0`). Godot maneja esto de manera más limpia asignando el nodo a ejecutarse siempre con `process_mode = Node.PROCESS_MODE_ALWAYS` en el nodo de la cámara. Recuperar `real_delta` de esa manera es frágil.
- **Solución Propuesta para la Cámara:** Mover el nodo `RTSCamera` a Mode="Always", e internamente ya no dividir `delta`.

---

## Fase 2: Auditoría del Mundo y UI (Gestores de Recursos)

### 1. `world/DayNightCycle3D.gd`

**Estado Actual:** Controla la iluminación direccional y SkyMaterial interpolando diccionarios de color con base en la hora (`GameManager3D.hour`).

- **Eficiencia:** Suave y libre de saltos. El cálculo del delta extra (`_gm.hour + _gm._time_acc / ...`) evita que la iluminación se vea "escalonada" cada que la hora salta a enteros.
- **Veredicto:** Excelente código O(1), no requiere ajustes críticos.

### 2. `world/TreeManager.gd` y `RockManager.gd`

**Estado Actual:** Gestionan depósitos naturales (árboles y rocas) agrupando instancias de MultiMesh(3D) originadas en los helpers del `WorldGenerator`.

- **Integridad Concurrente:** Ambos scripts validan `if is_instance_valid()` y usan `clampf` para los cálculos de caída (Timber!) e índices de matrices.
- **Riesgo Potencial (MultiMesh Indexing):** En `TreeManager:_finish_harvest`, el tocón visual se instancia en el árbol principal, pero la colisión (si el árbol la tuviera en GridMap) tendría que sincronizarse. A nivel de `MultiMeshInstance`, escalar a (0,0,0) (Vector3.ZERO) es la manera estándar en Godot para "ocultar" una instancia. Sin embargo, no se reduce el `instance_count`. Para una aldea esto está bien, pero si el mapa es de 100,000 árboles, la GPU sigue iterando a pesar de que el scale sea 0.
- **Propuesta de Optimización a Futuro:** Godot 4.x maneja frustum culling de MultiMesh globalmente. Escalar a 0 está bien por facilidad, pero para mapas XL sería mejor reescribir la matriz contigua y hacer `instance_count -= 1`, aunque rompería los IDs/índices estáticos de cada árbol en las listas (lo que requeriría IDs dinámicos). Por ahora la implementación actual de escala = Vector3.ZERO mantendrá el ID original para regenerar el árbol después, así que es seguro en mapas no extremadamente gigantes.

### 3. `world/BerryPatchManager.gd`

**Estado Actual:** Genera dinámicamente esferas (MeshInstance3D) para las bayas individuales DENTRO de los arbustos que provienen del `WorldGenerator`.

- **Comportamiento Lógico:** Simula regeneración temporal e interrumpe brotes en `WINTER`. Es completamente seguro frente a caídas gracias a `is_instance_valid(bush)` y borrado explícito de objetos visuales acoplados al porcentaje de recolección (`_update_all_berry_visuals()`).
- **Punto Fuerte:** El acoplamiento visual reactivo (si tienes 50% de recurso libre, oculta el 50% de las MeshInstance3D).
- **Veredicto:** Seguro, óptimo e interactivo.

### 4. `world/WorldGenerator3D.gd` (y Helpers)

**Estado Actual:** Generador procedural de 35KB altamente modularizado (usa clases `WorldWater`, `WorldVegetation`, `WorldTerrain`). Implementa múltiples capas de `FastNoiseLite`.

- **Rendimiento Estelar:** Implementa un `_build_water_grid` que empaqueta las colisiones de agua en una `PackedByteArray` para hacer lookups O(1) instantáneos de `is_water_at()`. Esto es crucial para el pathfinding a escala masiva.
- **Fog of War:** El sistema está mayormente delegado a shaders en el minimapa y en el terreno, pero el código reactivo en `_process()` que chequeaba posiciones dinámicas está desactivado (`# DESACTIVADO TEMPORALMENTE`). Probablemente fue una decisión por rendimiento (vaciar buffer a GPU constantemente), pero el enfoque shader en `Minimap.gd` (fbm + thresholding) hace un gran trabajo sin carga en CPU.
- **Riesgo:** Generar un mundo de 10k árboles congela el juego en `_ready()` porque no usa Corutinas (`await get_tree().process_frame` dentro de los loops). Para un proyecto terminado, valdría la pena delegar la generación a un Hilo (`Thread`) o partir la generación en pasos.

### 5. `ui/HUD3D.gd` y `ui/Minimap.gd`

**Estado Actual:** Interfaces atadas a Scene y señales.

- **HUD3D:** Usa raycasting matemático para clics en edificios / entidades y refresca paneles complejos basados en timers (`0.5s`) en vez de `_process`. Esto está perfecto para UIs densas.
- **Minimap:** Evita redibujar cada frame. Usa `_entity_canvas.queue_redraw()` cada 0.5s y la función `_draw` filtra por visibilidad y niebla. Está increíblemente bien optimizado.
- **Bug/Anti-patrón (Importante):** Al igual que en `RTSCamera.gd`, en `HUD3D.gd` (Línea ~382) se usa `delta / maxf(Engine.time_scale, 0.0001)` para calcular los FPS en pantalla durante pausa. De nuevo, si `HUD3D` estuviera en modo "Process: Always", los FPS se mostrarían usando `Performace.get_monitor` o `Engine.get_frames_per_second()`, que es el estándar y mucho menos costoso.

---
