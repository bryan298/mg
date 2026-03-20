class_name VillagerNeeds3D
## ═══════════════════════════════════════════════════════════
##  VillagerNeeds3D.gd — Referencia de API del GDExtension
##  La lógica completa vive en VillagerNeedsCpp (C++ GDExtension).
##  Este archivo documenta el enum Trait y la API expuesta
##  para que GDScript tenga autocompletado y acceso al enum.
## ═══════════════════════════════════════════════════════════

## ── Traits de aldeano ──
## Cada aldeano tiene UN trait aleatorio al nacer que modifica su comportamiento.
enum Trait {
	NORMAL,       ## Sin modificadores especiales
	EARLY_BIRD,   ## Se despierta temprano, +eficiencia de mañana
	NIGHT_OWL,    ## Funciona mejor de noche, duerme hasta tarde
	GLUTTON,      ## Come más pero gana más energía por comida
	SOCIABLE,     ## Gana más felicidad al socializar
	HARD_WORKER,  ## Trabaja más rápido pero se cansa más rápido
}

## ═══════════════════════════════════════════════════════════
##  API del GDExtension (documentación de métodos C++)
##  Estos métodos están disponibles en instancias de VillagerNeedsCpp.
## ═══════════════════════════════════════════════════════════
##
##  ── Propiedades (get/set) ──
##  hunger: float      — Nivel de hambre (0-100, 0=famélico)
##  thirst: float      — Nivel de sed (0-100)
##  energy: float      — Nivel de energía (0-100, 0=exhausto)
##  health: float      — Nivel de salud (0-100, 0=muerto)
##  happiness: float   — Nivel de felicidad (0-100)
##  warmth: float      — Nivel de calor (0-100, baja en invierno sin refugio)
##  villager_trait: Trait — Trait del aldeano (enum arriba)
##
##  ── Métodos ──
##  update_needs(delta: float, is_sleeping: bool, is_sheltered: bool) -> void
##    Actualiza todas las necesidades según el delta y el estado actual.
##
##  register_meal(food_id: String) -> void
##    Registra una comida consumida para variedad alimenticia.
##
##  get_speed_multiplier() -> float
##    Retorna multiplicador de velocidad según hambre/energía (0.5-1.0).
##
##  get_work_efficiency() -> float
##    Retorna eficiencia laboral según necesidades (0.3-1.0).
##
##  get_mood() -> String
##    Retorna estado de ánimo: "happy", "content", "unhappy", "miserable".
##
##  get_most_urgent_need() -> String
##    Retorna la necesidad más urgente: "hunger", "thirst", "energy", "health", "warmth".
##
##  is_starving() -> bool — hunger < 15
##  is_dehydrated() -> bool — thirst < 15
##  is_exhausted() -> bool — energy < 10
##  is_freezing() -> bool — warmth < 20
##  is_dying() -> bool — health < 10
