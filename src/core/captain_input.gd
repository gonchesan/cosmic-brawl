class_name CaptainInput
extends RefCounted
## Lo que pide un capitán en un paso del simulador. Se guarda como un entero para repetir el combate.

enum Order { NONE, REGROUP, ADVANCE, DEFEND }

## Una de 8 direcciones del tablero (x a la derecha, y hacia abajo), o cero.
var move := Vector2.ZERO
var order := Order.NONE


static func create(direction: Vector2, team_order := Order.NONE) -> CaptainInput:
	var input := CaptainInput.new()
	input.move = snap(direction)
	input.order = team_order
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
	return turn | (order << 4)


static func decode(code: int) -> CaptainInput:
	var turn := code & 15
	return create(Vector2.ZERO if turn == 0 else Vector2.from_angle((turn - 1) * PI / 4.0), (code >> 4) & 3 as Order)
