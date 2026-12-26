class_name CaptainControl
extends RefCounted
## Traduce teclado, mando y botones a lo que pide el capitán. Una pulsación breve no se pierde
## aunque caiga entre dos pasos del simulador.

const ORDERS: Array[StringName] = [&"fight_regroup", &"fight_advance", &"fight_defend"]

var _order := CaptainInput.Order.NONE


## Devuelve true si el evento era del combate.
func handle(event: InputEvent) -> bool:
	for i in ORDERS.size():
		if event.is_action_pressed(ORDERS[i]):
			ask(i + 1 as CaptainInput.Order)
			return true
	return false


func ask(order: CaptainInput.Order) -> void:
	_order = order


func read() -> CaptainInput:
	var input := CaptainInput.create(_direction(), _order)
	_order = CaptainInput.Order.NONE
	return input


func _direction() -> Vector2:
	# El stick se lee directo: por acciones, su zona muerta angosta las diagonales.
	var stick := Vector2(Input.get_joy_axis(Nav.joypad, JOY_AXIS_LEFT_X), Input.get_joy_axis(Nav.joypad, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.4:
		return stick
	return Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
