# Catálogo de Edificios

## Resumen

Todos los edificios están definidos en `BuildingData3D.gd` como un diccionario `CATALOG`. El jugador puede construir todos excepto el campamento (que se genera automáticamente).

---

## ⛺ Campamento (`camp`)

> El punto de partida. Se genera automáticamente al iniciar la partida.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | Gratis (generado automáticamente) |
| **Vivienda** | 5 aldeanos |
| **Almacenamiento** | 🪵 30 madera, 🪨 10 piedra |
| **Trabajadores** | No requiere |
| **Construible** | ❌ No (solo se genera al inicio) |

### Qué hace
- Es el punto central de la aldea al iniciar
- Funciona como almacén inicial de recursos
- Los aldeanos lo usan como hogar por defecto antes de construir casas
- Tiene despensa inicial: 💧 10 agua, 🍖 2 comida
- No tiene modelo visual 3D propio (la fogata y tiendas son decorativas)

### En el código
- Se registra en `BuildingManager3D.initialize()` → `_register_camp()`
- Posición: centro del mundo + offset `(+4, -3)`

---

## 🏠 Casa (`house`)

> Vivienda para familias. Se coloca con el sistema de parcelas (4 puntos).

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 10 madera, 🪨 5 piedra (+ costo de cerca por perímetro) |
| **Vivienda** | 4 aldeanos base (+ bonus por tamaño de parcela, hasta +3) |
| **Almacenamiento local** | 🍖 20 comida, 💧 20 agua, 🪵 10 leña |
| **Trabajadores** | No requiere |
| **Construible** | ✅ Sí (via sistema de parcelas) |

### Qué hace
- Provee vivienda para que los aldeanos duerman de noche
- Tiene **inventario local** (pantry) que los aldeanos abastecen:
  - **Comida**: Aldeanos traen del granero/almacén cuando < 50% capacidad
  - **Agua**: Aldeanos traen del pozo cuando < 50% capacidad
  - **Leña**: Aldeanos traen del almacén cuando < 50% capacidad (consumida en invierno)
- Los aldeanos consumen recursos directamente de su casa
- Bonus de felicidad por calidad de vivienda (`house` = calidad 2, `stone_house` = calidad 3)

### Sistema de Parcelas (Manor Lords style)
1. El jugador marca 4 puntos en el suelo
2. Puntos 1-2 = borde frontal (puerta)
3. Puntos 3-4 = borde trasero
4. La casa se coloca cerca del borde frontal
5. Se genera cerca de madera procedural alrededor del perímetro
6. Costo de cerca: `FENCE_COST_PER_M = 0.33` madera por metro de perímetro
7. Bonus de vivienda por área: parcelas más grandes = +1 a +3 habitantes extra

### En el código
- Colocación: `BuildingManager3D.place_house_plot(plot_data)`
- Parcela visual: `PlotVisuals.create_plot()`
- Cerca: `PlotVisuals.gd` genera mesh procedural

---

## 🪓 Choza de Leñador (`lumberjack`)

> Edificio productivo que asigna aldeanos como leñadores.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 8 madera |
| **Vivienda** | No provee |
| **Almacenamiento** | 🪵 20 madera (almacén local) |
| **Trabajadores** | 1 por defecto, máx 2 |
| **Máx construibles** | 2 |
| **Radio de trabajo** | 16.0 unidades |
| **Construible** | ✅ Sí |

### Qué hace
- Al completarse, **asigna automáticamente** un aldeano idle como `lumberjack`
- El aldeano asignado recibe un hacha visual (`VillagerVisual.attach_axe()`)
- El leñador busca árboles dentro del radio de trabajo (16u)
- Ciclo de trabajo: `SEARCH → WALK → CHOP → RETURN`
- El jugador puede ajustar el número de trabajadores (0 = pausar producción)
- Los recursos talados se depositan en el almacén más cercano

### En el código
- Auto-asignación: `ConstructionManager.auto_assign_worker(building)`
- Job type: `"lumberjack"` (se asigna como `villager.job`)
- Estado de IA: `LumberjackState.gd` (15KB, el estado más complejo)
- Desasignación: `BuildingManager3D._unassign_single_worker()`

---

## 🪣 Pozo (`well`)

> Fuente de agua limpia para la aldea.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 5 madera, 🪨 10 piedra |
| **Vivienda** | No provee |
| **Agua** | +100 (recurso global) |
| **Trabajadores** | No requiere |
| **Construible** | ✅ Sí |

### Qué hace
- Provee una fuente de agua cercana para los aldeanos
- Sin pozo, los aldeanos deben ir al río/lago más cercano a beber (mucho más lejos)
- Con pozo, `_find_water_pos()` retorna la posición del pozo en vez del agua natural
- Los aldeanos lo priorizan sobre agua natural por cercanía
- Contribuye al recurso global de agua

### En el código
- Query: `BuildingManager3D.has_well()` / `get_well_pos()`
- Usado en: `Villager3D._find_water_pos()` y `VillagerDecision.gd`

---

## 🏪 Almacén (`storehouse`)

> Almacén central para madera y piedra.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 18 madera, 🪨 8 piedra |
| **Vivienda** | No provee |
| **Almacenamiento** | 🪵 50 madera, 🪨 50 piedra |
| **Almacenamiento global** | +100 capacidad total |
| **Trabajadores** | 1 por defecto, máx 2 |
| **Máx construibles** | 2 |
| **Construible** | ✅ Sí |

### Qué hace
- Almacena madera y piedra excedente
- Los leñadores depositan madera aquí al retornar (`find_nearest_storehouse()`)
- Aumenta la capacidad total de almacenamiento de la aldea (+100)
- Los aldeanos buscan leña aquí para abastecer sus casas

### En el código
- Query: `ConstructionManager.find_nearest_storehouse(pos)` — busca el más cercano con espacio
- Verifica que no esté lleno (`stored_wood < max_wood`) antes de asignar

---

## 🌾 Granero (`granary`)

> Almacén especializado en comida.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 15 madera, 🪨 5 piedra |
| **Vivienda** | No provee |
| **Almacenamiento de comida** | +40 capacidad |
| **Trabajadores** | No requiere |
| **Construible** | ✅ Sí |

### Qué hace
- Almacena comida de forma especializada
- Los aldeanos buscan comida aquí para abastecer sus casas (`get_nearest_building("granary")`)
- Aumenta la capacidad de almacenamiento de comida de la aldea

### En el código
- Usado en `VillagerDecision.gd` prioridad 4 (abastecer casa → buscar granero para comida)

---

## 📊 Tabla Comparativa de Edificios

| Edificio | Costo 🪵 | Costo 🪨 | Vivienda | Almacenamiento | Workers | Límite |
|----------|:--------:|:--------:|:--------:|:--------------:|:-------:|:------:|
| ⛺ Campamento | - | - | 5 | 🪵30 🪨10 | 0 | 1 |
| 🛖 Choza | 5 | 0 | 2 | 🍖8 💧8 🪵5 | 0 | ∞ |
| 🏠 Casa | 10 | 5 | 4+ | 🍖20 💧20 🪵10 | 0 | ∞ |
| 🏡 Casa de Piedra | 15 | 20 | 6 | 🍖35 💧35 🪵20 | 0 | ∞ |
| 🪓 Leñador | 8 | 0 | 0 | 🪵20 | 1-2 | 2 |
| ⛏️ Minero | 10 | 5 | 0 | 🪨30 | 1-2 | 2 |
| 🫐 Recolector | 6 | 2 | 0 | 🍖30 | 1-2 | 2 |
| 🌾 Granja | 12 | 4 | 0 | 🍖40 | 1-3 | 3 |
| 🪣 Pozo | 5 | 10 | 0 | 💧100 | 0 | ∞ |
| 🏪 Almacén | 18 | 8 | 0 | 🪵1500 🪨1500 | 1-2 | 2 |
| 🌾 Granero | 15 | 5 | 0 | 🍖40 | 0 | ∞ |
| 🛤️ Camino | 0 | 0 | 0 | — | 0 | ∞ |

---

## 🛖 Choza (`hut`)

> Vivienda básica y barata para el inicio.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 5 madera |
| **Vivienda** | 2 aldeanos |
| **Almacenamiento local** | 🍖 8 comida, 💧 8 agua, 🪵 5 leña |
| **Construible** | ✅ Sí |

---

## 🏡 Casa de Piedra (`stone_house`)

> Vivienda premium con mayor capacidad y calidad.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 15 madera, 🪨 20 piedra |
| **Vivienda** | 6 aldeanos |
| **Almacenamiento local** | 🍖 35 comida, 💧 35 agua, 🪵 20 leña |
| **Calidad de vivienda** | 3 (bonus de felicidad superior a Casa) |
| **Construible** | ✅ Sí |

---

## ⛏️ Mina (`miner_hut`)

> Edificio productivo que asigna aldeanos como mineros.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 10 madera, 🪨 5 piedra |
| **Almacenamiento** | 🪨 30 piedra (almacén local) |
| **Trabajadores** | 1 por defecto, máx 2 |
| **Máx construibles** | 2 |
| **Radio de trabajo** | 18.0 unidades |
| **Job type** | `"miner"` → `MinerState` |
| **Construible** | ✅ Sí |

### Qué hace
- Asigna aldeano como minero que busca depósitos de roca dentro del radio
- Ciclo: `SEARCH → WALK → MINE(5s) → CARRY_TO_HUT → CARRY_TO_STOREHOUSE`
- Transporta piedra excedente al almacén cuando la choza tiene ≥15

---

## 🫐 Recolector (`forager`)

> Choza de recolección que asigna aldeanos para recoger bayas.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 6 madera, 🪨 2 piedra |
| **Almacenamiento** | 🍖 30 comida (almacén local) |
| **Trabajadores** | 1 por defecto, máx 2 |
| **Máx construibles** | 2 |
| **Radio de trabajo** | 20.0 unidades |
| **Job type** | `"forager"` → `ForagerState` |
| **Construible** | ✅ Sí |

### Qué hace
- Busca parches de bayas y pilas de comida en el suelo
- Ciclo: `SEARCH → WALK → GATHER(4s) → CARRY_TO_HUT → CARRY_TO_GRANARY`
- Transporta comida excedente al granero cuando la choza tiene ≥10

---

## 🌾 Granja (`farm`)

> Edificio agrícola que crea un campo de cultivos.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | 🪵 12 madera, 🪨 4 piedra |
| **Almacenamiento** | 🍖 40 comida (almacén local) |
| **Trabajadores** | 1 por defecto, máx 3 |
| **Máx construibles** | 3 |
| **Radio de trabajo** | 10.0 unidades |
| **Job type** | `"farmer"` → `FarmerState` |
| **Campo** | 4×4 parcelas (16 plots) |
| **Construible** | ✅ Sí |

### Qué hace
- Al completarse, crea un campo de 4×4 parcelas detrás del edificio
- El jugador elige qué cultivo sembrar (trigo, zanahoria, repollo, calabaza)
- El granjero ejecuta ciclo: arar → sembrar → regar → cosechar
- Integrado con `FarmManager` y `CropDatabase` (ver `10-agricultura.md`)

---

## 🛤️ Camino (`road`)

> Caminos decorativos instantáneos y gratuitos.

| Propiedad | Valor |
|-----------|-------|
| **Costo** | Gratis |
| **Construible** | ✅ Sí (via RoadPlacement) |

### Qué hace
- Traza curvas suaves con Catmull-Rom spline
- Tiene decoraciones procedurales (piedras, césped)
- Se registra en `BuildingManager3D.placed_buildings` como tipo `"road"`

---

## 🔧 Proceso de Construcción (todas las construcciones)

```
1. BLUEPRINT   → Jugador coloca (transparencia 25%)
2. DELIVERING   → Aldeanos transportan recursos (opacidad sube gradualmente)
3. BUILDING     → Constructores trabajan (andamios + barra de progreso)
4. COMPLETE     → Edificio funcional (opacidad 100%, andamios removidos)
```

### Reglas de Construcción
- **Máx constructores por sitio**: 3 (ajustable por el jugador, 0 = pausar)
- **Recursos reservados**: Sistema de reserva evita que múltiples haulers traigan lo mismo
- **Cancelación**: Devuelve recursos ya entregados al pool global
- **Auto-asignación**: Al completar un edificio con `job_type`, asigna aldeano idle automáticamente

### Inventario Local (Pantry)
Cada edificio tiene un inventario local inicializado en:
```gdscript
{"water": 0, "wood": 0, "food": 0, "reserved_food": 0}
```
- `add_pantry_resource()` — agregar (respeta capacidad máxima)
- `take_pantry_resource()` — sacar recursos

---

## 🚧 Edificios Planeados / Futuros

Estos edificios NO están implementados aún pero son el roadmap natural:

| Edificio | Propósito esperado |
|----------|-------------------|
| 🎣 Muelle de Pesca (`fishing_dock`) | Producción de pescado |
| ⛪ Iglesia (`church`) | Felicidad de la aldea |
| 🍞 Panadería (`bakery`) | Procesamiento de comida |
| 🏥 Sanador (`healer`) | Curación de enfermedades |
