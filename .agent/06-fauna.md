# Fauna — Lobos y Ciervos

## Archivos

| Archivo | Propósito |
|---------|-----------|
| `enemies/Wolf3D.gd` | IA de lobo (CharacterBody3D, ~26KB) |
| `enemies/WolfManager3D.gd` | Gestión y pooling de lobos (~11KB) |
| `enemies/helpers/WolfCombat.gd` | Lógica de combate (~11KB) |
| `entities/Deer3D.gd` | IA de ciervo (CharacterBody3D, ~14KB) |
| `entities/DeerManager3D.gd` | Gestión y pooling de ciervos (~4KB) |

## 🐺 Lobos (Depredadores)

### Tipos
| Tipo | HP | Velocidad | Persecución |
|------|-----|-----------|-------------|
| Pup (Cachorro) | 30 | Más lenta | Corta |
| Normal | 60 | Estándar | Media |
| Alpha | 100 | Más rápida | Larga |

### Máquina de Estados (8 estados)
1. **IDLE**: Descansando en la guarida
2. **PATROL**: Patrullaje territorial
3. **STALKING**: Acercamiento sigiloso (35% velocidad)
4. **CHASING**: Persecución con lógica de fatiga
5. **ATTACKING**: Combate cuerpo a cuerpo
6. **EATING**: Consumiendo presa después de cazar
7. **FLEEING**: Huye cuando HP < 30%
8. **HOWLING**: El Alpha convoca a la manada (35u radio)

### Comportamiento de Manada
- El Alpha detecta presa → emite `howl_pack_attack()`
- Todos los lobos en 35u se unen a la persecución
- Fatiga decae la velocidad durante la persecución

### Combate (WolfCombat.gd)
- Ataque basado en proximidad
- Daño variable por tipo (Alpha > Normal > Pup)
- Huida táctica cuando HP es bajo

## 🦌 Ciervos (Presas)

### Tipos
| Tipo | HP | Carne al morir |
|------|-----|----------------|
| Buck (Macho) | 55 | 3 Raw Meat |
| Doe (Hembra) | 40 | 2 Raw Meat |
| Fawn (Cría) | 25 | 1 Raw Meat |

### Comportamiento
- **Zigzag Flight**: Huyen en zigzag usando `_zigzag_timer` para movimiento orgánico
- **Water Avoidance**: Verifican agua O(1) al huir para no quedar atrapados
- **Prioridad de detección**: Lobos > Aldeanos
- **Pastoreo**: Se mueven en grupo cerca de praderas

## 🔄 Object Pooling (Ambas Especies)

**Los animales NUNCA se destruyen.** Se reciclan:

### Desactivación (Muerte)
```gdscript
entity.visible = false
entity.set_physics_process(false)
entity.set_process(false)
entity.collision_layer = 0
entity.collision_mask = 0
pool.append(entity)
```

### Reactivación (Respawn)
```gdscript
var entity = pool.pop_back()
entity.health = base_health[type]
entity.global_position = new_spawn_position
entity.scale = Vector3.ONE  # Reset (la muerte hace tween a 0)
entity.visible = true
entity.set_physics_process(true)
entity.set_process(true)
entity.collision_layer = original_layer
entity.collision_mask = original_mask
# Reset timers: _chase_timer, _detect_timer, _cached_prey
```

## ⚡ Optimizaciones

- **Staggered AI**: Lógica pesada cada **2 frames** (`Engine.get_physics_frames() % 2`)
- **Spatial Hash**: Usan `EntityTracker` para detección O(1)
- **Height Matching**: LERP en Y basado en `WorldGenerator.get_height(x, z)`
- **Visibility Range**: Culling manual basado en distancia de cámara
