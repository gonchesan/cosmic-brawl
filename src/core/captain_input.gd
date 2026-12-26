class_name CaptainInput
extends RefCounted
## Lo que el jugador pide en un paso del simulador. Se guarda como un entero para repetir el combate.

## Una de 8 direcciones del tablero (x a la derecha, y hacia abajo), o cero.
var move := Vector2.ZERO
var attack := false
## Índice de la habilidad a lanzar; -1 si ninguna.
var cast := -1


static func create(direction: Vector2, attacking := false, ability := -1) -> CaptainInput:
	var input := CaptainInput.new()
	input.move = snap(direction)
	input.attack = attacking
	input.cast = ability
	return input


## Lleva cualquier dirección a la más cercana de las 8.
static func snap(direction: Vector2) -> Vector2:
	if direction.length() < 0.35:
		return Vector2.ZERO
	return Vector2.from_angle(_turn(direction) * PI / 4.0)


## De 0 a 7. Un solo ángulo por dirección, para que repetir un combate dé los mismos decimales.
static func _turn(direction: Vector2) -> int:
	return posmod(roundi(direction.angle() / (PI / 4.0)), 8)


func encode() -> int:
	var turn := 0 if move == Vector2.ZERO else 1 + _turn(move)
	return turn | (int(attack) << 4) | ((cast + 1) << 5)


static func decode(code: int) -> CaptainInput:
	var turn := code & 15
	return create(Vector2.ZERO if turn == 0 else Vector2.from_angle((turn - 1) * PI / 4.0), (code & 16) != 0, (code >> 5) - 1)
