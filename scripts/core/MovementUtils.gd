class_name MovementUtils
extends RefCounted
## ═══════════════════════════════════════════════════════════
##  MovementUtils.gd — Funciones estáticas reutilizables de movimiento
##  OPT-4 fix: centralizar water avoidance que estaba duplicada en
##  Wolf3D, Deer3D y potencialmente otros archivos.
## ═══════════════════════════════════════════════════════════


## Evitar agua: gira la velocidad 90° a un lado, luego al otro, luego detiene.
## Retorna la velocidad corregida.
static func avoid_water(world: Node, pos: Vector3, vel: Vector3, look_ahead: float = 2.5) -> Vector3:
	if not world or not world.has_method("is_water_at"):
		return vel
	
	var spd: float = Vector2(vel.x, vel.z).length()
	if spd < 0.1:
		return vel
	
	var next_x: float = pos.x + vel.x / spd * look_ahead
	var next_z: float = pos.z + vel.z / spd * look_ahead
	if not world.is_water_at(next_x, next_z):
		return vel  # No hay agua adelante, sin cambios
	
	# Intento 1: girar 90° a la izquierda
	var old_vx: float = vel.x
	var new_vel: Vector3 = vel
	new_vel.x = -vel.z
	new_vel.z = old_vx
	var alt_x: float = pos.x + new_vel.x / spd * look_ahead
	var alt_z: float = pos.z + new_vel.z / spd * look_ahead
	if not world.is_water_at(alt_x, alt_z):
		return new_vel
	
	# Intento 2: girar 90° a la derecha
	new_vel.x = vel.z
	new_vel.z = -old_vx
	var fin_x: float = pos.x + new_vel.x / spd * look_ahead
	var fin_z: float = pos.z + new_vel.z / spd * look_ahead
	if not world.is_water_at(fin_x, fin_z):
		return new_vel
	
	# Intento 3: rodeado de agua, detener
	return Vector3(0, vel.y, 0)
