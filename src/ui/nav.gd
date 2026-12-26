class_name Nav
extends Node
## Teclado y mando: acciones, dispositivo en uso, foco visible y vibración.
## Cada pantalla del grupo "nav_screen" implementa nav_focus() -> bool, que enfoca
## lo más útil del momento y devuelve true si cambió algo.

signal device_changed

enum Device { MOUSE, KEYBOARD, GAMEPAD }

const GROUP := &"nav_screen"
const FOCUS_COLOR := Color(0.35, 0.95, 1.0)
const MOVES: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]
## Acción: [teclas, botones de mando].
const BINDINGS := {
	&"ui_up": [[KEY_W], []],
	&"ui_down": [[KEY_S], []],
	&"ui_left": [[KEY_A], []],
	&"ui_right": [[KEY_D], []],
	&"ui_accept": [[], [JOY_BUTTON_A]],
	&"ui_cancel": [[KEY_BACKSPACE], [JOY_BUTTON_B]],
	&"game_back": [[KEY_BACKSPACE], [JOY_BUTTON_B]],
	&"game_pause": [[KEY_ESCAPE, KEY_P], [JOY_BUTTON_START]],
	&"game_action": [[KEY_R], [JOY_BUTTON_X]],
	&"game_peek": [[KEY_V], [JOY_BUTTON_Y]],
	&"game_prev": [[KEY_Q], [JOY_BUTTON_LEFT_SHOULDER]],
	&"game_next": [[KEY_E], [JOY_BUTTON_RIGHT_SHOULDER]],
	&"fight_attack": [[KEY_SPACE, KEY_J], [JOY_BUTTON_X]],
	&"fight_ability_1": [[KEY_Q, KEY_K], [JOY_BUTTON_Y]],
	&"fight_ability_2": [[KEY_E, KEY_L], [JOY_BUTTON_B]],
}

static var instance: Nav
static var device := Device.MOUSE
static var joypad := 0

var _ring := FocusRing.new()


## Marco que sigue al control enfocado. Uno solo para todo el juego.
class FocusRing:
	extends Control
	var _shown := Rect2()

	func _process(delta: float) -> void:
		var owner_control := get_viewport().gui_get_focus_owner()
		var active := Nav.uses_focus() and owner_control != null and owner_control.is_visible_in_tree()
		if active:
			var goal := owner_control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, owner_control.size)
			_shown = goal if not visible else Rect2(
				_shown.position.lerp(goal.position, 1.0 - exp(-28.0 * delta)), _shown.size.lerp(goal.size, 1.0 - exp(-28.0 * delta)))
		visible = active
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.0 if Settings.reduced_motion else sin(Time.get_ticks_msec() * 0.007) * 1.5
		var style := UITheme.box(Color.TRANSPARENT, UITheme.INK, 0)
		style.draw_center = false
		style.set_corner_radius_all(14)
		style.set_border_width_all(8)
		draw_style_box(style, _shown.grow(9.0 + pulse))
		style.border_color = Nav.FOCUS_COLOR
		style.set_border_width_all(4)
		style.set_corner_radius_all(12)
		draw_style_box(style, _shown.grow(7.0 + pulse))


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_actions()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.hide()
	_ring.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(_ring)
	Input.joy_connection_changed.connect(_on_joy_connection)


static func uses_focus() -> bool:
	return device != Device.MOUSE


## Enfoca solo si se juega sin mouse. Espera un cuadro: el control puede ser recién creado.
static func focus(control: Control) -> void:
	if uses_focus() and control != null:
		(func() -> void:
			if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
				control.grab_focus()).call_deferred()


## Encierra el foco en una lista vertical, para que no escape a lo que hay detrás.
static func trap(controls: Array) -> void:
	for i in controls.size():
		var control: Control = controls[i]
		var previous := control.get_path_to(controls[i - 1])
		var next := control.get_path_to(controls[(i + 1) % controls.size()])
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
		control.focus_previous = previous
		control.focus_next = next
		control.focus_neighbor_left = control.get_path_to(control)
		control.focus_neighbor_right = control.get_path_to(control)


## Izquierda y derecha dan la vuelta dentro de la fila en lugar de saltar a otra parte.
static func row(controls: Array) -> void:
	for i in controls.size():
		var control: Control = controls[i]
		control.focus_neighbor_left = control.get_path_to(controls[i - 1])
		control.focus_neighbor_right = control.get_path_to(controls[(i + 1) % controls.size()])


static func rumble(strength: float, seconds := 0.16) -> void:
	if device == Device.GAMEPAD and Settings.vibration:
		Input.start_joy_vibration(joypad, strength * 0.7, strength, seconds)


func _input(event: InputEvent) -> void:
	var used := _device_of(event)
	if used < 0:
		return
	if used == Device.MOUSE:
		if device != Device.MOUSE:
			_set_device(Device.MOUSE)
			get_viewport().gui_release_focus()
		return
	# Escribir la semilla con el mouse en uso no cambia de modo.
	var edited := get_viewport().gui_get_focus_owner() as LineEdit
	if edited != null and edited.is_editing():
		return
	var came_from_mouse := device == Device.MOUSE
	if used == Device.GAMEPAD:
		joypad = event.device
	if used != device:
		_set_device(used)
	if get_viewport().gui_get_focus_owner() == null or came_from_mouse:
		var changed := false
		for screen in get_tree().get_nodes_in_group(GROUP):
			changed = screen.nav_focus() or changed
		# La primera pulsación solo muestra dónde está el foco.
		if changed and _is_navigation(event):
			get_viewport().set_input_as_handled()


func _device_of(event: InputEvent) -> int:
	if event is InputEventMouseMotion:
		return Device.MOUSE if event.relative.length() > 2.0 else -1
	if event is InputEventMouseButton:
		return Device.MOUSE
	if event is InputEventKey and event.pressed:
		return Device.KEYBOARD
	if event is InputEventJoypadButton and event.pressed:
		return Device.GAMEPAD
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		return Device.GAMEPAD
	return -1


func _is_navigation(event: InputEvent) -> bool:
	return event.is_action("ui_accept") or MOVES.any(func(action: StringName) -> bool: return event.is_action(action))


func _set_device(value: Device) -> void:
	device = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value == Device.MOUSE else Input.MOUSE_MODE_HIDDEN
	device_changed.emit()


func _on_joy_connection(id: int, connected: bool) -> void:
	if connected or device != Device.GAMEPAD or id != joypad:
		return
	_set_device(Device.KEYBOARD)
	for screen in get_tree().get_nodes_in_group(GROUP):
		if screen.has_method("nav_disconnected"):
			screen.nav_disconnected()


func _register_actions() -> void:
	for action: StringName in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.5)
		for key: Key in BINDINGS[action][0]:
			var event := InputEventKey.new()
			# Física para WASD: la posición no cambia con el idioma del teclado.
			event.physical_keycode = key
			_add_event(action, event)
		for button: JoyButton in BINDINGS[action][1]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			_add_event(action, event)


func _add_event(action: StringName, event: InputEvent) -> void:
	event.device = -1
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
