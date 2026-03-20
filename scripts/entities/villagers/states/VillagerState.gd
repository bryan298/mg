class_name VillagerState
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  VillagerState.gd — Clase base para estados del aldeano
##  Cada estado hereda de esta clase y sobreescribe los métodos
## ═══════════════════════════════════════════════════════════

var villager: Villager3D # Referencia al aldeano (tipado para autocomplete + type safety)
var _services: Node = null  # Cache del ServiceLocator

func _init(v: Villager3D) -> void:
	villager = v

## Acceso lazy al ServiceLocator — evita get_node_or_null en cada estado
var services: Node:
	get:
		if _services == null:
			_services = Engine.get_singleton("Services") if Engine.has_singleton("Services") else null
			if _services == null and is_instance_valid(villager):
				_services = villager.get_node_or_null("/root/Services")
		return _services

## Helper para verificar que el aldeano sigue vivo y válido
## Usar al inicio de physics_update() en estados con lógica pesada
func is_villager_valid() -> bool:
	return is_instance_valid(villager) and villager.is_alive

## ═══ Categorías de estado (escalabilidad) ═══
## Override en subclases en vez de mantener listas exhaustivas en Villager3D.gd

## ¿Debe protegerse de interrupciones por hora de dormir?
## Default: true (la mayoría de estados no deben interrumpirse).
## Override a false en estados de TRABAJO y sociales (Leñador, Granjero, etc.).
func is_schedule_protected() -> bool: return true

## ¿Puede este estado durar legítimamente más de 120s?
## Si true, está exento del anti-stuck timer.
## Override a true en: Sleeping, Militia, Watchman, Farmer, Miner, etc.
func is_long_duration() -> bool: return false

## ¿Debe planificarse ruta por caminos al entrar al estado?
## Override a true en estados que caminan a un destino conocido.
func needs_road_routing() -> bool: return false

## ═══ Helpers centralizados para servicios ═══
## Evita duplicar el patrón "get Services con fallback" en 15+ estados
var _bm_cache: Node = null
func get_bm() -> Node:
	# L-01: Verificar validez de cache antes de retornar
	if _bm_cache != null and not is_instance_valid(_bm_cache):
		_bm_cache = null
	if _bm_cache == null:
		var svc = services
		if svc and svc.building_manager:
			_bm_cache = svc.building_manager
		elif is_instance_valid(villager):
			_bm_cache = villager.get_node_or_null("/root/Main/BuildingManager")
	return _bm_cache

var _alarm_cache: Node = null
func get_alarm() -> Node:
	if _alarm_cache != null and not is_instance_valid(_alarm_cache):
		_alarm_cache = null
	if _alarm_cache == null:
		var svc = services
		if svc and "alarm_system" in svc and svc.alarm_system:
			_alarm_cache = svc.alarm_system
		elif is_instance_valid(villager):
			_alarm_cache = villager.get_node_or_null("/root/Main/AlarmSystem")
	return _alarm_cache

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
	return villager.State.IDLE  # L-07: explícito en vez de magic number 0
