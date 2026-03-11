# Sistema de Construcción (Manor Lords Style)

## Archivos

| Archivo | Propósito |
|---------|-----------|
| `buildings/BuildingManager3D.gd` | Coordinador central (~18KB) |
| `buildings/ConstructionManager.gd` | Fases de construcción (~20KB) |
| `buildings/BuildPlacement.gd` | Colocación de edificios (~9KB) |
| `buildings/PlotPlacement.gd` | Colocación de plots residenciales (~15KB) |
| `buildings/BuildingData3D.gd` | Datos estáticos de edificios (~2KB) |
| `buildings/BuildingVisuals.gd` | Visuales y scaffolding (~14KB) |
| `buildings/BuildingProgressUI.gd` | Barras de progreso flotantes (~6KB) |
| `buildings/PlotVisuals.gd` | Cercas procedurales (~9KB) |

## Fases de Construcción

Los edificios NO se crean instantáneamente. Pasan por 4 fases:

```
1. BLUEPRINT   → El jugador coloca un fantasma transparente
2. DELIVERING   → Aldeanos transportan recursos al sitio
3. BUILDING     → Constructores (hasta 3) trabajan físicamente
4. COMPLETE     → Edificio funcional, bonos aplicados
```

### Feedback Visual
- **Opacidad**: Blueprint empieza al 25%, aumenta con las entregas
- **Scaffolding**: Andamios de madera procedurales durante BUILDING
- **Progress UI**: Barras flotantes 3D con requerimientos y porcentaje

## Sistema de Plots (Zonas Residenciales)

Sistema de colocación de 4 puntos para parcelas residenciales:

1. **Puntos 1-2**: Borde frontal (orientación + puerta)
2. **Puntos 3-4**: Borde trasero (completa el cuadrilátero irregular)

### Lógica del Plot
- **Casa**: Siempre cerca del borde frontal (puntos 1-2)
- **Patio**: Área restante para cerca y extensiones futuras
- **Costo escalable**: Basado en perímetro (`FENCE_COST_PER_M = 0.33`)
- **Bonus de vivienda**: Plots más grandes dan +1 a +3 capacidad

### PlotVisuals
Genera cercas de madera procedurales alrededor del perímetro del cuadrilátero, con hueco para la puerta en el borde frontal.

## Validaciones de Colocación

Antes de permitir colocar un edificio:

- **Pendiente**: No se permite si diferencia de altura > 3.0 unidades
- **Agua**: `is_water_at()` verifica que no haya agua debajo
- **Distancia mínima**: 4.0u entre estructuras

## ConstructionManager

Maneja las transiciones técnicas:
- Reservación de recursos (evita sobre-entrega por haulers)
- Tracking de constructores asignados
- Transiciones: `delivering → building → complete`

## BuildingData3D

Datos estáticos de cada tipo de edificio:
- Costo de recursos (madera, piedra)
- Tiempo de construcción
- Capacidad de almacenamiento (comida, agua, leña)
- Bonos que otorga al completarse

## Inventario de Casa

Las casas tienen almacenamiento local:
- **Comida**: Capacidad máxima configurable
- **Agua**: Capacidad máxima configurable
- **Leña**: Capacidad máxima configurable
- Los aldeanos llevan recursos del almacén global a sus casas (FETCHING_HOME state)
- Consumen directamente del inventario de la casa
