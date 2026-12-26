class_name CaptainControl
extends RefCounted
## Traduce teclado, mouse y mando a las órdenes del capitán. Una pulsación breve no se pierde
## aunque caiga entre dos pasos del simulador.

const ABILITIES: Array[StringName] = [&"fight_ability_1", &"fight_ability_2"]
## Pasos que se recuerda un ataque pulsado antes de poder golpear.
const ATTACK_BUFFER := 5

var _attack_left := 0
var _cast := -1
var _mouse_held := false


## Devuelve true si el evento era del combate.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_held = event.pressed
		if event.pressed:
			_attack_left = ATTACK_BUFFER
		return true
	if event.is_action_pressed("fight_attack"):
		_attack_left = ATTACK_BUFFER
		return true
	for i in ABILITIES.size():
		if event.is_action_pressed(ABILITIES[i]):
			_cast = i
			return true
	return false


func read() -> CaptainInput:
	_mouse_held = _mouse_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var input := CaptainInput.create(_direction(), is_attack_held() or _attack_left > 0, _cast)
	_attack_left = maxi(_attack_left - 1, 0)
	_cast = -1
	return input


func is_attack_held() -> bool:
	return _mouse_held or Input.is_action_pressed("fight_attack")


func _direction() -> Vector2:
	# El stick se lee directo: por acciones, su zona muerta angosta las diagonales.
	var stick := Vector2(Input.get_joy_axis(Nav.joypad, JOY_AXIS_LEFT_X), Input.get_joy_axis(Nav.joypad, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.4:
		return stick
	return Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
