# 🏝️ Roadmap Completo — Sistema de Islas con Aldeas IA

> **Documento de referencia futura** para cuando el juego esté listo para implementar aldeas IA rivales estilo Manor Lords.

---

## ✅ Fase 0: VillageData Abstraction (HECHO)

Se creó la clase `VillageData` como punto central de datos de una aldea y se inyectó en todos los managers. Ver implementación en `scripts/village/VillageData.gd`.

---

## 📋 Fase 1: Generación de Islas (Pendiente)

### Qué hacer
1. **Crear `scripts/world/IslandGenerator.gd`**:
   - Generar N centros de isla con separación mínima usando Poisson Disk Sampling
   - Crear "Island Mask" por isla usando distancia al centro + noise para bordes orgánicos
   - Cada isla tiene su propio `island_id` y `biome_preference`

2. **Modificar `WorldGenerator3D.gd`**:
   - Expandir mapa de 500×500 a 800×800 o 1000×1000
   - En `get_height(x, z)`: multiplicar altura por `island_mask(x, z)` — donde mask=0 es océano
   - Aumentar chunks de 4×4 a 6×6 u 8×8
   - `_find_valid_camp_position()` → buscar SOLO dentro de la isla del jugador

3. **Modificar `NavMeshGenerator.gd`**:
   - Generar un NavigationRegion3D **por isla** (no global)
   - Las islas no comparten NavMesh (hasta que existan barcos)

4. **Océano entre islas**:
   - Reutilizar el shader de océano existente
   - Asegurar que `is_water_at()` detecte el océano inter-isla

### Estimado: 9 días

---

## 📋 Fase 2: AIDirector — El Cerebro IA (Pendiente)

### Archivos a crear:

```
scripts/ai/
├── AIDirector.gd           # Coordinador (tick cada 5s)
├── AIPersonality.gd        # Resource con traits del lord IA
├── AIVillagerAssigner.gd   # Distribuye jobs según EconomyBrain
└── brains/
    ├── EconomyBrain.gd     # Evalúa recursos y prioridades
    ├── BuilderBrain.gd     # Decide qué construir y dónde
    └── MilitaryBrain.gd    # Estrategia de defensa/ataque
```

### Lógica del AIDirector:
```gdscript
func _make_decisions() -> void:
    # 1. Evaluar economía (cada 5s)
    var priority = economy_brain.evaluate(village_data)
    
    # 2. Redistribuir trabajadores
    villager_assigner.rebalance(village_data, priority)
    
    # 3. Decidir construcción
    var plan = builder_brain.get_next_build(village_data, priority)
    if plan: _execute_build(plan)
    
    # 4. Evaluar amenazas (cada 15s)
    if _military_timer <= 0:
        military_brain.evaluate(village_data)
```

### BuilderBrain — Orden de construcción IA:
1. Stockpile/Camp (si no tiene almacenamiento)
2. House (si población >= capacidad)
3. Granary (si comida se desborda)
4. Woodcutter's Lodge (si madera < 30)
5. Stone Mason (si piedra < 20)
6. Well (si no tiene agua)
7. Palisade (si no tiene defensas)
8. Barracks (cuando economía es fuerte)

### EconomyBrain — Distribución de trabajo IA:
| Estado Económico | Gatherers | Lumberjacks | Builders | Military |
|-----------------|-----------|-------------|----------|----------|
| FOOD_CRITICAL   | 60%       | 20%         | 10%      | 10%      |
| WOOD_LOW        | 25%       | 50%         | 15%      | 10%      |
| BALANCED        | 30%       | 30%         | 20%      | 20%      |
| SURPLUS         | 20%       | 20%         | 20%      | 40%      |

### Estimado: 13 días

---

## 📋 Fase 3: Simulación Abstracta vs. Completa (Pendiente)

### Problema de rendimiento
No podemos tener 3 aldeas con villagers 3D simultáneamente. Solución: **dos modos de simulación**.

### AbstractSimulator
```gdscript
# Cuando la isla NO es visible al jugador
func tick(village_data: VillageData, delta_hours: float) -> void:
    # Producción (basada en población y job distribution)
    var gatherers = village_data.population * village_data.job_ratios.get("gatherer", 0.3)
    village_data.resources["food"] += int(gatherers * 2.0 * delta_hours)
    
    # Consumo
    var food_needed = village_data.population * 0.5 * delta_hours
    village_data.resources["food"] -= int(food_needed)
    
    # Crecimiento
    if village_data.resources["food"] > village_data.population * 10:
        if randf() < 0.1: village_data.population += 1
    
    # Muerte por hambre
    if village_data.resources["food"] <= 0:
        if randf() < 0.05: village_data.population -= 1
```

### Materialize/Dematerialize
```gdscript
func materialize(village_data: VillageData) -> void:
    # Crear villagers 3D desde village_data.population
    # Colocar edificios desde village_data.buildings[]
    # Activar AIDirector con tick completo

func dematerialize(village_data: VillageData) -> void:
    # Serializar estado actual a village_data
    # Destruir todos los nodos 3D
    # Activar AbstractSimulator
```

### Estimado: 9 días

---

## 📋 Fase 4: Personalidades y Diplomacia (Pendiente)

### AIPersonality traits:
- `aggression: float` (0-1) — Qué tan belicoso es
- `economy_focus: float` (0-1) — Priorización económica
- `expansion: float` (0-1) — Tendencia a expandir territorio
- `trade_willingness: float` (0-1) — Disposición a comerciar

### Lord presets:
| Lord | Aggression | Economy | Expansion | Personality |
|------|-----------|---------|-----------|-------------|
| Baron Aldric | 0.7 | 0.4 | 0.8 | Conquistador |
| Lady Isolde | 0.2 | 0.9 | 0.3 | Comerciante |
| Count Reynard | 0.5 | 0.5 | 0.5 | Equilibrado |
| Duchess Brunhild | 0.9 | 0.3 | 0.9 | Guerrera |

### UI de Diplomacia (básica):
- Ver estado de aldeas IA (población, recursos aproximados)
- Enviar/recibir mensajes (amenazas, tratados de paz)
- Comercio básico (intercambiar Wood por Food)

### Estimado: 5 días

---

## 📋 Fase 5: Sistema Militar y Combate (Pendiente)

### 5A. Reclutamiento
- Convertir villagers civiles → milicia (como Manor Lords)
- Costo: 1 arma (espada/arco) + el villager deja su trabajo
- Tipos: Spearmen (barato), Archers (ranged), Knights (caro)

### 5B. Transporte Naval
- Tipo de edificio: **Docks** (astillero)
- Construir barcos (costo: 30 Wood + 10 Stone)
- Los barcos transportan N unidades entre islas
- Animación: barco navegando por el océano

### 5C. Combate
- **Sistema de combate táctico** (no automático)
- Formaciones básicas: línea, cuña, cerco
- Morale system: unidades huyen si pierden demasiados aliados
- Ventaja de defensor (palisadas = +50% defensa)

### 5D. Asedio
- Atacar palisadas: requiere arietes o suficiente milicia
- Capturar edificios: tomar control de camp = victoria
- Si pierdes tu camp: Game Over
- Si destruyes camp enemigo: conquistas la isla

### Estimado: 19 días

---

## 📋 Fase 6: Comercio Inter-Islas (Bonus)

### Rutas comerciales
- Definir rutas de barcos mercantes entre islas
- Intercambio automático de recursos por oro
- Mercado determina precios según oferta/demanda

### Estimado: 7 días

---

## ⚡ Notas Técnicas Importantes

### Performance
| Técnica | Para qué |
|---------|----------|
| **AbstractSimulator** | Islas no visibles = solo math, 0 GPU |
| **AIDirector tick 5s** | IA no decide cada frame |
| **Materialize on visit** | Solo spawn 3D cuando visitás la isla |
| **LOD por isla** | Isla lejana = silueta sin detalles |

### Archivos que NO tocar (ya están listos para multi-village):
- `VillageData.gd` ✅ (Fase 0 completada)
- `ResourceManager.gd` — ya recibe `_gm` por inyección, fácil de adaptar
- `Services.gd` — solo necesita agregar un `active_village` ref

### Archivos que SÍ hay que adaptar en fases futuras:
- `WorldGenerator3D.gd` — island mask + multi-island terrain
- `NavMeshGenerator.gd` — NavMesh por isla
- `VillagerManager3D.gd` — vincular a VillageData específico
- `BuildingManager3D.gd` — idem
- `SaveManager.gd` — serializar múltiples VillageData
- `HUD3D.gd` — mostrar info de aldea activa (no global)

---

## 🎯 Prerequisitos del Juego

Antes de empezar Fase 1+, estos sistemas deberían existir:

- [ ] **Agricultura completa** — Cultivos, cosechas, variedad de comida
- [ ] **Más edificios** — Granero, herrería, mercado, cuartel, pozo
- [ ] **Sistema militar básico** — Milicia, armas, combate cuerpo a cuerpo
- [ ] **Economía más profunda** — Cadenas de producción (madera→tablas, piedra→ladrillos)
- [ ] **Terreno optimizado** — El mapa más grande requiere LOD de terreno funcional

---

> **Última actualización**: Marzo 2026 — Fase 0 completada
