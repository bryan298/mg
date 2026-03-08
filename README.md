# 🏰 Medieval Village 3D

Un juego de simulación y supervivencia medieval en 3D inspirado en **Farthest Frontier** y **Manor Lords**, desarrollado en **Godot 4.6**.

![Godot](https://img.shields.io/badge/Godot-4.6-blue) ![Status](https://img.shields.io/badge/Status-En%20Desarrollo-yellow)

---

## 🎮 Concepto

Comenzás con un pequeño campamento en un mundo generado proceduralmente. Debés recolectar recursos, construir tu aldea y sobrevivir a las estaciones mientras explorás un mapa cubierto por niebla de guerra.

---

## ✅ Features Implementadas

### 🌍 Generación Procedural del Mundo

- **5 biomas** distintos: Pradera, Bosque, Bosque de Pinos, Tierras Altas, Humedal
- **Terreno realista** con múltiples capas de noise (altura, crestas, micro-detalle)
- **Río serpenteante** con riberas de arena y canoa decorativa
- **Lagos orgánicos** con lirios acuáticos
- **Mapa único** cada partida (seed basado en tiempo real)

### 🏕️ Campamento Inicial

- **Fogata** con luz cálida omnidireccional
- **Casita roja** (tienda) mirando hacia la fogata
- **Troncos** como asientos alrededor del fuego
- Todo posicionado correctamente sobre el terreno

### 🫐 Sistema de Bayas (Recurso de Comida)

- **3-5 parches** por mapa, cada uno con 3-4 arbustos agrupados
- **Sistema de calidad** estilo Farthest Frontier:
  - ⭐ Pobre (45%) — 40 bayas máx, 8/ciclo
  - ⭐⭐ Bueno (40%) — 75 bayas máx, 14/ciclo
  - ⭐⭐⭐ Excelente (15%) — 120 bayas máx, 22/ciclo
- **Producción estacional**:
  - 🌱 Primavera: 25% producción
  - ☀️ Verano: 100% producción
  - 🍂 Otoño: 60% producción
  - ❄️ Invierno: 0% (pierde 50% de bayas)
- **Bayas visuales** — bolitas moradas que aparecen/desaparecen según disponibilidad
- **Regeneración automática** cada 15 segundos
- API lista para aldeanos: `harvest_berries()`, `get_nearest_patch()`, `get_patch_info()`

### 🌫️ Fog of War

- **Niebla opaca** cubre el mapa completo al inicio
- **Animación de nubes** procedural via shader (FBM noise)
- Solo el **campamento** está revelado inicialmente
- API `reveal_at(x, z)` lista para que aldeanos revelen el mapa
- Desactivable con un comentario para debug

### 🗺️ Minimapa

- **180×180 px** en la esquina superior derecha
- Muestra **terreno con colores de bioma** reales
- **Agua** en azul (ríos y lagos)
- **Campamento** marcado en amarillo
- **Parches de bayas** marcados en rosa
- **Fog of war** como overlay negro
- **Indicador blanco** que sigue la posición de la cámara

### 📷 Cámara RTS

- Vista **top-down** a ~50° de inclinación
- Movimiento con **WASD**
- **Zoom** con scroll del mouse
- Centrada en el campamento al iniciar

---

## 🚀 Optimizaciones de Rendimiento

| Optimización                      | Impacto                         |
| --------------------------------- | ------------------------------- |
| **MultiMesh** para árboles (~600) | De 600 draw calls a ~15-20      |
| **MultiMesh** para rocas (~120)   | De 120 draw calls a ~10-15      |
| **Sombras OFF** en árboles/rocas  | ~30% menos GPU                  |
| **SSAO/Glow/SSIL** desactivados   | ~20% menos GPU                  |
| **Visibility Range** (LOD)        | Objetos desaparecen a distancia |
| **Sombras** reducidas a 120u      | ~40% menos shadow maps          |
| **Terreno** 100×100 (40K tris)    | Optimizado vs 140×140 (78K)     |
| **Niebla** oculta objetos lejanos | Reduce rendering natural        |
| **Cámara far** 300u               | No renderiza lo invisible       |

**Resultado estimado: 3-5x más rápido** que sin optimizaciones.

---

## 📁 Estructura del Proyecto

```
medieval_village3d/
├── assets/
│   └── kenney/              # Modelos 3D low-poly (GLB)
│       ├── tree_*.glb       # Árboles (18 variantes)
│       ├── tree_pine*.glb   # Pinos (19 variantes)
│       ├── rock_*.glb       # Rocas (15 variantes)
│       ├── plant_bush*.glb  # Arbustos (6 variantes)
│       ├── campfire_stones.glb
│       ├── tent_detailedOpen.glb
│       └── canoe.glb
├── scenes/
│   └── Main.tscn            # Escena principal
└── scripts/
    ├── core/
    │   ├── Main.gd          # Script principal
    │   └── RTSCamera.gd     # Cámara RTS
    ├── world/
    │   ├── WorldGenerator3D.gd   # Generación del mundo
    │   └── BerryPatchManager.gd  # Sistema de bayas
    └── ui/
        └── Minimap.gd       # Minimapa UI
```

---

## 🛠️ Tecnologías

- **Motor**: Godot 4.6
- **Lenguaje**: GDScript
- **Assets**: Kenney Nature Kit (low-poly GLB)
- **Noise**: FastNoiseLite (Simplex, Simplex Smooth)
- **Rendering**: Forward+, Vertex Colors, MultiMesh
- **Shaders**: Custom GLSL (fog of war con FBM clouds)

---

## 🔮 Roadmap

### Próximo

- [ ] Sistema de aldeanos (villagers)
- [ ] Construcción de edificios
- [ ] Recolección de recursos (bayas, madera, piedra)
- [ ] UI de recursos y población

### Futuro

- [ ] Sistema de combate (lobos, bandidos)
- [ ] Agricultura y granjas
- [ ] Comercio y economía
- [ ] Enfermedades y salud
- [ ] Ciclo día/noche

---

## 🎯 Cómo Ejecutar

1. Abrir el proyecto en **Godot 4.6+**
2. Abrir la escena `scenes/Main.tscn`
3. Presionar **F5** o el botón de Play
4. Usar **WASD** para mover la cámara, **scroll** para zoom

---

## 📝 Notas de Desarrollo

- Cada vez que se inicia el juego se genera un **mapa completamente nuevo**
- El seed se imprime en la consola: `[World] 🎲 Seed: XXXXX`
- Para desactivar el fog of war, descomentar `#_setup_fog_of_war()` en `WorldGenerator3D.gd`
- Los arbustos de bayas están marcados en el minimapa con puntos rosa
