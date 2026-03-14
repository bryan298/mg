class_name VillagerState
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerState.gd — Clase base para estados del aldeano
##  Cada estado hereda de esta clase y sobreescribe los métodos
## ═══════════════════════════════════════════════════════════

var villager: CharacterBody3D # Referencia al aldeano

func _init(v: CharacterBody3D) -> void:
	villager = v

## ROB-3 fix: helper para verificar que el aldeano sigue vivo y válido
## Usar al inicio de physics_update() en estados que hacen lógica pesada
func is_villager_valid() -> bool:
	return is_instance_valid(villager) and villager.is_alive

## Llamado al entrar al estado
func enter() -> void:
	pass

## Llamado cada frame de físicas. Retorna el nuevo estado o null si no cambia
func physics_update(_delta: float) -> VillagerState:
	return null

## Llamado al salir del estado
func exit() -> void:
	pass

## Helper: nombre del estado para debug
func get_state_name() -> String:
	return "BaseState"

## Retorna el enum State directamente — O(1) en vez del match de 24 strings
func get_state_enum() -> int:
	return 0 # State.IDLE por defecto — override en subclases
