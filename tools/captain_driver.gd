class_name CaptainDriver
extends RefCounted
## Convierte las órdenes de CaptainPilot en pulsaciones reales de teclado, mouse, cruceta o stick.

var device: String
var _held := {}


## "teclado", "mouse" (WASD y clic), "mando" (cruceta) o "stick".
func _init(input_device: String) -> void:
	device = input_device


func drive(sim: CombatSim, style: String) -> void:
	var input := CaptainPilot.play(sim, style)
	if device == "stick":
		_axis(JOY_AXIS_LEFT_X, input.move.x)
		_axis(JOY_AXIS_LEFT_Y, input.move.y)
	else:
		_press("up", input.move.y < -0.3)
		_press("down", input.move.y > 0.3)
		_press("left", input.move.x < -0.3)
		_press("right", input.move.x > 0.3)
	_press("attack", input.attack)
	_press("ability_1", input.cast == 0)
	_press("ability_2", input.cast == 1)


func release() -> void:
	for control: String in _held.keys():
		_press(control, false)
	if device == "stick":
		_axis(JOY_AXIS_LEFT_X, 0.0)
		_axis(JOY_AXIS_LEFT_Y, 0.0)


func hold_attack() -> void:
	_press("attack", true)


func _press(control: String, pressed: bool) -> void:
	if _held.get(control, false) == pressed:
		return
	_held[control] = pressed
	var event: InputEvent
	if device == "mouse" and control == "attack":
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = Vector2(640, 420)
		event.global_position = event.position
	elif device in ["teclado", "mouse"]:
		event = InputEventKey.new()
		event.physical_keycode = {"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D, "attack": KEY_SPACE,
			"ability_1": KEY_Q, "ability_2": KEY_E}[control]
		event.keycode = event.physical_keycode
	else:
		event = InputEventJoypadButton.new()
		event.button_index = {"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT,
			"right": JOY_BUTTON_DPAD_RIGHT, "attack": JOY_BUTTON_X, "ability_1": JOY_BUTTON_Y, "ability_2": JOY_BUTTON_B}[control]
	event.pressed = pressed
	Input.parse_input_event(event)


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
