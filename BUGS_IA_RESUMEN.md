# 📜 Bitácora Completa de Pruebas y Correcciones: IA de Aldeanos
**Proyecto:** Medieval Village 3D
**Fase de Pruebas:** Test 1 al 11+ (Resolución de Huelgas y Loops)

A lo largo de múltiples pasadas (Pruebas 1 a la 11 y posteriores), realizamos un debugging intensivo de la lógica central de la IA (WorkerState, ForagerState, WatchmanState y VillagerDecision). A continuación se documenta el progreso cronológico y la resolución de todos los bugs:

---

## 🏗️ FASE 1: La Huelga Logística y los Límites (Pruebas 1 a 7)

### 1. Sistema de "Huelga Logística" (Capacidad de Choza)
- **Caso:** Los aldeanos talaban y recogían recursos indefinidamente sin un flujo económico real.
- **Acción:** Implementamos límites (`_hut_max = 50`, `transport_threshold = 10`). Si la choza (workplace) se llenaba y no había a dónde llevar la carga, el trabajador entraba en "Huelga Logística", pausando su trabajo para no desperdiciar recursos.

### 2. BUG 14: Loop Infinito de Búsqueda (Fix en Pruebas 8 y 9)
- **Problema:** En lugar de hacer una "huelga pacífica", la IA colapsaba. Si no había recursos, el trabajador alternaba entre `SEARCH` e `IDLE` en 1 solo frame, arruinando el rendimiento.
- **Diagnóstico:** Se estaba seteando `_idle_timer = 3.0` (variable interna de movimiento) en lugar de `state_timer = 30.0` (variable de cooldown de la máquina de estados).
- **Corrección:** Se reparó el `_phase_search()` para que los trabajadores frustrados devolvieran `IdleState(villager)` limpiamente y esperaran 30 segundos reales, pudiendo ir a comer o beber mientras tanto.

### 3. BUG 17 / FEATURE: El Grito por un Almacén
- **Problema:** La choza se llenaba (50/50), pero el "Almacén" no se construía mágicamente. 
- **Corrección:** En lugar de considerarlo un bug, implementamos un sistema de Alertas. La IA ahora grita *"⚠️ Construye un Almacén para guardar la madera"* o *"⚠️ Choza de recolector llena — construye un Granero"*.

### 4. CRASH SILENCIOSO: El Error `.get()`
- **Problema:** Un error fatal paraba el juego: `Invalid call to function 'get' in base 'BuildingInstance'`.
- **Corrección:** Se corrigió la lectura del diccionario anidado para verificar los almacenes usando `storage.data.get("storage")`.

---

## 🫐 FASE 2: La Recolectora Ciega y las Tolerancias (Pruebas 10 y 11)

### 5. BUG 16: Forager no encuentra bayas
- **Problema:** Elke, la recolectora, siempre decía *"Sin bayas ni pilas en radio 20"*.
- **Conclusión:** No era un bug de código. Las bayas estaban físicamente fuera de las 20 unidades del área de trabajo de la choza de recolección. El problema se resolvió al **reubicar** correctamente la choza sobre las bayas.

### 6. BUG 18: El "Walk Timeout" de las Bayas
- **Problema:** Una vez arreglado el radio, Elke detectaba las bayas pero se rendía a mitad de camino (`Walk timeout`).
- **Diagnóstico:** El timeout era muy corto para distancias de bosque. Además, exigíamos una precisión de `0.8` unidades métricas para "llegar" al arbusto. Al tener colisiones anchas, la IA nunca pisaba el punto exacto.
- **Corrección:** Sobrescribimos `_phase_walk` en `ForagerState.gd`. Aumentamos la tolerancia a un radio de `3.0` unidades (puesto que un parche es un área, no un punto) y el timeout se aumentó a `60.0` segundos. ¡Elke por fin cosechó!

---

## ⚔️ FASE 3: El Vigía y los Loops de la Tarde (Pruebas Finales)
### 7. BUG 19: El Dead-Lock del Vigía (Rupert Atrapado)
**Problema:** El Vigía entró en un bucle infinito que tumbó los FPS. El log mostraba a Rupert llamando incesantemente la función `decide_action()`.
**Diagnóstico:** Rupert tenía sed (`T=24`).
- **Prioridad 1.5 (Vigía):** Requería Sed $\ge 25$ para subir a la torre. Si no la tenía, la función hacía `return` tempranamente.
- **Prioridad 3 (Beber):** Se activaba solo si la Sed $< 20$.
Rupert estaba en la **zona muerta (Dead-Zone) de 20 a 24**. No podía subir a la torre por falta de agua, pero su cuerpo no sentía la suficiente urgencia por beber. Al haber un `return` temprano en la P1.5, bloqueaba cualquier otra acción.
**Corrección:**
1. Se alinearon los umbrales: Ahora la torre requiere un mínimo de 20 en vez de 25.
2. Se eliminó el `return` en la rama `else` de P1.5. Si un vigía tiene necesidades bajas, **debe caer orgánicamente** a las prioridades de alimentación (P2/P3).
3. **Safety net:** Se inyectó una regla en `IdleState` que obliga a esperar `1.0s` preventivos si la IA sufre un fallo silencioso devolviendo el mismo Estado.

### 8. BUG 21: El Loop del Fin de Jornada (Ping-Pong 1 Frame)
**Problema:** Tan pronto el reloj marcaba las 18:00 o empezaba a llover, el Vigía y a veces los Trabajadores subían y bajaban de la torre frenéticamente en un bucle rapidísimo. 
**Diagnóstico:** Choque entre directivas de Alto-Nivel y Bajo-Nivel:
- **Bajo Nivel (Villager3D, \_check\_schedule):** A las 18:00 decretaba: "Has salido de trabajar, ve a casa".
- **Alto Nivel (VillagerDecision, \_decide\_action):** Cuándo llegaba a su fase de tiempo libre (IDLE), priorizaba el trabajo y lo mandaba de vuelta!
**Corrección:**
Agregamos el sistema integral de "Turnos de Descanso" a las Prioridades Laborales.
```gdscript
var _off_duty: bool = (not _night_guard) and v.has_method("is_work_done_time") and v.is_work_done_time()
```
Ahora `VillagerDecision` evalúa si el aldeano está fuera de turno (`off_duty`). Si es así, **se omite** la Prioridad Laboral para su profesión, permitiendo que la IA evalúe las Prioridades 4.5 y 5: Buscar leña, Abastecer comída, Construir, etc., ¡dándoles vida por la tarde antes de ir a dormir!
