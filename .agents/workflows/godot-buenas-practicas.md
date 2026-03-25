---
description: Mejores prácticas y convenciones de código para Godot 4 (GDScript)
---
# Convenciones de GDScript y Mejores Prácticas 

Este workflow detalla las convenciones oficiales de Godot 4 y las mejores prácticas de la industria para mantener un código limpio, estructurado y libre de warnings.

## 1. Convenciones de Nombres (Naming)
Al nombrar elementos, obedece estrictamente las siguientes reglas:
* **Archivos y Carpetas:** `snake_case` (ej. `tree_manager.gd`, `player_controller.gd`).
* **Nombres de Clase (class_name) y Nodos:** `PascalCase` (ej. `class_name VillagerState`, nodo `GameManager`).
* **Variables y Funciones:** `snake_case` (ej. `var move_speed`, `func calculate_path()`).
* **Variables y Funciones Privadas:** Prefijo de guion bajo `_snake_case` (ej. `var _internal_timer`, `func _setup_nodes()`). **IMPORTANTE:** Si una variable será accedida directamente desde otro script (ej. inyección de dependencias o estados), **NO** debe llevar guion bajo; debe ser pública.
* **Constantes y Miembros de Enum:** `CONSTANT_CASE` (ej. `const MAX_HEALTH = 100`).
* **Señales:** `snake_case`, de preferencia descriptivas y en tiempo pasado (ej. `signal health_depleted`, `signal state_changed`).

## 2. Orden de los Elementos en el Script
Agrupa y ordena tu código para que sea predecible:
1. `@tool`, `@icon`
2. `class_name`
3. `extends`
4. ## Comentarios de documentación de la clase
5. `signal` (Señales)
6. `enum` (Enumeraciones)
7. `const` (Constantes)
8. `@export` variables (Configuraciones para el inspector)
9. `var` variables públicas
10. `var` variables privadas (que empiezan con `_`)
11. `@onready var` variables (Cargadas al inicio)
12. Funciones integradas (callbacks de Godot: `_init()`, `_ready()`, `_process()`, etc.)
13. Funciones públicas de la clase
14. Funciones privadas de la clase (que empiezan con `_`)

## 3. Tipado Estático (Static Typing)
Aprovecha el soporte fuerte de tipado estático de Godot 4 (GDScript 2.0).
* Define el tipo de la variable siempre que sea posible: `var speed: float = 5.0` (En vez de solo `var speed = 5.0`).
* Define los tipos de parámetros y retornos de funciones: `func get_distance(target: Vector3) -> float:`
* Si no retorna nada, usa explícitamente `-> void`.
* Beneficios: Autocompletado, detección temprana de errores y mejora dramática de rendimiento en cálculos.

## 4. Manejo Responsable de Warnings
Los warnings en Godot existen para prevenir bugs subyacentes. La regla es **solucionar, no silenciar**.
* **Shadowing (Variable ensombrecida):** Aparece cuando una variable local se llama igual que una de clase o global (ej. `var ready`). Cambia el nombre de la local.
* **Never used (Variable no usada):** Si un parámetro o variable en un loop no se usará intencionalmente, agrégale el prefijo `_` (ej. `for _i in range(10):` o `func _process(_delta: float):`).
* **Prohibido el uso indiscriminado de `@warning_ignore`:** Solo úsalo si la funcionalidad es impuesta por reflexión estructural y Godot no lo puede predecir de otra forma. De ser posible, **corrige la arquitectura original** (ej. haciendo pública una variable si está interactuando con otros componentes).

## 5. Arquitectura Limpia
* **Dependencias:** Evita referenciar nodos hardcodeados y rígidos con strings como `get_node("../../Player")`. Preferible usar `@export` y asignar en escena, o inyectar las dependencias (ej. `Services.inject()`).
* **Responsabilidad Única:** Un script para los cálculos de la IA, otro para visuales/animación. (Ejemplo aplicado en tus villagers: `VillagerMovement.gd`, `VillagerCombat.gd`).
* **Señales vs Llamadas directas:** Usar llamadas directas `node.do_something()` hacia los hijos. Usar señales `emit_signal(...)` desde los hijos para notificar a un padre sin saber quién es. "Call down, signal up."
