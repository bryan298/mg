# Rendimiento y Optimizaciones

## Filosofía

> El juego DEBE correr a 60-120 FPS en hardware medio. Toda nueva feature debe considerar el impacto en rendimiento.

## Optimizaciones Implementadas

### 1. MultiMesh Batching (GPU) — "La Regla del 75x"

**Problema**: 600 árboles como nodos individuales = 600+ draw calls.
**Solución**: Agrupar en `MultiMeshInstance3D` = **1 draw call** por modelo único.

```gdscript
# Patrón de extracción de mesh desde GLB
func _extract_mesh(scene: PackedScene) -> Mesh:
    var tmp = scene.instantiate()
    var mesh = _find_first_mesh(tmp)
    tmp.free()
    return mesh

# Setup del MultiMesh
var mm = MultiMesh.new()
mm.transform_format = MultiMesh.TRANSFORM_3D
mm.instance_count = transforms.size()
mm.mesh = target_mesh
for i in transforms.size():
    mm.set_instance_transform(i, transforms[i])
```

Aplica a: árboles, rocas, hierba, arbustos de bayas.

### 2. Sombras Recursivas (GPU)

- Sombras **deshabilitadas** en todos los objetos MultiMesh
- Solo campamento, edificios críticos y personajes proyectan sombras
- Función recursiva para asegurar que GLBs anidados no tengan sombras:

```gdscript
func _disable_shadows(node: Node) -> void:
    if node is GeometryInstance3D:
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for child in node.get_children():
        _disable_shadows(child)
```

### 3. Visibility Range (GPU)

| Tipo | Distancia máxima |
|------|-----------------|
| Árboles | 180u |
| Rocas | 126u |
| Detalles de agua | 153u |
| Far clip de cámara | 350u |

- Distance fog (`0.0006`) oculta geometría distante
- Terrain chunking: 16 chunks con frustum culling automático

### 4. EntityTracker — Spatial Hash (CPU)

Reemplaza checks O(N²) con hash grid O(1):

- Grid dividido en celdas de tamaño fijo
- Cada entidad se registra en su celda
- `get_nearby()` solo revisa la celda actual + vecinas
- Usado por: detección de lobos, búsqueda de recursos, socialización

### 5. Staggered AI Updates (CPU)

La lógica pesada NO corre cada frame:

| Entidad | Frecuencia | Multiplicador de delta |
|---------|------------|----------------------|
| Villagers | Cada 3 frames | delta × 3 |
| Wolves/Deer | Cada 2 frames | delta × 2 |

**Distribución**: Cada unidad usa su `name.hash() % N` para offset de fase.
**Resultado**: Solo 1/3 (o 1/2) de entidades procesan lógica pesada por frame.

### 6. Object Pooling (CPU/Memoria)

- Lobos y ciervos NUNCA se destruyen con `queue_free()`
- Se desactivan (hidden, physics off, collision off) y van al pool
- Respawn = pop del pool + reinicializar
- Evita fragmentación de memoria y allocations costosos

### 7. Water Grid Cache O(1) (CPU)

- `PackedByteArray` de 250×250 (resolución 2u/celda)
- Precalculado al final de la generación del mundo
- `is_water_at(x, z)` = lookup directo en array
- Reemplaza iteración geométrica O(N) sobre ríos/lagos

### 8. Shader de Niebla Optimizado (GPU)

- Reducido de 6 a 4 octavas FBM
- Domain warping eliminado de la vista 3D
- ~60% menos computación de noise por pixel

### 9. Label3D Condicionales (GPU)

- Labels flotantes (emojis) envueltos en `OS.is_debug_build()`
- En producción se eliminan ~20-50 draw calls extra

## Configuración de Entorno

| Setting | Valor | Ahorro |
|---------|-------|--------|
| SSAO | Deshabilitado | ~20% GPU |
| SSIL | Deshabilitado | ~10% GPU |
| Glow/Bloom | Reducido/Off | ~5% GPU |
| Shadow Distance | 120u | Prioriza detalle cercano |
| Far Plane | 350u | Fog oculta lo demás |
| MSAA | Nivel 2 | Balance calidad/costo |

## Tier List de Optimizaciones

| Capa | Optimización | Estado |
|------|-------------|--------|
| GPU | 4-Octave FBM Cloud Shader | ✅ |
| GPU | MultiMesh (árboles, rocas, flora) | ✅ |
| GPU | Vertex Shader Wind (procedural) | ✅ |
| GPU | Shadow Distance reducida (120u) | ✅ |
| CPU | EntityTracker (Spatial Hash) | ✅ |
| CPU | Staggered AI (Villagers/Wildlife) | ✅ |
| CPU | Object Pooling (Wolves/Deer) | ✅ |
| CPU | Water Grid Cache O(1) | ✅ |

## ⚠️ Reglas para Nuevas Features

1. **NUNCA** crear nodos individuales para objetos masivos (>20). Usar MultiMesh.
2. **NUNCA** usar `queue_free()` en entidades que se respawnean. Usar pooling.
3. **NUNCA** hacer detección O(N²). Usar EntityTracker.
4. **SIEMPRE** staggar la lógica pesada de IA.
5. **SIEMPRE** deshabilitar sombras en objetos MultiMesh.
6. **SIEMPRE** usar `is_water_at()` en vez de checks geométricos en runtime.
