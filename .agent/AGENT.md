# Medieval Village 3D — Instrucciones para IA

## 📋 Descripción del Proyecto

**Medieval Village 3D** es un juego de simulación y supervivencia medieval construido en **Godot 4.6** con GDScript. Inspirado en _Manor Lords_ y _Farthest Frontier_, el jugador gestiona una aldea procedural en 3D: construye edificios, gestiona recursos, y mantiene vivos a los aldeanos (villagers) mientras explora un mundo generado proceduralmente.

## 🌐 Idioma

> **SIEMPRE responde en español.** Es el idioma nativo del desarrollador.

## 📁 Estructura del Proyecto

```
medieval_village3d/
├── project.godot            # Config de Godot 4.6
├── scenes/                  # Escenas principales (.tscn)
│   ├── Main.tscn            # Escena de juego principal
│   ├── MainMenu.tscn        # Menú principal
│   └── HUD.tscn             # Interfaz de usuario en juego
├── scripts/                 # Todo el código GDScript
│   ├── autoload/            # Singletons globales
│   ├── core/                # Sistemas centrales (cámara, Main)
│   ├── entities/            # Aldeanos, ciervos (IA + estados)
│   │   ├── helpers/         # Componentes helper del villager
│   │   └── states/          # Máquina de estados del villager (20 estados)
│   ├── buildings/           # Sistema de construcción (plots, blueprints, roads)
│   ├── enemies/             # Lobos (IA depredadora)
│   │   └── helpers/         # Componentes del lobo
│   ├── farming/             # Sistema agrícola (cultivos, parcelas, visuales)
│   ├── food/                # Sistema de comida y almacenamiento
│   ├── world/               # Generación procedural del mundo + clima
│   │   └── helpers/         # Helpers de terreno, agua, niebla, vegetación
│   └── ui/                  # HUD, minimapa, paneles
│       └── helpers/         # Helpers de UI
├── assets/                  # Modelos 3D (.glb), texturas, materiales
└── .agent/                  # Documentación para IA (estás aquí)
```

## 🔗 Archivos de Referencia

Lee estos archivos en orden de prioridad según lo que necesites:

| Archivo | Contenido |
|---------|-----------|
| `01-arquitectura.md` | Autoloads, flujo de datos, escena principal |
| `02-villagers.md` | IA de aldeanos, máquina de estados, necesidades |
| `03-mundo-procedural.md` | Terreno, agua, biomas, niebla de guerra, clima |
| `04-construccion.md` | Sistema de construcción estilo Manor Lords + caminos |
| `05-recursos.md` | Árboles, rocas, berries, sistema de comida |
| `06-fauna.md` | Lobos (depredadores) y ciervos (presas) |
| `07-rendimiento.md` | MultiMesh, staggered AI, spatial hash, pooling |
| `08-convenciones.md` | Reglas de código, nombres, patrones obligatorios |
| `09-edificios.md` | Catálogo de edificios: qué hace cada uno, costos, workers |
| `10-agricultura.md` | Sistema agrícola completo: cultivos, parcelas, granjero |

## ⚠️ Reglas Críticas

1. **Lenguaje**: GDScript (Godot 4.6). NUNCA C# ni GDNative.
2. **Rendimiento es sagrado**: Siempre usar MultiMesh, staggered AI, y spatial hash.
3. **No romper lo existente**: Antes de modificar un script, léelo COMPLETO primero.
4. **Terreno procedural**: El mundo es 500x500 unidades, dividido en 16 chunks de 4x4.
5. **CharacterBody3D**: Los villagers y fauna usan `move_and_slide()` con LERP suave en Y.
6. **Soft delete visual**: Para "eliminar" objetos MultiMesh, se escala a `(0,0,0)`, no se elimina.
7. **Transacciones de AI**: La lógica pesada se ejecuta staggered (cada 2-3 frames).
