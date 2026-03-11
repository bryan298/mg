# Sistema de Recursos

## Resource Managers

### 🍓 BerryPatchManager (`world/BerryPatchManager.gd`)

Arbustos de bayas — fuente principal de comida temprana.

- **Calidad por estrellas**: ⭐ a ⭐⭐⭐ (afecta capacidad y regrowth)
- **Estacional**: 100% en verano, 0% en invierno
- **Visual**: Esferas moradas pequeñas (radio 0.035) dentro del arbusto
- **MultiMesh**: Arbustos agrupados por tipo en `MultiMeshInstance3D`
- **Regeneración**: Cada 15 segundos según yield estacional
- **Datos**: Array centralizado `berry_patches` con datos de gameplay

### 🌳 TreeManager (`world/TreeManager.gd`)

Gestión de bosques con animaciones de caída.

- **Tipos de madera**: Oak (dura), Pine (rápida), Birch (equilibrada)
- **Proceso de tala**:
  1. Animación: Rotación lerp de 0° a 90° con easing cuadrático
  2. Fase de tocón: Mesh oculto (scale 0), spawn de `tree_stump.glb`
  3. Regrowth: Después de 2-3 min, tocón eliminado, árbol restaurado al 60% de escala

### ⛏️ RockManager (`world/RockManager.gd`)

Rocas agrupadas en depósitos de Stone, Iron o Gold.

- **Finito**: A diferencia de árboles y bayas, los depósitos se agotan permanentemente
- **Yield por ciclo**: Stone=5, Iron=3, Gold=1
- **Calidad**: Determinada por cantidad de instancias en el cluster

## MultiMesh Integration

Todos los managers interactúan con MultiMeshInstance3D:

1. **Escaneo inicial**: Managers recorren los contenedores en `_ready()`
2. **Tracking**: Guardan referencia al `mm_node` y el `mm_instance` index
3. **"Eliminación" visual**: `transform.scale = Vector3(0,0,0)` en el MultiMesh
   - ⚠️ **NUNCA** se elimina el nodo, solo se escala a cero
   - Costo de rendimiento: ~0

## Sistema de Comida

### Archivos

| Archivo | Propósito |
|---------|-----------|
| `food/FoodDatabase3D.gd` | Base de datos de tipos de comida |
| `food/FoodItem3D.gd` | Clase individual de item de comida |
| `food/FoodManager3D.gd` | Gestión global de comida |
| `food/FoodStorage3D.gd` | Almacenamiento (despensa) |

### Tipos de Comida
Definidos en `FoodDatabase3D`:
- **Berries** (Bayas): De los arbustos
- **Raw Meat** (Carne cruda): De ciervos cazados
- **Fish** (Pescado): De pesca (futuro)

### Flujo de Comida
```
Recurso en mundo → Villager recolecta → Cargo (inventario comunal)
    → Deposita en FoodStorage → Villager toma de FoodStorage
    → Bolsillos personales (max 2) → Consume → Hambre sube
```

### Variedad de Dieta
- Cada tipo único consumido da +5 felicidad
- `register_meal()` se llama UNA sola vez durante el consumo
