class_name ArrowShooter
extends RefCounted

## ArrowShooter — Utilidad estática para disparar flechas reales (ArrowProjectile).
## Usado por: WatchmanState, HunterState, MilitiaState (arco), y cualquier
## otro sistema de disparo a distancia del juego.
##
## Uso:
##   ArrowShooter.shoot(shooter_node, target_node, damage, attacker_ref)
##
## El ArrowProjectile resultante llamará target.take_damage(damage, attacker)
## al impactar, lo que permite que el venado huya del atacante.

const ARROW_SCRIPT = preload("res://scripts/combat/ArrowProjectile.gd")

## Dispara una flecha real desde 'from_node' hacia 'target'.
## - from_node   : Node3D que dispara (el aldeano, la torre, etc.)
## - target      : Node3D objetivo (ciervo, lobo, bandido)
## - damage      : daño a aplicar al impactar
## - attacker    : referencia al atacante que se pasa a take_damage() (puede ser null)
## - arc_override: si > 0, fuerza esa altura de arco (dejar en 0 para auto)
static func shoot(
		from_node: Node3D,
		target: Node3D,
		damage: float,
		attacker: Node = null,
		_arc_override: float = 0.0) -> void:

	if not is_instance_valid(from_node): return
	if not is_instance_valid(target): return

	var main_node: Node = from_node.get_node_or_null("/root/Main")
	if not main_node:
		main_node = from_node.get_tree().current_scene
	if not main_node: return

	var arrow: Node3D = Node3D.new()
	arrow.set_script(ARROW_SCRIPT)
	main_node.add_child(arrow)

	# Pasar el atacante para que take_damage() lo reciba al impactar
	arrow.launch(from_node.global_position, target, damage, attacker)

## Dispara una flecha "fallada" hacia una posición fija (sin tracking).
## La flecha viaja al punto y al impactar busca entidades cercanas (radio 1.0m).
static func shoot_miss(
		from_node: Node3D,
		miss_position: Vector3,
		damage: float,
		attacker: Node = null) -> void:

	if not is_instance_valid(from_node): return

	var main_node: Node = from_node.get_node_or_null("/root/Main")
	if not main_node:
		main_node = from_node.get_tree().current_scene
	if not main_node: return

	var arrow: Node3D = Node3D.new()
	arrow.set_script(ARROW_SCRIPT)
	main_node.add_child(arrow)

	# Lanzar hacia posición fija — la flecha NO persigue al target
	arrow.launch(from_node.global_position, miss_position, damage, attacker)
