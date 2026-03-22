class_name FarmPlot
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  FarmPlot.gd — Parcela de granja tipada
##  Reemplaza Dictionary sin tipo para type safety
## ═══════════════════════════════════════════════════════════

## Posición en el grid
var grid_x: int = 0
var grid_z: int = 0
## Posición en el mundo
var world_pos: Vector3 = Vector3.ZERO
## Posición local relativa al centro de la granja
var local_pos: Vector3 = Vector3.ZERO
## Estado de la parcela (enum PlotState del FarmManager)
var state: int = 0  # PlotState.FALLOW
## Tipo de cultivo sembrado
var crop_type: String = ""
## Día de crecimiento actual
var growth_day: int = 0
## Humedad (0-100)
var moisture: int = 50
## Fertilidad (0-100)
var fertility: int = 100
## Días desde que está lista para cosechar
var days_ready: int = 0
## Estación en que fue plantado (-1 = no aplica)
var planted_season: int = -1
## Día en que fue plantado (-1 = no aplica)
var planted_day: int = -1
## Último día que fue regado (-1 = nunca)
var last_watered_day: int = -1
## Última categoría de cultivo (para rotación)
var last_crop_category: String = ""
## Veces consecutivas que se repitió la misma categoría
var monoculture_count: int = 0
## Días de sequía acumulados (creció sin agua suficiente)
var drought_days: int = 0
## Si necesita actualizar visual
var dirty: bool = true


## Compatibilidad con .has("key")
func has(key: String) -> bool:
	match key:
		"grid_x", "grid_z", "world_pos", "local_pos", "state", "crop_type", \
		"growth_day", "moisture", "fertility", "days_ready", "planted_season", \
		"planted_day", "last_watered_day", "last_crop_category", "monoculture_count", \
		"drought_days", "dirty":
			return true
		_:
			return false


## Object.get("key") ya funciona nativamente para todas las propiedades


## Compatibilidad con is_empty() — FarmPlot siempre es válido
func is_empty() -> bool:
	return false
