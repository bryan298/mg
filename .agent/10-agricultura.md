# Sistema Agrícola

## Archivos

| Archivo | Propósito | Tamaño |
|---------|-----------|--------|
| `farming/FarmManager.gd` | Coordinador central del sistema agrícola | ~34KB |
| `farming/CropDatabase.gd` | Catálogo data-driven de cultivos (class_name) | ~6KB |
| `farming/FarmVisuals.gd` | Meshes procedurales por fase de cultivo (class_name) | ~12KB |
| `entities/states/FarmerState.gd` | IA del granjero (12 fases internas) | ~18KB |

## Arquitectura

```
FarmManager (Node, hijo de Main)
    ├── farms[]: Array de granjas
    │   └── plots[]: Array de parcelas por granja
    ├── seeds{}: Inventario global de semillas
    └── _reserved_plots{}: Reservas de parcelas por granjero

CropDatabase (RefCounted, class_name)
    └── CROPS: Dictionary estático con datos de cada cultivo

FarmVisuals (RefCounted, class_name)
    └── Meshes compartidas (lazy init) para todas las granjas
```

## Cultivos Disponibles

| Cultivo | Temporadas | Días | Rend. | Agua | Fertilidad | Categoría |
|---------|:----------:|:----:|:-----:|:----:|:----------:|:---------:|
| 🌾 Trigo | Spring, Summer | 8 | 4-8 | 40 | 8 | Grain |
| 🥕 Zanahoria | Spring, Summer, Autumn | 5 | 3-6 | 50 | 5 | Root |
| 🥬 Repollo | Spring, Autumn | 6 | 2-5 | 55 | 6 | Leafy |
| 🎃 Calabaza | Summer, Autumn | 10 | 1-3 | 60 | 10 | Fruit |

### Semillas Iniciales
```
wheat: 8, carrot: 6, cabbage: 4, pumpkin: 2
```

## Estados de Parcela (PlotState)

```
FALLOW    → Sin preparar (regenera fertilidad +2/día)
TILLED    → Arada, lista para sembrar
PLANTED   → Semilla plantada (1er día)
GROWING   → Cultivo creciendo (progreso visual proporcional)
READY     → Listo para cosechar (se pudre en rot_days)
ROTTEN    → Se pudrió (auto-clear después de 2 días extra)
```

## Tick Diario (`_on_day_changed`)

El corazón del sistema. Procesa TODAS las parcelas en batch:

1. **Decaimiento de humedad**: -12/día × multiplicador estacional
   - Spring: ×1.0, Summer: ×1.5, Autumn: ×0.8, Winter: ×0.6
2. **Lluvia**: Si `WeatherSystem.will_rain_today()` → +35 humedad
3. **Crecimiento**: Si temporada válida AND humedad ≥ water_need → growth_day +1
4. **Pudrición**: Si days_ready ≥ rot_days → READY → ROTTEN
5. **Fertilidad**: En FALLOW → regenera +2/día (hasta 100)
6. **Auto-clear**: ROTTEN después de rot_days + 2 → FALLOW

> **Anti-frustración**: Si la temporada no es válida, el crecimiento se PAUSA (no muere).

## Rotación de Cultivos

4 categorías: `grain`, `root`, `leafy`, `fruit`

| Caso | Multiplicador |
|------|:----------:|
| Primera siembra (sin historial) | ×1.0 |
| Categoría diferente a la anterior | ×1.15 (+15%) |
| Misma categoría (monocultivo) | ×0.80 (-20%) |

## Rendimiento de Cosecha

```
final_yield = base × fertility_mult × rotation_mult × moisture_mult
```

| Factor | Rango | Fórmula |
|--------|-------|---------|
| Fertility | 0.5 – 1.5 | `plot.fertility / 100` |
| Rotation | 0.80 – 1.15 | Según categoría anterior |
| Moisture | 0.7 – 1.3 | `plot.moisture / 100 × 0.6 + 0.7` |

### Semillas de vuelta
- 30% de la cosecha se convierte en semillas automáticamente
- Mínimo 1 semilla siempre

## Reservas de Parcelas

Evita que 2 granjeros trabajen la misma parcela:

- `reserve_plot(farm_idx, plot_idx, villager)` — Reserva con timestamp
- `unreserve_plot(farm_idx, plot_idx)` — Liberar
- `unreserve_all_for_villager(villager)` — Liberar todas (al morir/cambiar job)
- **Timeout**: Reservas expiran a los 30 segundos (granjero stuck/muerto)
- **Validación**: Verifica `is_instance_valid(villager)` antes de confirmar reserva

## Queries para IA (FarmerState)

El `FarmerState` usa estas queries con prioridad:

```
1. get_plot_needing_harvest()   → READY (cosechar urgente)
2. get_plot_needing_clear()     → ROTTEN (limpiar podrido)
3. get_plot_needing_water()     → PLANTED/GROWING con humedad < water_need
4. get_plot_needing_till()      → FALLOW (arar)
5. get_plot_needing_plant()     → TILLED con semillas y temporada válida
```

Todas retornan `plot_idx` o `-1`, y verifican reservas.

## Visuales (FarmVisuals)

Meshes procedurales compartidas (lazy init, cache estático):

| Fase | Visual |
|------|--------|
| FALLOW | PlaneMesh marrón claro |
| TILLED | PlaneMesh marrón oscuro + 3 surcos (BoxMesh) |
| PLANTED | Tierra oscura + 6 brotes (SphereMesh verdes pequeñas) |
| GROWING | Tallos (CylinderMesh) con escala proporcional al progreso |
| READY | Tallos + frutos coloreados con emisión ligera (SphereMesh) |
| ROTTEN | Tallos marchitos (inclinados, color marrón) |

### Cerca
- Postes (CylinderMesh) + rieles (BoxMesh) alrededor del perímetro
- Material marrón madera, sin sombras

### Dirty Flag Pattern
- Cada parcela tiene `dirty: bool`
- `_update_dirty_visuals()` corre cada 0.5 segundos
- Solo actualiza parcelas que cambiaron de estado

## Serialización

FarmManager guarda:
```gdscript
{
  "farms": [{
    "position": {x, y, z},
    "size_x": 4, "size_z": 4,
    "selected_crop": "wheat",
    "last_rotation_category": "grain",
    "plots": [{
      "grid_x", "grid_z", "state", "crop_type",
      "growth_day", "moisture", "fertility", "days_ready",
      "planted_season", "planted_day", "last_watered_day",
      "last_crop_category"
    }]
  }],
  "seeds": {"wheat": 8, "carrot": 6, ...}
}
```

## Integración con Otros Sistemas

| Sistema | Integración |
|---------|-------------|
| `WeatherSystem` | `will_rain_today()` → humedad de parcelas |
| `GameManager3D` | `day_changed` → tick diario, `season_changed` → alertas |
| `BuildingManager3D` | `building_placed` → crear granja al completar edificio `farm` |
| `FarmerState` | Usa queries + acciones: till, plant, water, harvest, clear |
| `CropDatabase` | Catálogo estático, no necesita instancia |
| `FoodManager3D` | La cosecha se deposita como comida real |
